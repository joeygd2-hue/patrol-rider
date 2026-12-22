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
		"HudController",
	}

	local function driving(device: string?)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
		ui.profile()
		if device then
			ui.device(device)
		end
		ui.sit()
		ui.env.advance(1 / 60, 3)
		return ui, ui.controller("HudController"), ui.controller("VehicleController")
	end

	t.it("builds the HUD for keyboard, gamepad and touch without errors and stays hidden on foot", function()
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.device(device)
			local gui = ui.gui("Hud")
			expect(gui).toBeTruthy()
			expect(gui.ResetOnSpawn).toBe(false)
			expect(gui.Enabled).toBe(false) -- not driving yet
			ui.sit()
			ui.env.advance(1 / 60, 3)
			expect(gui.Enabled).toBe(true)
			expect(ui.env.errors()).toEqual({})
			-- the binding glyphs follow the device (touch shows none)
			local key = ui.find(gui, "Emergency"):FindFirstChild("Key", true)
			if device == "touch" then
				expect(key.Visible).toBe(false)
			else
				expect(key.Visible).toBe(true)
			end
		end
	end)

	t.it("keeps every widget in the bottom-right, clear of the centre of the road view", function()
		local ui = driving()
		local root = ui.gui("Hud").Root
		for _, child in root:GetChildren() do
			if child:IsA("GuiObject") then
				expect(child.AnchorPoint.X).toBe(1)
				expect(child.AnchorPoint.Y).toBe(1)
				expect(child.Position.X.Scale).toBe(1)
				expect(child.Position.Y.Scale).toBe(1)
				-- right edge minus offset minus width stays right of the centre third
				local left = 1920 + child.Position.X.Offset - child.Size.X.Offset
				expect(left).toBeGreaterThan(1920 * 2 / 3 - 400)
			end
		end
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

	t.it("lights the RPM arc and paints the redline zone", function()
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
		local strip = ui.find(gui, "Emergency")
		expect(ui.hasText(strip, "CODE 3")).toBe(true)
		expect(ui.hasText(strip, "YELP")).toBe(true)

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

	t.it("shows the unit status chip with the call sign and hides for the menu", function()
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

	t.it("stays within its instance budget", function()
		local ui = driving()
		local count = #ui.gui("Hud"):GetDescendants()
		print(string.format("[measure] driving HUD: %d instances", count))
		expect(count).toBeLessThan(260)
	end)
end
