-- Touch controls: visible only for touch while driving, steering pad and
-- pedals feed InputController, buttons press actions, the HUD and radar move
-- out of the thumbs' corners.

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
		"PursuitController",
		"RadarController",
		"HudController",
		"RadarUiController",
		"TouchControlsController",
	}

	local function setup(device: string)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS, viewport = nil })
		ui.profile()
		ui.device(device)
		ui.sit()
		ui.env.flush()
		return ui, ui.controller("TouchControlsController"), ui.controller("InputController")
	end

	local function touch(ui: any, x: number, y: number): any
		return { UserInputType = ui.env.roblox.Enum.UserInputType.Touch, Position = ui.env.roblox.Vector3.new(x, y, 0) }
	end

	t.it("shows only for touch while driving", function()
		local ui = setup("keyboard")
		expect(ui.gui("TouchControls").Enabled).toBe(false)
		ui.device("touch")
		expect(ui.gui("TouchControls").Enabled).toBe(true)
		ui.device("gamepad")
		expect(ui.gui("TouchControls").Enabled).toBe(false)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("maps the steering pad to -1..1 with a centre dead zone", function()
		local ui, Touch = setup("touch")
		expect(Touch.steerFor(0, 0, 400)).toBe(-1)
		expect(Touch.steerFor(400, 0, 400)).toBe(1)
		expect(Touch.steerFor(200, 0, 400)).toBe(0)
		expect(Touch.steerFor(205, 0, 400)).toBe(0) -- dead zone
		expect(Touch.steerFor(300, 0, 400)).toBeNear(0.5, 1e-9)
		expect(Touch.steerFor(900, 0, 400)).toBe(1)
		expect(Touch.steerFor(10, 0, 0)).toBe(0)
		expect(ui).toBeTruthy()
	end)

	t.it("steers, throttles and brakes through InputController.setTouchDrive", function()
		local ui, Touch, Input = setup("touch")
		local gui = ui.gui("TouchControls")
		local padFrame = ui.find(gui, "SteerPad")
		padFrame.AbsolutePosition = ui.env.roblox.Vector2.new(28, 800)
		padFrame.AbsoluteSize = ui.env.roblox.Vector2.new(400, 150)
		local finger = touch(ui, 28 + 360, 860)
		ui.env.signal(padFrame, "InputBegan"):Fire(finger)
		ui.env.flush()
		expect(Touch.getSteer()).toBeNear(0.8, 1e-6)
		ui.env.signal(ui.env.game:GetService("UserInputService"), "TouchEnded"):Fire(finger, false)
		ui.env.flush()
		expect(Touch.getSteer()).toBe(0)

		local throttle = ui.find(gui, "Throttle")
		local press = touch(ui, 1800, 1000)
		ui.env.signal(throttle, "InputBegan"):Fire(press)
		ui.env.advance(1 / 60, 30)
		expect(Input.getDrive().throttle).toBeGreaterThan(0.9)
		ui.env.signal(throttle, "InputEnded"):Fire(press)
		local brake = ui.find(gui, "Brake")
		ui.env.signal(brake, "InputBegan"):Fire(press)
		ui.env.advance(1 / 60, 30)
		expect(Input.getDrive().brake).toBeGreaterThan(0.9)
		expect(Input.getDrive().throttle).toBeLessThan(0.1)
		ui.env.signal(brake, "InputEnded"):Fire(press)
		local handbrake = ui.find(gui, "Handbrake")
		ui.env.signal(handbrake, "InputBegan"):Fire(press)
		ui.env.advance(1 / 60, 1)
		expect(Input.getDrive().handbrake).toBe(true)
		ui.env.signal(handbrake, "InputEnded"):Fire(press)
		ui.env.advance(1 / 60, 1)
		expect(Input.getDrive().handbrake).toBe(false)
	end)

	t.it("presses actions from the round buttons (holds for horn and boost)", function()
		local ui, Touch, Input = setup("touch")
		local seen = {}
		Input.Action:Connect(function(actionId, pressed)
			table.insert(seen, actionId .. (if pressed then "+" else "-"))
		end)
		local press = touch(ui, 1700, 600)
		for _, id in { "Lights", "Siren", "Horn", "Radar", "Boost", "Camera", "Gadget1", "Gadget2", "Menu" } do
			local button = Touch.button(id)
			expect(button).toBeTruthy()
			ui.env.signal(button, "InputBegan"):Fire(press)
			ui.env.signal(button, "InputEnded"):Fire(press)
		end
		ui.env.flush()
		for _, expected in
			{
				"LightsUp+",
				"LightsUp-",
				"SirenCycle+",
				"Horn+",
				"Horn-",
				"RadarLock+",
				"Boost+",
				"Boost-",
				"CameraCycle+",
				"Gadget1+",
				"Gadget2+",
				"Menu+",
			}
		do
			expect(table.find(seen, expected)).toBeTruthy()
		end
	end)

	t.it("moves the HUD cluster under the minimap and the radar beside MENU on touch", function()
		local ui = setup("touch")
		local cluster = ui.find(ui.gui("Hud"), "SpeedCluster")
		expect(cluster.AnchorPoint.X).toBe(0)
		expect(cluster.Position.X.Scale).toBe(0)
		local radar = ui.find(ui.gui("Radar"), "Radar")
		expect(radar.AnchorPoint.Y).toBe(0)
		expect(radar.Position.Y.Scale).toBe(0)
		ui.device("keyboard")
		expect(cluster.AnchorPoint.X).toBe(1)
		expect(radar.AnchorPoint.Y).toBe(1)
	end)

	t.it("keeps every touch target thumb-sized and inside the safe insets", function()
		local ui = setup("touch")
		local gui = ui.gui("TouchControls")
		expect(gui.ScreenInsets).toBe(ui.env.roblox.Enum.ScreenInsets.CoreUISafeInsets)
		for _, item in gui:GetDescendants() do
			if item:IsA("TextButton") then
				expect(math.min(item.Size.X.Offset, item.Size.Y.Offset)).toBeGreaterOrEqual(56)
			end
		end
	end)
end
