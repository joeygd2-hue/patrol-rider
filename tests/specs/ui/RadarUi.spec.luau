-- Radar head: three windows, chevrons, antenna modes, lock badge, over-limit
-- helper, plate reader, themes, lock tone and the initiate-stop prompt.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"TrafficController",
		"DispatchController",
		"RadarController",
		"RadarUiController",
	}

	local function setup(device: string?)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS, reducedMotion = true })
		ui.profile()
		if device then
			ui.device(device)
		end
		ui.sit()
		ui.env.flush()
		return ui, ui.controller("RadarUiController"), ui.controller("RadarController")
	end

	local function contact(Units: any, mph: number, limitMph: number, fields: { [string]: any }?): any
		local base = {
			carId = 3,
			speed = Units.fromMph(mph),
			range = 200,
			direction = "approaching",
			strength = 0.8,
			overLimit = Units.fromMph(mph - limitMph),
		}
		for key, value in fields or {} do
			base[key] = value
		end
		return base
	end

	t.it("builds for every device, shows while driving and sits bottom left, clear of the car", function()
		for _, device in { "keyboard", "gamepad" } do
			local ui = setup(device)
			local gui = ui.gui("Radar")
			expect(gui.Enabled).toBe(true)
			expect(gui.ResetOnSpawn).toBe(false)
			local head = ui.find(gui, "Radar")
			local HudLayout = ui.module("UI/HudLayout")
			-- stacked over the credits at the left edge
			expect(head.AnchorPoint.X).toBe(0)
			expect(head.AnchorPoint.Y).toBe(1)
			expect(head.Position.X.Scale).toBe(0)
			expect(head.Position.Y.Scale).toBe(1)
			expect(head.Position.X.Offset).toBe(HudLayout.MARGIN)
			expect(-head.Position.Y.Offset).toBe(HudLayout.MARGIN + HudLayout.MONEY_SIZE.Y + 12)
			-- right edge left of the car's band (35 % of the width)
			expect(head.Position.X.Offset + head.Size.X.Offset).toBeLessOrEqual(
				1920 * HudLayout.CLEAR_X0 - HudLayout.CLEAR_GAP
			)
			local prompt = ui.find(gui, "StopPrompt")
			expect(-prompt.Position.Y.Offset).toBe(-head.Position.Y.Offset + head.Size.Y.Offset + 8)
			expect(ui.env.errors()).toEqual({})
		end
	end)

	t.it("shows TARGET, FAST and PATROL readings with chevrons, the limit and the over helper", function()
		local ui, RadarUi, Radar = setup()
		local Units = ui.module("Core/Units")
		local gui = ui.gui("Radar")
		local state = Radar.getState()
		state.front.strongest = contact(Units, 72, 65)
		state.front.fastest = contact(Units, 104, 65, { carId = 4, direction = "receding" })
		state.patrolSpeed = Units.fromMph(65)
		RadarUi.refresh()
		expect(ui.find(gui, "Target").Digits.Text).toBe("072")
		expect(ui.find(gui, "Fast").Digits.Text).toBe("104")
		expect(ui.find(gui, "Patrol").Digits.Text).toBe("065")
		expect(ui.find(gui, "Target").Ghost.Text).toBe("888")
		expect(ui.find(gui, "Target").Chevron.Rotation).toBe(180) -- closing
		expect(ui.find(gui, "Fast").Chevron.Rotation).toBe(0) -- moving away
		expect(ui.find(gui, "Over").Text).toBe("+39 OVER")
		expect(ui.find(gui, "Limit").Text).toBe("LIMIT 65")
		local Theme = ui.module("UI/Theme")
		expect(RadarUi.overColor(39)).toEqual(ui.env.roblox.Color3.fromRGB(255, 120, 40))
		expect(RadarUi.overColor(45)).toEqual(Theme.Color.Pursuit)
		expect(RadarUi.overColor(5)).toEqual(Theme.Color.TextDim)
		-- empty beam
		state.front.strongest, state.front.fastest = nil, nil
		RadarUi.refresh()
		expect(ui.find(gui, "Target").Digits.Text).toBe("---")
		expect(ui.find(gui, "Status").Text).toBe("NO TARGET")
	end)

	t.it("locks with the RadarLock action, shows LOCK and plays the lock tone", function()
		local ui, RadarUi, Radar = setup()
		local Units = ui.module("Core/Units")
		local Audio = ui.controller("AudioController")
		Audio.setManifest({ radar_beep = { asset = "rbxassetid://55", bus = "ui" } })
		ui.env.onInvoke("RadarLock", function()
			return true, true, Units.fromMph(104), Units.fromMph(39)
		end)
		local state = Radar.getState()
		state.front.strongest = contact(Units, 72, 65)
		state.front.fastest = contact(Units, 104, 65, { carId = 4 })
		local plays = Audio.stats().plays
		ui.press("RadarLock")
		local gui = ui.gui("Radar")
		expect(state.front.locked).toBeTruthy()
		expect(ui.find(gui, "Lock").Visible).toBe(true)
		expect(ui.find(gui, "Fast").Caption.Text).toBe("LOCK")
		expect(Audio.stats().plays).toBe(plays + 1)
		ui.press("RadarLock") -- release
		expect(state.front.locked).toBeNil()
		expect(ui.find(gui, "Lock").Visible).toBe(false)
		expect(RadarUi).toBeTruthy()
	end)

	t.it("cycles FRONT, REAR, BOTH and shows the urgent antenna in BOTH", function()
		local ui, RadarUi, Radar = setup()
		local Units = ui.module("Core/Units")
		local gui = ui.gui("Radar")
		expect(RadarUi.getMode()).toBe("front")
		ui.press("RadarAntenna")
		expect(RadarUi.getMode()).toBe("rear")
		local state = Radar.getState()
		expect(state.front.enabled).toBe(false)
		expect(state.rear.enabled).toBe(true)
		ui.press("RadarAntenna")
		expect(RadarUi.getMode()).toBe("both")
		expect(state.front.enabled).toBe(true)
		state.rear.fastest = contact(Units, 98, 65, { carId = 9 })
		state.front.strongest = contact(Units, 60, 65, { overLimit = 0 })
		RadarUi.refresh()
		expect(ui.hasText(ui.find(gui, "Antenna"), "BOTH · REAR")).toBe(true)
		ui.press("RadarAntenna")
		expect(RadarUi.getMode()).toBe("front")
	end)

	t.it("reads plates and flags BOLO hits", function()
		local ui, RadarUi, Radar = setup()
		local state = Radar.getState()
		state.plate = { carId = 3, plate = "7km241", range = 80, suspect = false }
		RadarUi.refresh()
		local gui = ui.gui("Radar")
		expect(ui.find(gui, "Plate").Text).toBe("PLATE 7KM241")
		state.plate = { carId = 5, plate = "zx9", range = 60, suspect = true }
		RadarUi.refresh()
		expect(ui.find(gui, "Plate").Text).toBe("BOLO ZX9")
	end)

	t.it("applies the radar theme with day and night variants", function()
		local ui, RadarUi = setup()
		local Views = ui.module("UI/RadarViews")
		local gui = ui.gui("Radar")
		ui.controller("ProfileController").setSetting("radarTheme", "ice")
		ui.env.flush()
		local day = Views.theme("ice", false)
		expect(ui.find(gui, "Target").Digits.TextColor3).toEqual(day.digits)
		ui.env.game:GetService("Lighting").ClockTime = 23
		ui.controller("ProfileController").setSetting("radarTheme", "emerald")
		ui.env.flush()
		local nightTheme = Views.theme("emerald", true)
		expect(ui.find(gui, "Target").Digits.TextColor3).toEqual(nightTheme.digits)
		expect(Views.theme("unknown", false).digits).toEqual(Views.theme("amber", false).digits)
		expect(RadarUi).toBeTruthy()
	end)

	t.it("offers INITIATE STOP on a locked violator and calls InitiateStop", function()
		local ui, RadarUi, Radar = setup()
		local Units = ui.module("Core/Units")
		ui.env.onInvoke("RadarLock", function()
			return true, true, Units.fromMph(104), Units.fromMph(39)
		end)
		local called = 0
		ui.env.onInvoke("InitiateStop", function(carId)
			called += 1
			expect(carId).toBe(4)
			return true, true, 77
		end)
		local state = Radar.getState()
		state.front.fastest = contact(Units, 104, 65, { carId = 4 })
		ui.press("RadarLock")
		local promptFrame = ui.find(ui.gui("Radar"), "StopPrompt")
		expect(promptFrame.Visible).toBe(true)
		ui.press("Respond")
		expect(called).toBe(1)
		expect(RadarUi).toBeTruthy()
	end)

	t.it("does not start a stop when Respond answers a call offer", function()
		local ui, _, Radar = setup()
		local Units = ui.module("Core/Units")
		ui.env.onInvoke("RadarLock", function()
			return true, true, Units.fromMph(104), Units.fromMph(39)
		end)
		local called = 0
		ui.env.onInvoke("InitiateStop", function()
			called += 1
			return true, true, 1
		end)
		Radar.getState().front.fastest = contact(Units, 104, 65, { carId = 4 })
		ui.press("RadarLock")
		ui.env.receive("IncidentUpdate", {
			id = 3,
			kind = "speeding",
			title = "Speeding",
			phase = "Reported",
			priority = 2,
			origin = "dispatch",
			position = ui.env.roblox.Vector3.new(0, 0, 0),
			road = "Ring Road",
			district = "Downtown",
			heading = "northbound",
			vehicleColor = "red",
			vehicleClass = "sedan",
			units = {},
			createdAt = ui.env.serverTime(),
			expiresAt = ui.env.serverTime() + 12,
			difficulty = 1,
			resolve = 1,
			payout = 100,
			offeredTo = { 900 },
		})
		ui.env.flush()
		ui.env.clearFired()
		ui.press("Respond")
		expect(#ui.env.fired("RespondIncident")).toBe(1)
		expect(called).toBe(0)
	end)
end
