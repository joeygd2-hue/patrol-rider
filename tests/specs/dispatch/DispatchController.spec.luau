-- Client DispatchController and PursuitController against simulated server
-- remotes, and the RoutePath polyline on the real city.

return function(t)
	local expect = t.expect
	local env, Dispatch, Pursuit, Input, Codec, Vector3

	local function remotes()
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = env.roblox.Instance.new("Folder")
		folder.Name = "Remotes"
		for name, def in RemoteDefs.defs do
			local className = if def.kind == "Function"
				then "RemoteFunction"
				elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = env.roblox.Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
	end

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 321)
		remotes()
		local base = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
		Input = env.require(base .. "InputController")
		Dispatch = env.require(base .. "DispatchController")
		Pursuit = env.require(base .. "PursuitController")
		Codec = env.require("ReplicatedStorage/Shared/Pursuit/PursuitHudCodec")
		Vector3 = env.roblox.Vector3
		for _, controller in { Dispatch, Pursuit } do
			controller:Init()
		end
		for _, controller in { Dispatch, Pursuit } do
			controller:Start()
		end
	end)

	local function incident(id: number, extra: any?): any
		local data = {
			id = id,
			kind = "speeding",
			title = "Speeding",
			phase = "Reported",
			priority = 1,
			origin = "dispatch",
			suspectCarId = 12,
			position = Vector3.new(100, 0, 0),
			road = "Harbor Way",
			district = "Old Town",
			heading = "northbound",
			vehicleColor = "blue",
			vehicleClass = "sedan",
			units = {},
			createdAt = env.serverTime(),
			difficulty = 1,
			resolve = 1,
			payout = 200,
		}
		for key, value in extra or {} do
			data[key] = value
		end
		return data
	end

	local function fired(name: string): { any }
		local out = {}
		for _, entry in env.fired(name) do
			table.insert(out, entry.args or entry)
		end
		return out
	end

	t.describe("DispatchController", function()
		t.it("mirrors incidents and shows an offer card until it expires", function()
			local offers = 0
			Dispatch.OfferChanged:Connect(function()
				offers += 1
			end)
			env.receive("IncidentSync", { incident(1), incident(2, { phase = "Pursuit", units = { 999 } }) })
			expect(#Dispatch.getIncidents()).toBe(2)
			expect(Dispatch.getOffer()).toBeNil()
			env.receive("IncidentUpdate", incident(3, { offeredTo = { 321 }, expiresAt = env.serverTime() + 12 }))
			local offer = Dispatch.getOffer()
			expect(offer.incident.id).toBe(3)
			expect(offers).toBe(1)
			env.advance(0.5, 30)
			expect(Dispatch.getOffer()).toBeNil()
			expect(offers).toBe(2)
		end)

		t.it("answers the offer from input actions and tracks the active incident", function()
			env.receive("IncidentUpdate", incident(5, { offeredTo = { 321 }, expiresAt = env.serverTime() + 12 }))
			Input.press("Respond", true)
			expect(#env.fired("RespondIncident")).toBe(1)
			expect(Dispatch.getOffer()).toBeNil()
			env.receive("IncidentUpdate", incident(5, { phase = "Responding", units = { 321 } }))
			expect(Dispatch.getActive().id).toBe(5)
			Dispatch.leave()
			expect(#env.fired("LeaveIncident")).toBe(1)
			local closed = nil
			Dispatch.IncidentClosed:Connect(function(id, outcome)
				closed = { id, outcome.result }
			end)
			env.receive("IncidentClosed", 5, { result = "cancelled", duration = 3 })
			expect(closed[1]).toBe(5)
			expect(Dispatch.getActive()).toBeNil()
			-- declining a later offer keeps it hidden even if updates repeat it
			env.receive("IncidentUpdate", incident(6, { offeredTo = { 321 }, expiresAt = env.serverTime() + 12 }))
			Input.press("Decline", true)
			env.receive("IncidentUpdate", incident(6, { offeredTo = { 321 }, expiresAt = env.serverTime() + 12 }))
			expect(Dispatch.getOffer()).toBeNil()
			Dispatch.requestCall()
			expect(#env.fired("RequestCall")).toBe(1)
		end)

		t.it("turns system lines into unit status and forwards radio lines", function()
			local statuses, lines = {}, {}
			Dispatch.UnitStatusChanged:Connect(function(status)
				table.insert(statuses, status)
			end)
			Dispatch.Line:Connect(function(line)
				table.insert(lines, line)
			end)
			env.receive("DispatchLine", {
				id = 1,
				speaker = "system",
				voice = "system",
				priority = 1,
				text = "4-Henry-21 · EN ROUTE",
				segments = { "status.EnRoute", "callsign.4-Henry-21" },
			})
			env.receive("DispatchLine", {
				id = 2,
				speaker = "dispatch",
				voice = "delta",
				priority = 2,
				text = "4-Henry-21, copy.",
				segments = {},
			})
			expect(statuses).toEqual({ "EnRoute" })
			expect(Dispatch.getStatus()).toBe("EnRoute")
			expect(Dispatch.getCallSign()).toBe("4-Henry-21")
			expect(#lines).toBe(1)
			expect(lines[1].id).toBe(2)
		end)
	end)

	t.describe("PursuitController", function()
		local function hud(seq: number, extra: any?): any
			local data = {
				incidentId = 9,
				phase = "Pursuit",
				resolve = 0.8,
				distance = 60,
				inContact = true,
				pulseCharge = 1,
				elapsed = 10,
				cleanScore = 1,
				suspectSpeed = 150,
				unitsInContact = 1,
				seq = seq,
				mode = "pursuit",
				level = 1,
				dartReady = true,
			}
			for key, value in extra or {} do
				data[key] = value
			end
			return Codec.encode(data)
		end

		t.it("keeps the newest packet, eases the bars and raises each toast once", function()
			local toasts = {}
			Pursuit.Toast:Connect(function(label, credits)
				table.insert(toasts, { label, credits })
			end)
			env.receive("PursuitHud", hud(10, { resolve = 0.8 }))
			expect(Pursuit.getHud().resolve).toBeNear(0.8, 1e-3)
			env.receive("PursuitHud", hud(9, { resolve = 0.1 })) -- late packet
			expect(Pursuit.getTarget().resolve).toBeNear(0.8, 1e-3)
			local toast = { seq = 1, label = "PRECISION", credits = 40, xp = 20 }
			env.receive("PursuitHud", hud(11, { resolve = 0.4, toasts = { toast } }))
			env.receive("PursuitHud", hud(12, { resolve = 0.4, toasts = { toast } }))
			expect(#toasts).toBe(1)
			expect(toasts[1][1]).toBe("PRECISION")
			-- eased, not snapped
			expect(Pursuit.getHud().resolve).toBeGreaterThan(0.5)
			env.advance(1 / 60, 60)
			expect(Pursuit.getHud().resolve).toBeNear(0.4, 0.01)
			-- 16-bit wrap counts as newer
			for _, seq in { 32000, 64000, 65535 } do
				env.receive("PursuitHud", hud(seq))
			end
			env.receive("PursuitHud", hud(2, { level = 3 }))
			expect(Pursuit.getTarget().level).toBe(3)
		end)

		t.it("sends gadget and secure actions for the current incident and clears on the summary", function()
			env.receive("PursuitHud", hud(1))
			local gadgets = Pursuit.getGadgets()
			expect(gadgets[1].ready).toBe(true)
			expect(gadgets[2].ready).toBe(true)
			Input.press("Gadget1", true)
			Input.press("Gadget2", true)
			Input.press("Secure", true)
			Input.press("Boost", true)
			local actions = {}
			for _, args in fired("PursuitAction") do
				table.insert(actions, args[2])
				expect(args[1]).toBe(9)
			end
			expect(actions).toEqual({ "pulse", "dart", "secure", "boost" })
			-- a traffic stop: Secure means citation
			env.receive("PursuitHud", hud(2, { mode = "stop", phase = "Stopping" }))
			Pursuit.secure()
			Pursuit.warn()
			local all = fired("PursuitAction")
			expect(all[#all - 1][2]).toBe("citation")
			expect(all[#all][2]).toBe("warning")
			local ended = nil
			Pursuit.Ended:Connect(function(summary)
				ended = summary
			end)
			env.receive("RewardSummary", {
				title = "Traffic stop complete",
				result = "resolved",
				lines = {},
				totalCredits = 0,
				totalXp = 0,
				rankBefore = 1,
				rankAfter = 1,
			})
			expect(ended.title).toBe("Traffic stop complete")
			expect(Pursuit.getHud()).toBeNil()
		end)

		t.it("drops a HUD that stopped arriving", function()
			env.receive("PursuitHud", hud(1))
			expect(Pursuit.getHud()).toBeTruthy()
			env.advance(0.5, 6)
			expect(Pursuit.getHud()).toBeNil()
		end)
	end)

	t.describe("RoutePath", function()
		t.it("follows the roads from one end of the city to the other", function()
			local RoutePath = env.require("ReplicatedStorage/Shared/Dispatch/RoutePath")
			local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
			local graph = WorldData.get().graph
			local lanes = graph.plan.lanes
			local from = lanes[1].points[1]
			local to = lanes[#lanes].points[1]
			local points = RoutePath.build(graph, from, nil, to)
			expect(points).toBeTruthy()
			expect(#points).toBeLessOrEqual(RoutePath.maxPoints)
			expect(points[1]).toBe(from)
			expect(points[#points]).toBe(to)
			local length = RoutePath.length(points)
			print(string.format("[measure] route across Meridian City: %d points, %.0f studs", #points, length))
			expect(length).toBeGreaterOrEqual((to - from).Magnitude - 1)
			-- off the map: no route
			expect(RoutePath.build(graph, Vector3.new(1e6, 0, 1e6), nil, to)).toBeNil()
		end)
	end)
end
