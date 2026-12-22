-- InputController: keyboard / gamepad / touch axes, smoothing, actions, devices.

return function(t)
	local expect = t.expect
	local env, Input, UIS, Enum, Vector3

	local function boot(fps: number?)
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 900)
		Enum = env.roblox.Enum
		Vector3 = env.roblox.Vector3
		UIS = env.game:GetService("UserInputService")
		Input = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/InputController")
		Input:Init()
		Input:Start()
		env.flush()
		return 1 / (fps or 60)
	end

	local function key(code: any, down: boolean, processed: boolean?)
		local input = { KeyCode = code, UserInputType = Enum.UserInputType.Keyboard, Position = Vector3.new(0, 0, 0) }
		env.signal(UIS, if down then "InputBegan" else "InputEnded"):Fire(input, processed == true)
	end

	local function pad(code: any, name: string, position: any?)
		local input =
			{ KeyCode = code, UserInputType = Enum.UserInputType.Gamepad1, Position = position or Vector3.new(0, 0, 0) }
		env.signal(UIS, name):Fire(input, false)
	end

	t.it("keyboard throttle, brake and handbrake follow held keys", function()
		local dt = boot()
		key(Enum.KeyCode.W, true)
		key(Enum.KeyCode.Space, true)
		env.advance(dt, 60)
		local drive = Input.getDrive()
		expect(drive.throttle).toBeNear(1, 1e-3)
		expect(drive.brake).toBe(0)
		expect(drive.handbrake).toBe(true)
		key(Enum.KeyCode.W, false)
		key(Enum.KeyCode.Space, false)
		key(Enum.KeyCode.Down, true)
		env.advance(dt, 60)
		expect(drive.throttle).toBe(0)
		expect(drive.brake).toBeNear(1, 1e-3)
		expect(drive.handbrake).toBe(false)
	end)

	t.it("ignores input that begins game-processed, but never sticks a key", function()
		local dt = boot()
		key(Enum.KeyCode.W, true, true)
		env.advance(dt, 30)
		expect(Input.getDrive().throttle).toBe(0)
		local fired = {}
		Input.Action:Connect(function(id, pressed)
			table.insert(fired, id .. tostring(pressed))
		end)
		key(Enum.KeyCode.Q, true, true)
		key(Enum.KeyCode.Q, false, false)
		env.flush()
		expect(#fired).toBe(0)
	end)

	t.it("keyboard steering is smoothed identically at 30 and 240 FPS", function()
		local values = {}
		for _, fps in { 30, 240 } do
			local dt = boot(fps)
			key(Enum.KeyCode.D, true)
			env.advance(dt, math.floor(0.2 * fps + 0.5))
			values[fps] = Input.getDrive().steer
		end
		expect(values[30]).toBeNear(values[240], 1e-6)
		expect(values[30]).toBeBetween(0.6, 0.95)
		-- and returns to exactly centre after release
		local dt = boot(60)
		key(Enum.KeyCode.A, true)
		env.advance(dt, 30)
		expect(Input.getDrive().steer).toBeLessThan(-0.9)
		key(Enum.KeyCode.A, false)
		env.advance(dt, 90)
		expect(Input.getDrive().steer).toBe(0)
	end)

	t.it("gamepad stick has a dead zone and triggers are analog", function()
		local dt = boot()
		pad(Enum.KeyCode.Thumbstick1, "InputChanged", Vector3.new(0.08, 0, 0))
		pad(Enum.KeyCode.ButtonR2, "InputChanged", Vector3.new(0, 0, 0.5))
		env.advance(dt, 60)
		local drive = Input.getDrive()
		expect(drive.steer).toBe(0)
		expect(drive.throttle).toBeNear(0.5, 1e-3)
		pad(Enum.KeyCode.Thumbstick1, "InputChanged", Vector3.new(-1, 0, 0))
		env.advance(dt, 60)
		expect(drive.steer).toBeNear(-1, 1e-3)
		expect(Input.getDevice()).toBe("gamepad")
		pad(Enum.KeyCode.ButtonA, "InputBegan")
		env.advance(dt)
		expect(drive.handbrake).toBe(true)
	end)

	t.it("touch axes feed the same drive input and are clamped", function()
		local dt = boot()
		Input.setTouchDrive(2, nil, -0.5, true)
		env.advance(dt, 60)
		local drive = Input.getDrive()
		expect(drive.throttle).toBeNear(1, 1e-3)
		expect(drive.steer).toBeNear(-0.5, 1e-3)
		expect(drive.handbrake).toBe(true)
		Input.setTouchDrive(0 / 0, nil, nil, nil) -- NaN is ignored like nil
		env.advance(dt, 10)
		expect(drive.throttle).toBeNear(1, 1e-3)
		Input.setTouchDrive(0, 0.3, nil, false)
		env.advance(dt, 60)
		expect(drive.throttle).toBe(0)
		expect(drive.brake).toBeNear(0.3, 1e-3)
		expect(drive.steer).toBeNear(-0.5, 1e-3)
	end)

	t.it("fires action ids on press and release, from keys, buttons and touch", function()
		boot()
		local fired = {}
		Input.Action:Connect(function(id, pressed)
			table.insert(fired, id .. ":" .. tostring(pressed))
		end)
		key(Enum.KeyCode.Q, true)
		key(Enum.KeyCode.Q, false)
		key(Enum.KeyCode.LeftShift, true)
		pad(Enum.KeyCode.DPadRight, "InputBegan")
		Input.press("Secure", true)
		env.flush()
		expect(fired).toEqual({ "LightsUp:true", "LightsUp:false", "Boost:true", "SirenCycle:true", "Secure:true" })
	end)

	t.it("binds every action id of the contract", function()
		boot()
		for _, id in
			{
				"LightsUp",
				"LightsDown",
				"SirenCycle",
				"Horn",
				"SignalLeft",
				"SignalRight",
				"Hazard",
				"RadarLock",
				"RadarAntenna",
				"Respond",
				"Decline",
				"Gadget1",
				"Gadget2",
				"Boost",
				"CameraCycle",
				"LookBack",
				"ShiftUp",
				"ShiftDown",
				"ExitVehicle",
				"Recover",
				"Menu",
				"Map",
				"Secure",
			}
		do
			expect(Input.BINDINGS[id]).toBeTruthy()
			expect(Input.BINDINGS[id][1]).toBeTruthy()
		end
	end)

	t.it("binding text follows the device", function()
		local dt = boot()
		expect(Input.getDevice()).toBe("keyboard")
		expect(Input.getBindingText("LightsUp")).toBe("Q")
		expect(Input.getBindingText("Boost")).toBe("Shift")
		expect(Input.getBindingText("Nope")).toBe("")
		local changes = {}
		Input.DeviceChanged:Connect(function(device)
			table.insert(changes, device)
		end)
		pad(Enum.KeyCode.ButtonR1, "InputBegan")
		env.advance(dt)
		expect(Input.getBindingText("Boost")).toBe("RB")
		expect(Input.getBindingText("ShiftDown")).toBe("")
		env.signal(UIS, "InputBegan"):Fire(
			{ KeyCode = Enum.KeyCode.F12, UserInputType = Enum.UserInputType.Touch, Position = Vector3.new(0, 0, 0) },
			false
		)
		env.flush()
		expect(Input.getBindingText("Boost")).toBe("")
		expect(changes).toEqual({ "gamepad", "touch" })
	end)

	t.it("hides default touch controls while driving and restores them", function()
		local dt = boot()
		local GuiService = env.game:GetService("GuiService")
		GuiService.TouchControlsEnabled = true
		key(Enum.KeyCode.W, true)
		env.advance(dt, 10)
		Input.setDriving(true)
		expect(GuiService.TouchControlsEnabled).toBe(false)
		expect(Input.isDriving()).toBe(true)
		Input.setDriving(false)
		expect(GuiService.TouchControlsEnabled).toBe(true)
	end)

	t.it("drops held keys when the window loses focus", function()
		local dt = boot()
		key(Enum.KeyCode.W, true)
		env.advance(dt, 30)
		env.signal(UIS, "WindowFocusReleased"):Fire()
		env.advance(dt, 60)
		expect(Input.getDrive().throttle).toBe(0)
	end)
end
