-- Turn signals of the own car: stalk logic, self-cancelling after a corner,
-- requests to the server and the relay sound.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"CameraController",
		"TurnSignalController",
	}

	t.describe("stalk", function()
		local TurnSignal

		t.beforeEach(function()
			TurnSignal = t.newEnv({ side = "client" }).require("ReplicatedStorage/Shared/Vehicle/TurnSignal")
		end)

		t.it("the same button switches off, another one changes over", function()
			expect(TurnSignal.press("off", "left")).toBe("left")
			expect(TurnSignal.press("left", "left")).toBe("off")
			expect(TurnSignal.press("left", "right")).toBe("right")
			expect(TurnSignal.press("right", "hazard")).toBe("hazard")
			expect(TurnSignal.isMode("hazard")).toBe(true)
			expect(TurnSignal.isMode("both")).toBe(false)
			expect(TurnSignal.isMode(nil)).toBe(false)
		end)

		t.it("flashes between 60 and 120 times a minute", function()
			expect(60 / TurnSignal.PERIOD).toBeBetween(60, 120)
			expect({ TurnSignal.lit("left", 0) }).toEqual({ true, false })
			expect({ TurnSignal.lit("left", TurnSignal.PERIOD * 0.6) }).toEqual({ false, false })
			expect({ TurnSignal.lit("hazard", TurnSignal.PERIOD * 1.1) }).toEqual({ true, true })
			expect({ TurnSignal.lit("off", 0) }).toEqual({ false, false })
			expect({ TurnSignal.lit(nil, 0) }).toEqual({ false, false })
		end)

		-- `steps`: { steer, seconds } in turn; returns when it cancelled
		local function run(mode, steps)
			local state, clock = TurnSignal.newCancel(), 0
			for _, step in steps do
				for _ = 1, math.floor(step[2] * 60 + 0.5) do
					clock += 1 / 60
					if TurnSignal.cancels(state, mode, step[1], 1 / 60) then
						return clock
					end
				end
			end
			return nil
		end

		t.it("cancels once the wheel is back after the corner, not before it", function()
			-- waiting at the junction, then the corner, then straight on
			local at = run("left", { { 0, 8 }, { -0.8, 2 }, { 0, 3 } })
			expect(at).toBeNear(10 + TurnSignal.HOLD, 0.05)
			-- a lane change: over, back, straight
			expect(run("right", { { 0.6, 0.4 }, { -0.5, 0.4 }, { 0, 3 } })).toBeNear(0.8 + TurnSignal.HOLD, 0.05)
			-- steering the other way or only a little does not count
			expect(run("left", { { 0.9, 2 }, { 0, 5 } })).toBeNil()
			expect(run("left", { { -0.2, 2 }, { 0, 5 } })).toBeNil()
			expect(run("hazard", { { -0.9, 2 }, { 0, 5 } })).toBeNil()
		end)
	end)

	t.describe("controller", function()
		local function driving()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.profile()
			ui.sit()
			ui.env.advance(1 / 60, 3)
			local plays = {}
			ui.controller("AudioController").playOneShot = function(id, _bus, volume)
				table.insert(plays, id .. "@" .. tostring(volume))
			end
			return ui, ui.controller("VehicleController"), plays
		end

		local function asked(ui)
			ui.env.flush()
			local out = {}
			for _, call in ui.env.fired("SetTurnSignal") do
				table.insert(out, call.args[1])
			end
			return out
		end

		t.it("asks the server for the signal of the pressed key", function()
			local ui, Vehicle = driving()
			local model = Vehicle.getModel()
			ui.press("SignalLeft")
			expect(asked(ui)).toEqual({ "left" })
			model:SetAttribute("TurnSignal", "left")
			ui.press("SignalLeft")
			expect(asked(ui)).toEqual({ "left", "off" })
			ui.press("Hazard")
			expect(asked(ui)).toEqual({ "left", "off", "hazard" })
			expect(ui.env.errors()).toEqual({})
		end)

		t.it("the relay ticks and tocks with the flashes, quieter from outside", function()
			local ui, Vehicle, plays = driving()
			local TurnSignal = ui.env.require("ReplicatedStorage/Shared/Vehicle/TurnSignal")
			Vehicle.getModel():SetAttribute("TurnSignal", "right")
			ui.env.advance(1 / 60, math.ceil(TurnSignal.PERIOD * 60 * 2) - 3)
			expect(plays).toEqual({ "signal_tick@0.35", "signal_tock@0.35", "signal_tick@0.35", "signal_tock@0.35" })
			table.clear(plays)
			Vehicle.getModel():SetAttribute("TurnSignal", "off")
			ui.env.advance(1 / 60, 120)
			expect(plays).toEqual({})
		end)

		t.it("switches off by itself after the corner, once", function()
			local ui, Vehicle = driving()
			Vehicle.getModel():SetAttribute("TurnSignal", "left")
			local Controller = ui.controller("TurnSignalController")
			ui.env.clearFired()
			local steer = 0
			local state = Vehicle.getState()
			Vehicle.getState = function()
				state.steer = steer
				return state
			end
			local function hold(value, seconds)
				steer = value
				for _ = 1, seconds * 60 do
					Controller.step(1 / 60)
				end
			end
			hold(0, 2)
			hold(-0.7, 1)
			expect(asked(ui)).toEqual({})
			hold(0, 1.5)
			expect(asked(ui)).toEqual({ "off" })
		end)

		t.it("does nothing on foot", function()
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			ui.env.advance(1 / 60, 3)
			ui.press("SignalLeft")
			expect(asked(ui)).toEqual({})
			expect(ui.env.errors()).toEqual({})
		end)
	end)
end
