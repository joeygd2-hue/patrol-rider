-- Driving HUD: builds for every device, shows only while driving, formats
-- speed / gear / limit from DriveState and the road graph, writes only on
-- change, and turns light / siren actions into SetEmergency requests.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"VehicleController",
		"DispatchController",
		"PursuitController",
		"HighwayController",
		"HudController",
	}

	local function driving(device: string?)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
		ui.profile()
		if device then
			ui.env.advance(1 / 60, 2)
			ui.device(device)
			expect(ui.controller("InputController").getDevice()).toBe(device)
		end
		ui.sit()
		ui.env.advance(1 / 60, 3)
		return ui, ui.controller("HudController"), ui.controller("VehicleController")
	end

	t.it("builds the HUD for keyboard, gamepad and touch without errors and stays hidden on foot", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.env.advance(1 / 60, 2) -- let every Start run before switching the device
			ui.device(device)
			expect(ui.controller("InputController").getDevice()).toBe(device)
			local gui = ui.gui("Hud")
			expect(gui).toBeTruthy()
			expect(gui.ResetOnSpawn).toBe(false)
			expect(gui.Enabled).toBe(false) -- not driving yet
			ui.sit()
			ui.env.advance(1 / 60, 3)
			expect(gui.Enabled).toBe(true)
			expect(ui.env.errors()).toEqual({})
			-- the binding pills follow the device; touch hides the tile column (it has its own buttons)
			local column = ui.find(gui, "Actions")
			local key = column:FindFirstChild("Key", true)
			if device == "touch" then
				expect(column.Visible).toBe(false)
				expect(key.Visible).toBe(false)
			else
				expect(column.Visible).toBe(true)
				expect(key.Visible).toBe(true)
			end
		end
	end)

	t.it("places every widget in its reference zone, edges only, clear of the centre-low road view", function()
		local ui = driving()
		local HudLayout = ui.module("UI/HudLayout")
		local root = ui.gui("Hud").Root
		-- absolute rect of a direct child of the 1920 x 1080 root
		local function rectOf(child)
			local w, h = child.Size.X.Offset, child.Size.Y.Offset
			local x = child.Position.X.Scale * 1920 + child.Position.X.Offset - child.AnchorPoint.X * w
			local y = child.Position.Y.Scale * 1080 + child.Position.Y.Offset - child.AnchorPoint.Y * h
			return { x = x, y = y, w = w, h = h }
		end
		local zones = {}
		for _, zone in HudLayout.zones(1920, 1080, "default") do
			zones[zone.name] = zone
		end
		local expected = {
			RankBar = "Rank",
			Score = "Score",
			Actions = "Actions",
			SpeedCluster = "Cluster",
			Location = "Location",
			Money = "Money",
		}
		-- the centre-low clear zone (35 % x 40 %) the road needs
		local clear = { x = 1920 * 0.325, y = 1080 * 0.6, w = 1920 * 0.35, h = 1080 * 0.4 }
		local count = 0
		for _, child in root:GetChildren() do
			if child:IsA("GuiObject") then
				count += 1
				local zoneName = expected[child.Name]
				expect(zoneName).toBeTruthy()
				local rect, zone = rectOf(child), zones[zoneName]
				expect(rect.x).toBeNear(zone.x, 1e-3)
				expect(rect.y).toBeNear(zone.y, 1e-3)
				expect(rect.w).toBe(zone.w)
				expect(rect.h).toBe(zone.h)
				expect(HudLayout.overlaps(rect, clear)).toBe(false)
			end
		end
		expect(count).toBe(6)
		-- speedometer in the reference's bottom-right share (72-99 % of the width)
		local speedo = rectOf(ui.find(root, "SpeedCluster"))
		expect(speedo.x / 1920).toBeGreaterOrEqual(0.7)
		expect((speedo.x + speedo.w) / 1920).toBeLessOrEqual(0.99)
		-- action column inside 34-71 % of the height
		local column = rectOf(ui.find(root, "Actions"))
		expect(column.y / 1080).toBeGreaterOrEqual(0.33)
		expect((column.y + column.h) / 1080).toBeLessOrEqual(0.72)
	end)

	t.it("prints the binding under each action tile and fires the tile's action on click", function()
		local ui = driving("keyboard")
		local gui = ui.gui("Hud")
		local Input = ui.controller("InputController")
		local column = ui.find(gui, "Actions")
		local names = {}
		for _, tile in column:GetChildren() do
			table.insert(names, tile.Name)
			expect(tile.Size.X.Offset).toBeGreaterOrEqual(44)
			expect(tile.Size.Y.Offset).toBeGreaterOrEqual(44)
		end
		table.sort(names)
		expect(names).toEqual({
			"ActionCamera",
			"ActionLights",
			"ActionMap",
			"ActionMenu",
			"ActionRadar",
			"ActionSiren",
		})
		expect(ui.find(column, "ActionLights").Key.Text.Text).toBe(Input.getBindingText("LightsUp"))
		expect(ui.find(column, "ActionMenu").Key.Text.Text).toBe(Input.getBindingText("Menu"))
		expect(ui.find(column, "ActionLights").Key.Text.Text).never.toBe("")
		local seen = {}
		Input.Action:Connect(function(actionId, pressed)
			if pressed then
				table.insert(seen, actionId)
			end
		end)
		ui.env.clearFired()
		ui.click(ui.find(column, "ActionCamera"))
		ui.click(ui.find(column, "ActionLights"))
		ui.env.flush()
		expect(table.find(seen, "CameraCycle")).toBeTruthy()
		expect(table.find(seen, "LightsUp")).toBeTruthy()
		expect(#ui.env.fired("SetEmergency")).toBe(1)
	end)

	t.it("shows speed in the chosen unit, gear letters and the transmission tag", function()
		local ui, Hud, Vehicle = driving()
		local Units = ui.module("Core/Units")
		local gui = ui.gui("Hud")
		local state = Vehicle.getState()
		state.speed = Units.fromMph(72.3)
		state.gear = -1
		Hud.refresh()
		expect(ui.find(gui, "Speed").Text).toBe("72")
		expect(ui.find(gui, "Unit").Text).toBe("MPH")
		expect(ui.find(gui, "Gear").Text).toBe("R")
		expect(ui.find(gui, "Transmission").Text).toBe("A")
		state.gear = 0
		Hud.refresh()
		expect(ui.find(gui, "Gear").Text).toBe("N")
		state.gear = 4
		ui.controller("ProfileController").setSetting("speedUnit", "kph")
		ui.controller("ProfileController").setSetting("transmission", "manual")
		state.transmission = "manual"
		ui.env.flush()
		Hud.refresh()
		expect(ui.find(gui, "Speed").Text).toBe(tostring(math.floor(Units.toKph(Units.fromMph(72.3)) + 0.5)))
		expect(ui.find(gui, "Unit").Text).toBe("KM/H")
		expect(ui.find(gui, "Gear").Text).toBe("4")
		expect(ui.find(gui, "Transmission").Text).toBe("M")
	end)

	t.it("lights the segmented rev bar, paints the redline zone and ticks every 1000 rpm", function()
		local ui, Hud, Vehicle = driving()
		local gui = ui.gui("Hud")
		local ring = ui.find(gui, "Rpm")
		local state = Vehicle.getState()
		state.rpm = state.redline * 1.12 * 0.5
		Hud.refresh()
		local lit = 0
		for _, segment in ring:GetChildren() do
			if segment.BackgroundTransparency == 0 then
				lit += 1
			end
		end
		expect(lit).toBe(20) -- half of 40 segments
		-- the last segment sits in the redline zone even when unlit
		local Theme = ui.module("UI/Theme")
		expect(ring:FindFirstChild("40").BackgroundColor3).toEqual(Theme.Color.Redline)
		expect(ring:FindFirstChild("1").BackgroundColor3).toEqual(Theme.Color.Text)
		-- segments run left to right in one row
		expect(ring:FindFirstChild("2").Position.X.Offset).toBeGreaterThan(ring:FindFirstChild("1").Position.X.Offset)
		expect(ring:FindFirstChild("2").Position.Y.Offset).toBe(ring:FindFirstChild("1").Position.Y.Offset)
		-- a tick per 1000 rpm up to the gauge's full scale
		local maxRpm = state.redline * 1.12
		local ticks = ui.find(gui, "RpmTicks")
		for index = 0, 9 do
			local tick = ticks:FindFirstChild("Tick" .. index)
			expect(tick.Visible).toBe(index * 1000 <= maxRpm)
			if tick.Visible then
				expect(tick.Position.X.Scale).toBeNear(index * 1000 / maxRpm, 1e-6)
			end
		end
	end)

	t.it("updates text at most 10 times a second and only writes on change", function()
		local ui, Hud, Vehicle = driving()
		local gui = ui.gui("Hud")
		local speedLabel = ui.find(gui, "Speed")
		local writes = 0
		local Units = ui.module("Core/Units")
		local state = Vehicle.getState()
		-- count Text writes through the property-changed shim by sampling
		local last = speedLabel.Text
		for frame = 1, 60 do
			state.speed = Units.fromMph(frame) -- changes every frame
			Hud.step(1 / 60)
			if speedLabel.Text ~= last then
				writes += 1
				last = speedLabel.Text
			end
		end
		expect(writes).toBeLessOrEqual(Hud.TEXT_HZ + 1)
		expect(writes).toBeGreaterOrEqual(Hud.TEXT_HZ - 1)
	end)

	t.it("describes the location from the road graph and shows the lane's speed limit", function()
		local ui, Hud, Vehicle = driving()
		local gui = ui.gui("Hud")
		local WorldData = ui.module("World/WorldData")
		local world = WorldData.get()
		local lane = world.plan.lanes[1]
		local position, direction = world.graph:sample(lane.id, 20)
		local model = Vehicle.getModel()
		model:PivotTo(ui.env.roblox.CFrame.lookAt(position, position + direction))
		Hud.refresh()
		local Format = ui.module("UI/Format")
		expect(ui.find(gui, "Road").Text).toBe(string.upper(lane.roadName))
		expect(ui.find(gui, "LimitUs").Visible).toBe(true)
		expect(ui.find(gui, "LimitUs"):FindFirstChild("Value").Text).toBe(
			tostring(Format.limitValue(lane.speedLimit, "mph"))
		)
		expect(ui.find(gui, "Heading").Text).toBe(Format.compass(direction))
		ui.controller("ProfileController").setSetting("speedUnit", "kph")
		ui.env.flush()
		Hud.refresh()
		expect(ui.find(gui, "LimitRound").Visible).toBe(true)
		expect(ui.find(gui, "LimitUs").Visible).toBe(false)
	end)

	t.it("sends light stage, siren tone and horn requests and reads the chips back from the model", function()
		local ui, Hud, Vehicle = driving()
		local gui = ui.gui("Hud")
		local GameConfig = ui.module("Config/GameConfig")
		ui.env.clearFired()
		ui.press("LightsUp")
		local sent = ui.env.fired("SetEmergency")
		expect(#sent).toBe(1)
		expect(sent[1].args[1]).toBe(1)
		expect(sent[1].args[2]).toBe(GameConfig.SirenTones[1])

		local model = Vehicle.getModel()
		model:SetAttribute(GameConfig.VehicleAttributes.LightStage, 3)
		model:SetAttribute(GameConfig.VehicleAttributes.SirenTone, "yelp")
		Hud.refresh()
		local Theme = ui.module("UI/Theme")
		local lights = ui.find(gui, "ActionLights")
		local siren = ui.find(gui, "ActionSiren")
		expect(lights.Tag.Visible).toBe(true)
		expect(ui.hasText(lights, "CODE 3")).toBe(true)
		expect(ui.hasText(siren, "YELP")).toBe(true)
		expect(ui.find(lights, "LampL").BackgroundColor3).toEqual(Theme.Color.PoliceRed)
		expect(ui.find(lights, "LampR").BackgroundColor3).toEqual(Theme.Color.PoliceBlue)

		ui.env.clearFired()
		ui.press("SirenCycle") -- at code 3: next tone after yelp
		local cycled = ui.env.fired("SetEmergency")
		expect(cycled[1].args[1]).toBe(3)
		local tones = GameConfig.SirenTones
		expect(cycled[1].args[2]).toBe(tones[(table.find(tones, "yelp") :: number) % #tones + 1])

		ui.env.clearFired()
		local Input = ui.controller("InputController")
		Input.press("Horn", true)
		Input.press("Horn", false)
		ui.env.flush()
		local horn = ui.env.fired("SetHorn")
		expect(#horn).toBe(2)
		expect(horn[1].args[1]).toBe(true)
		expect(horn[2].args[1]).toBe(false)
	end)

	t.it("shows the unit status cell with the call sign and hides for the menu", function()
		local ui, Hud = driving()
		local gui = ui.gui("Hud")
		ui.env.receive("DispatchLine", {
			id = 1,
			speaker = "system",
			voice = "delta",
			priority = 1,
			text = "",
			segments = { "status.EnRoute", "callsign.4-Henry-21" },
		})
		ui.env.flush()
		Hud.refresh()
		local chip = ui.find(gui, "Status")
		expect(ui.hasText(chip, "EN ROUTE")).toBe(true)
		expect(ui.hasText(chip, "4-HENRY-21")).toBe(true)
		Hud.setHidden("menu", true)
		expect(gui.Enabled).toBe(false)
		Hud.setHidden("menu", false)
		expect(gui.Enabled).toBe(true)
	end)

	t.it("shows rank, shift score, pay multiplier and the last gain; switches cells in a pursuit", function()
		local ui, Hud = driving()
		local gui = ui.gui("Hud")
		local Ranks = ui.module("Config/Ranks")
		local RankMath = ui.module("Progression/RankMath")
		local HudPanels = ui.module("UI/HudPanels")
		-- 800 XP: Trooper (500) towards Trooper First Class (1,500): 30 %
		ui.profile(function(p)
			p.xp = 800
			p.credits = 4200
			p.conduct = 92
		end)
		ui.env.advance(0.2, 4)
		Hud.refresh()
		expect(ui.find(gui, "RankTitle").Text).toBe("TROOPER")
		expect(ui.find(gui, "RankIndex").Text).toBe("RANK 2")
		expect(ui.find(gui, "Percent").Text).toBe("30%")
		expect(ui.find(gui, "NextTitle").Text).toBe("NEXT: " .. string.upper(Ranks.list[3].title))
		expect(ui.find(gui, "XpBar").Fill.Size.X.Scale).toBeNear(0.3, 0.006)
		expect(ui.find(gui, "Credits").Text).toBe("$4,200")
		-- pay pill: rank pay grade x the Exemplary conduct bonus
		local pill = ui.find(gui, "Pill")
		expect(pill.Value.Text).toBe(string.format("%.2fX", RankMath.pay(2) * 1.10))
		expect(pill.Caption.Text).toBe("PAY")
		expect(ui.find(gui, "CellB").Value.Text).toBe("92")
		expect(ui.find(gui, "CellA").Caption.Text).toBe("SHIFT")
		-- the shift score counts XP earned since taking the wheel
		local points = ui.find(gui, "Points").Value
		local before = points.Text
		ui.profile(function(p)
			p.xp = 860
			p.credits = 4350
			p.conduct = 92
		end)
		ui.env.advance(0.2, 2)
		Hud.refresh()
		expect(points.Text).never.toBe(before)
		local gain = ui.find(gui, "Score").Gain
		expect(gain.Visible).toBe(true)
		expect(gain.Text).toBe(HudPanels.gainText(150, 60))
		expect(ui.find(gui, "Money").Gain.Text).toBe("+$150")
		expect(ui.find(gui, "Credits").Text).toBe("$4,350")
		ui.env.advance(0.5, 10) -- the gain fades after GAIN_SECONDS
		expect(gain.Visible).toBe(false)
		-- pure helpers
		local cells = HudPanels.pursuitCells("Pursuit", "4-Henry-21", 75, 3, 1.06)
		expect(cells.a.value).toBe("1:15")
		expect(cells.b.value).toBe("3X")
		expect(cells.pill.value).toBe("1.06X")
		expect(cells.pill.caption).toBe("ARREST")
		expect(HudPanels.rankState(RankMath.xpForRank(#Ranks.list)).nextTitle).toBe("MAX RANK")
		expect(HudPanels.gainText(0, 0)).toBe("")
	end)

	t.it("shows a highway run: factors, gold points running out, each pass and how it ended", function()
		local ui, Hud = driving()
		local gui = ui.gui("Hud")
		local Theme = ui.module("UI/Theme")
		ui.profile()
		local state = {
			points = 641874,
			passes = 31,
			speedX = 9.13,
			closeX = 1.04,
			comboX = 4.1,
			total = 38.93,
			hold = 0.4,
		}
		ui.env.receive("HighwayRun", state)
		Hud.refresh()
		ui.env.advance(0.1, 2)
		expect(ui.find(gui, "Status").Value.Text).toBe("9.1X")
		expect(ui.find(gui, "Status").Caption.Text).toBe("SPEED")
		expect(ui.find(gui, "CellA").Value.Text).toBe("1.0X")
		expect(ui.find(gui, "CellB").Caption.Text).toBe("COMBO")
		expect(ui.find(gui, "Pill").Value.Text).toBe("38.9X")
		local bar = ui.find(gui, "Points")
		expect(bar.Value.Text).toBe("641,874 PTS")
		expect(bar.PointsCaption.Text).toBe("RUN")
		expect(bar.BackgroundColor3).toEqual(Theme.Color.Rank)
		expect(bar.Hold.Visible).toBe(true)
		expect(bar.Hold.Size.X.Scale).toBeNear(0.4, 1e-6)
		ui.env.receive("HighwayPass", 9400, true)
		local gain = ui.find(gui, "Score").Gain
		expect(gain.Visible).toBe(true)
		expect(gain.Text).toContain("+9,400")
		expect(gain.Text).toContain("THREADED")
		ui.env.receive("HighwayEnd", {
			crashed = true,
			shown = true,
			points = 651274,
			passes = 32,
			credits = 807,
			best = false,
		})
		expect(gain.Text).toContain("CRASHED  651,274")
		expect(gain.Text).toContain("+$807")
		ui.env.advance(0.1, 2)
		expect(bar.PointsCaption.Text).toBe("SHIFT")
		expect(bar.Hold.Visible).toBe(false)
		expect(bar.BackgroundColor3).toEqual(Theme.Color.Points)
		-- phones: the strip is there only while a run is on
		Hud.setLayout("touch")
		ui.env.advance(0.5, 10)
		expect(ui.find(gui, "Score").Visible).toBe(false)
		ui.env.receive("HighwayRun", state)
		ui.env.advance(0.1, 2)
		expect(ui.find(gui, "Score").Visible).toBe(true)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("moves the speedometer and credits under the minimap on touch and hides the edge widgets", function()
		local ui, Hud = driving("touch")
		local gui = ui.gui("Hud")
		Hud.setLayout("touch")
		local HudLayout = ui.module("UI/HudLayout")
		local cluster = ui.find(gui, "SpeedCluster")
		-- left column between the minimap and the steering pad, scaled to fit
		expect(cluster.AnchorPoint.X).toBe(0)
		expect(cluster.Position.X.Offset).toBe(HudLayout.MARGIN)
		expect(cluster.Position.Y.Offset).toBe(HudLayout.UNDER_MINIMAP)
		local function scaleOf(item)
			local fit = item:FindFirstChild("FitScale") -- only made when the zone is smaller than the widget
			return if fit then fit.Scale else 1
		end
		expect(scaleOf(cluster)).toBeLessOrEqual(HudLayout.TOUCH_CLUSTER_SCALE + 1e-6)
		expect(ui.find(gui, "Money").Position.X.Offset).toBe(HudLayout.MARGIN)
		expect(ui.find(gui, "RankBar").Visible).toBe(false)
		expect(ui.find(gui, "Location").Visible).toBe(false)
		expect(ui.find(gui, "Score").Visible).toBe(false)
		Hud.setLayout("default")
		expect(cluster.AnchorPoint.X).toBe(1)
		expect(scaleOf(cluster)).toBe(1)
		expect(ui.find(gui, "RankBar").Visible).toBe(true)
		expect(ui.find(gui, "Score").Visible).toBe(true)
	end)

	t.it("clean style: one ring gauge, the rest only while a run, call or pursuit needs it", function()
		local ui, Hud, Vehicle = driving()
		local gui = ui.gui("Hud")
		local Profile = ui.controller("ProfileController")
		local Dispatch = ui.controller("DispatchController")
		local Minimap = ui.controller("MinimapController")
		local mapHidden = false
		Minimap.setHidden = function(reason, hidden)
			expect(reason).toBe("hudStyle")
			mapHidden = hidden
		end
		local function visible(name)
			return ui.find(gui, name).Visible
		end
		local others = { "SpeedCluster", "RankBar", "Money", "Actions", "Score", "Location" }
		expect(ui.find(gui, "RingGauge")).toBeNil()
		Profile.setSetting("hudStyle", "clean")
		ui.env.advance(0.1, 3)
		for _, name in others do
			expect(visible(name)).toBe(false)
		end
		expect(visible("RingGauge")).toBe(true)
		expect(mapHidden).toBe(true)
		-- it shows what the big one shows
		local ring = ui.find(gui, "RingGauge")
		local state = Vehicle.getState()
		state.speed, state.gear, state.rpm = 187 * 1.5966, 5, state.redline
		Hud.refresh()
		expect(ring.Gear.Text).toBe(ui.find(gui, "SpeedCluster").Gear.Text)
		expect(ring.Speed.Text).toBe(ui.find(gui, "SpeedCluster").Speed.Text)
		expect(ring.Unit.Text).toBe("MPH")
		-- a call brings the map and the street back, not the tiles
		local active = Dispatch.getActive
		Dispatch.getActive = function()
			return { phase = "EnRoute", mode = "call" }
		end
		ui.env.advance(0.1, 3)
		expect(mapHidden).toBe(false)
		expect(visible("Location")).toBe(true)
		expect(visible("RankBar")).toBe(false)
		Dispatch.getActive = active
		ui.env.advance(0.1, 3)
		expect(mapHidden).toBe(true)
		-- a highway run shows its score
		ui.env.receive("HighwayRun", {
			points = 1200,
			passes = 3,
			speedX = 2,
			closeX = 1,
			comboX = 1.2,
			total = 2.4,
			hold = 0.8,
		})
		ui.env.advance(0.1, 2)
		expect(visible("Score")).toBe(true)
		Hud.setLayout("touch")
		expect(visible("RingGauge")).toBe(true)
		expect(ring.AnchorPoint.X).toBe(0)
		Hud.setLayout("default")
		Profile.setSetting("hudStyle", "full")
		ui.env.advance(0.1, 3)
		for _, name in others do
			expect(visible(name)).toBe(true)
		end
		expect(visible("RingGauge")).toBe(false)
		expect(mapHidden).toBe(false)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("stays within its instance budget", function()
		local ui = driving()
		local count = #ui.gui("Hud"):GetDescendants()
		print(string.format("[measure] driving HUD: %d instances", count))
		-- rank bar, score panel, six drawn action tiles, speedometer with a
		-- 40-segment rev bar, road sign, credits: built once, never per frame
		expect(count).toBeLessThan(300)
	end)
end
