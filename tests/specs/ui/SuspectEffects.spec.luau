-- Tyre smoke and squeal at the suspect's car while it makes a move.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local function setup()
		local ui = UiEnv.new(t, {
			controllers = {
				"ProfileController",
				"InputController",
				"AudioController",
				"VehicleController",
				"DispatchController",
				"PursuitController",
				"TrafficController",
			},
		})
		local roblox = ui.env.roblox
		local state = {
			hud = nil,
			car = { cframe = roblox.CFrame.new(100, 5, -40), speed = 180 },
		}
		ui.controller("PursuitController").getTarget = function()
			return state.hud
		end
		ui.controller("DispatchController").getActive = function()
			return { id = 5, suspectCarId = 12 }
		end
		ui.controller("TrafficController").getCar = function(id: number)
			return if id == 12 then state.car else nil
		end
		return ui, ui.controller("SuspectEffectsController"), state
	end

	t.it("smokes only while a tyre-working move is under way, at speed", function()
		local _, Effects = setup()
		local function effort(fields: any, speed: number): (number, number)
			return Effects.effort(fields, speed)
		end
		expect((effort(nil, 200))).toBe(0)
		expect((effort({ move = "brake", moveNow = false }, 200))).toBe(0) -- only announced
		expect((effort({ move = "run", moveNow = true }, 200))).toBe(0)
		expect((effort({ move = "brake", moveNow = true }, 10))).toBe(0)
		local smoke, squeal = effort({ move = "slip", moveNow = true }, 200)
		expect(smoke).toBe(1)
		expect(squeal).toBe(1)
	end)

	t.it("follows the car and cleans up when the pursuit ends", function()
		local ui, Effects, state = setup()
		Effects.step(1 / 60)
		expect(ui.env.workspace:FindFirstChild("SuspectEffects")).toBeNil()

		state.hud = { mode = "pursuit", move = "brake", moveNow = true }
		Effects.step(1 / 60)
		local rig = ui.env.workspace:FindFirstChild("SuspectEffects")
		expect(rig).toBeTruthy()
		expect(rig.Anchored).toBe(true)
		expect(rig.CanCollide).toBe(false)
		expect(rig.CFrame.Position.X).toBe(100)
		local emitters = {}
		for _, item in rig:GetDescendants() do
			if item:IsA("ParticleEmitter") then
				table.insert(emitters, item)
			end
		end
		expect(#emitters).toBe(2)
		expect(emitters[1].Rate).toBeGreaterThan(20)

		state.car.cframe = ui.env.roblox.CFrame.new(160, 5, -40)
		state.hud = { mode = "pursuit" }
		Effects.step(1 / 60)
		expect(rig.CFrame.Position.X).toBe(160)
		expect(emitters[1].Rate).toBe(0)

		state.hud = nil
		Effects.step(1 / 60)
		expect(ui.env.workspace:FindFirstChild("SuspectEffects")).toBeNil()
		expect(ui.env.errors()).toEqual({})
	end)
end
