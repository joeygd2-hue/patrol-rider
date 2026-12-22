-- Squads: SquadLogic (invites, accept / decline, expiry, the 4-member limit,
-- leader hand-over, disband), SquadService in the server boot (remotes,
-- states to every member, disconnects, the squad bonus on a shared arrest,
-- backup offers) and the squad screens on the client.

return function(t)
	local expect = t.expect
	local ModesEnv = t.load("specs/modes/support/ModesEnv")
	local UiEnv = t.load("specs/ui/support/UiEnv")

	t.describe("SquadLogic", function()
		local env, SquadLogic, Activities
		t.beforeEach(function()
			env = t.newEnv({ side = "server" })
			SquadLogic = env.require("ReplicatedStorage/Shared/Activity/SquadLogic")
			Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
		end)

		t.it("founds a squad on the first accepted invite and enforces the rules", function()
			local s = SquadLogic.new()
			expect(select(2, SquadLogic.invite(s, 1, 1, 0))).toBe("self")
			expect(SquadLogic.invite(s, 1, 2, 0)).toBe(true)
			expect(select(2, SquadLogic.invite(s, 1, 2, 1))).toBe("pending")
			expect(#SquadLogic.invitesFor(s, 2, 1)).toBe(1)
			expect(select(2, SquadLogic.respond(s, 2, 9, true, 1))).toBe("no_invite")
			local ok, _, squad = SquadLogic.respond(s, 2, 1, true, 2)
			expect(ok).toBe(true)
			expect(squad.leader).toBe(1)
			expect(squad.members).toEqual({ 1, 2 })
			expect(SquadLogic.mates(s, 2)).toEqual({ 1 })
			expect(select(2, SquadLogic.invite(s, 3, 2, 3))).toBe("in_squad")
			-- members can invite; the limit is 4
			expect(SquadLogic.invite(s, 2, 3, 3)).toBe(true)
			expect(SquadLogic.respond(s, 3, 2, true, 4)).toBe(true)
			expect(SquadLogic.invite(s, 1, 4, 4)).toBe(true)
			expect(SquadLogic.invite(s, 1, 5, 4)).toBe(true)
			expect(SquadLogic.respond(s, 4, 1, true, 5)).toBe(true)
			expect(#SquadLogic.squadOf(s, 1).members).toBe(Activities.Squad.maxMembers)
			expect(select(2, SquadLogic.respond(s, 5, 1, true, 5))).toBe("full")
			expect(select(2, SquadLogic.invite(s, 1, 6, 5))).toBe("full")
		end)

		t.it("lets invites lapse, declines, hands over the lead and disbands at one member", function()
			local s = SquadLogic.new()
			SquadLogic.invite(s, 1, 2, 0)
			expect(select(2, SquadLogic.respond(s, 2, 1, true, Activities.Squad.inviteSeconds + 1))).toBe("expired")
			SquadLogic.invite(s, 1, 2, 100)
			expect(select(2, SquadLogic.respond(s, 2, 1, false, 101))).toBe("declined")
			SquadLogic.invite(s, 1, 3, 200)
			expect(#SquadLogic.expire(s, 200 + Activities.Squad.inviteSeconds)).toBe(1)
			-- 1 leads 2 and 3; 1 leaves: 2 leads
			SquadLogic.invite(s, 1, 2, 300)
			SquadLogic.respond(s, 2, 1, true, 300)
			SquadLogic.invite(s, 1, 3, 300)
			SquadLogic.respond(s, 3, 1, true, 300)
			local squad, disbanded = SquadLogic.leave(s, 1)
			expect(disbanded).toBe(false)
			expect(squad.leader).toBe(2)
			expect(SquadLogic.squadOf(s, 1)).toBeNil()
			-- 3 disconnects: only 2 is left, the squad disbands
			squad, disbanded = SquadLogic.purge(s, 3)
			expect(disbanded).toBe(true)
			expect(SquadLogic.squadOf(s, 2)).toBeNil()
			expect(SquadLogic.leave(s, 2)).toBeNil()
		end)
	end)

	t.describe("SquadService", function()
		local world, SquadService, IncidentService, TrafficService, DataService, CFrame

		local function boot()
			world = ModesEnv.boot(t)
			SquadService = world.service("SquadService")
			IncidentService = world.service("IncidentService")
			TrafficService = world.service("TrafficService")
			DataService = world.service("DataService")
			CFrame = world.CFrame
		end

		local function squadOf(player: any): any
			local sent = world.env.lastSent("SquadState", player)
			return if sent then sent.args[1] else nil
		end

		t.it("invites, accepts, limits to four and cleans up on leave and disconnect", function()
			boot()
			local a = world.officer("Alpha", 1201, 0)
			local b = world.officer("Bravo", 1202, 0)
			local c = world.officer("Charlie", 1203, 0)
			local d = world.officer("Delta", 1204, 0)
			local e = world.officer("Echo", 1205, 0)
			world.env.fireRemote("SquadInvite", a, 1202)
			local invited = world.env.lastSent("SquadInvited", b)
			expect(invited.args[1]).toBe(1201)
			expect(invited.args[2]).toBe("Alpha")
			world.env.fireRemote("SquadRespond", b, 1201, true)
			expect(squadOf(a).leader).toBe(1201)
			expect(#squadOf(b).members).toBe(2)
			-- a stranger cannot accept an invite meant for someone else
			world.env.fireRemote("SquadRespond", c, 1201, true)
			expect(#squadOf(a).members).toBe(2)
			world.env.advance(2.1, 1)
			world.env.fireRemote("SquadInvite", a, 1203)
			world.env.fireRemote("SquadRespond", c, 1201, true)
			world.env.advance(2.1, 1)
			world.env.fireRemote("SquadInvite", b, 1204)
			world.env.fireRemote("SquadRespond", d, 1202, true)
			expect(#squadOf(d).members).toBe(4)
			world.env.advance(2.1, 1)
			expect(select(2, SquadService.invite(a, 1205))).toBe("full")
			-- the leader leaves: Bravo leads
			world.env.fireRemote("SquadLeave", a)
			expect(world.env.lastSent("SquadState", a).args[1]).toBeNil()
			expect(squadOf(b).leader).toBe(1202)
			expect(#squadOf(c).members).toBe(3)
			-- disconnects: down to one member, the squad disbands
			world.env.removePlayer(c)
			world.env.advance(0.1, 2)
			expect(#squadOf(b).members).toBe(2)
			world.env.removePlayer(d)
			world.env.advance(0.1, 2)
			expect(squadOf(b)).toBeNil()
			expect(SquadService.getSquad(b)).toBeNil()
			local _ = e
			expect(world.env.errors()).toEqual({})
		end)

		t.it("pays the squad bonus on a shared arrest and tells squadmates who need backup", function()
			boot()
			local a = world.officer("Lead", 1301, 3)
			local b = world.officer("Wing", 1302, 3)
			for _, player in { a, b } do
				DataService.update(player, function(profile: any)
					profile.stats.arrest = 3
					profile.achievements.first_arrest = 1
					profile.tutorial.completed = true
				end)
			end
			world.env.fireRemote("SquadInvite", a, 1302)
			world.env.fireRemote("SquadRespond", b, 1301, true)
			expect(#SquadService.getMates(a)).toBe(1)
			-- Lead accepts a dispatch call: Wing (in range, free) is told and sees it on the panel
			world.env.fireRemote("RequestCall", a)
			world.env.advance(0.1, 2)
			local callId = nil
			for _, sent in world.env.sent("IncidentUpdate") do
				local incident = sent.args[1]
				if incident.offeredTo and incident.offeredTo[1] == 1301 then
					callId = incident.id
				end
			end
			expect(callId).toBeTruthy()
			world.place(b, CFrame.new(IncidentService.getIncident(callId).position + world.Vector3.new(0, 2, 400)))
			world.env.clearSent()
			world.env.fireRemote("RespondIncident", a, callId, true)
			world.env.advance(0.25, 6)
			local told = false
			for _, sent in world.env.sent("Notify", b) do
				if sent.args[1].title == "Squadmate needs backup" then
					told = true
				end
			end
			expect(told).toBe(true)
			local status = world.env.lastSent("SquadState", b).args[1]
			for _, member in status.members do
				if member.userId == 1301 then
					expect(member.incidentId).toBe(callId)
				end
			end
			world.env.fireRemote("LeaveIncident", a, callId)
			world.env.advance(0.25, 4)
			-- a shared pursuit to the arrest
			world.env.advance(1, 8) -- Busy hold after leaving
			local id = IncidentService.createScripted({ kind = "speeding", player = a, difficulty = 1, flee = true })
			expect(id).toBeTruthy()
			local record = IncidentService.getRecord(id)
			world.env.fireRemote("RespondIncident", b, id, true)
			world.env.advance(0.1, 2)
			expect(IncidentService.getActiveFor(b).id).toBe(id)
			-- both tail it cleanly until the arrest
			local elapsed = 0
			while IncidentService.getIncident(id) and elapsed < 200 do
				local pose, velocity = TrafficService.getPose(record.carId)
				if pose then
					world.place(a, pose * CFrame.new(0, 0, 40), velocity)
					world.place(b, pose * CFrame.new(-16, 0, 55), velocity)
				end
				if record.state.phase == "Stopping" then
					world.env.fireRemote("PursuitAction", a, id, "secure")
				end
				world.env.advance(0.05, 2)
				elapsed += 0.1
			end
			local summary = world.env.lastSent("RewardSummary", a).args[1]
			local bonus = nil
			for _, line in summary.lines do
				if line.label == "Squad bonus" then
					bonus = line
				end
			end
			expect(bonus).toBeTruthy()
			expect(bonus.credits).toBeGreaterThan(0)
			print(
				string.format(
					"[measure] squad arrest (2 squadmates, D1): %.1f s, lead paid %d cr incl. squad bonus %d cr",
					elapsed,
					summary.totalCredits,
					bonus.credits
				)
			)
			local wing = world.env.lastSent("RewardSummary", b).args[1]
			local wingBonus = false
			for _, line in wing.lines do
				wingBonus = wingBonus or line.label == "Squad bonus"
			end
			expect(wingBonus).toBe(true)
			expect(world.env.errors()).toEqual({})
		end)
	end)

	t.describe("squad screens", function()
		local CONTROLLERS = {
			"ProfileController",
			"InputController",
			"AudioController",
			"VehicleController",
			"TrafficController",
			"DispatchController",
			"PursuitController",
			"RadarController",
			"HudController",
			"DispatchUiController",
			"RadarUiController",
			"MinimapController",
			"GarageUiController",
			"SettingsUiController",
			"ActivityController",
			"ActivityUiController",
			"SquadController",
			"SquadUiController",
			"MenuController",
		}

		t.it("shows the Squad page, invites, answers an invite and draws squadmates on the minimap", function()
			for _, device in { "keyboard", "gamepad", "touch" } do
				local ui = UiEnv.new(t, { drive = "sentinel", reducedMotion = true })
				ui.env.addPlayer("Other", 4242)
				ui.start(CONTROLLERS)
				ui.profile(function(p: any)
					p.tutorial.completed = true
				end)
				ui.device(device)
				local Menu = ui.controller("MenuController")
				ui.click(ui.find(ui.gui("Menu"), "Squad"))
				expect(Menu.getState()).toBe("squad")
				local pageGui = ui.gui("SquadMenu")
				expect(pageGui.Enabled).toBe(true)
				expect(ui.hasText(pageGui, "You patrol solo")).toBe(true)
				expect(ui.hasText(pageGui, "Other")).toBe(true)
				ui.env.clearFired()
				ui.click(ui.find(ui.find(pageGui, "Officer1"), "Invite"))
				local fired = ui.env.fired("SquadInvite")
				expect(#fired).toBe(1)
				expect(fired[1].args[1]).toBe(4242)
				ui.click(ui.find(pageGui, "Back"))
				expect(Menu.getState()).toBe("main")
				-- an invite arrives while driving
				ui.sit()
				ui.env.receive("SquadInvited", 4242, "Other")
				ui.env.advance(1 / 60, 20)
				local cardFrame = ui.find(ui.gui("Squad"), "SquadInvite")
				expect(ui.shown(cardFrame)).toBe(true)
				expect(ui.find(cardFrame, "From").Text).toBe("Other")
				ui.env.clearFired()
				ui.press("Respond")
				local responded = ui.env.fired("SquadRespond")
				expect(#responded).toBe(1)
				expect(responded[1].args[2]).toBe(true)
				ui.env.advance(1 / 60, 20)
				expect(ui.shown(cardFrame)).toBe(false)
				-- squad state with the other officer in a pursuit: JOIN appears; a dot on the minimap
				local me = ui.env.game:GetService("Players").LocalPlayer.UserId
				ui.env.receive(
					"SquadState",
					{
						leader = 4242,
						members = { { userId = 4242, name = "Other", incidentId = 77 }, { userId = me, name = "Me" } },
					}
				)
				local overlay = ui.controller("MinimapController").getOverlay()
				expect(overlay:FindFirstChild("Squadmate1")).toBeTruthy()
				ui.press("Menu")
				ui.click(ui.find(ui.gui("Menu"), "Squad"))
				expect(ui.find(ui.find(pageGui, "Member1"), "Join").Visible).toBe(true)
				expect(ui.find(ui.find(pageGui, "Member1"), "Leader").Visible).toBe(true)
				expect(ui.env.errors()).toEqual({})
			end
		end)
	end)
end
