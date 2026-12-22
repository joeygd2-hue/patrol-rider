-- EmergencyLightsController: animates light modules and road lamps of every
-- tagged vehicle from attributes and server time.

return function(t)
	local expect = t.expect
	local H = t.load("specs/art/ArtHelpers")
	local roblox = require("@lune/roblox")
	local Vector3, CFrame, Enum = roblox.Vector3, roblox.CFrame, roblox.Enum

	local env, Controller, LightPatterns, VehicleBuilder

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Viewer", 1)
		LightPatterns = env.require("ReplicatedStorage/Shared/Config/LightPatterns")
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/EmergencyLightsController")
		Controller.reducedOverride = false
	end)

	local function car(owner, pattern, stage)
		local def = H.def("lights_car", H.SPECS.sedan)
		local model = VehicleBuilder.build(def, {}, { plate = "MHP " .. owner })
		model:SetAttribute("OwnerUserId", owner)
		model:SetAttribute("LightStage", stage)
		model:SetAttribute("LightPattern", pattern)
		model:AddTag("PlayerVehicle")
		model.Parent = env.workspace
		model.PrimaryPart.AssemblyLinearVelocity = Vector3.new(0, 0, 0)
		return model
	end

	local function modules(model)
		local list = {}
		for _, part in H.parts(model) do
			if part:GetAttribute("Group") then
				table.insert(list, part)
			end
		end
		return list
	end

	local function isOn(part)
		return part.Material == Enum.Material.Neon
	end

	local function spillLights(model)
		local n = 0
		for _, d in model:GetDescendants() do
			if d:IsA("PointLight") then
				n += 1
			end
		end
		return n
	end

	t.describe("light modules", function()
		t.it("stay dark at stage 0", function()
			local model = car(1001, "wigwag", 0)
			Controller.Start(Controller)
			Controller.update(100.0, 1 / 60)
			for _, m in modules(model) do
				expect(isOn(m)).toBe(false)
				expect(m.Color).toEqual(m:GetAttribute("OffColor"))
			end
			expect(spillLights(model)).toBe(0)
		end)

		t.it("follow the pattern frame at code 3, with at most two spill lights", function()
			local model = car(1002, "wigwag", 3)
			Controller.Start(Controller)
			local phase = Controller.get(model).phase
			local p = LightPatterns.get("wigwag", 3, false)
			for _, now in { 50.0, 50.07, 50.2, 50.31, 51.13 } do
				Controller.update(now, 1 / 60)
				local frame = LightPatterns.frameAt(p, now, phase)
				for _, m in modules(model) do
					local channel = LightPatterns.channelOf(
						m:GetAttribute("Group"),
						m:GetAttribute("Side"),
						m:GetAttribute("Pos"),
						m:GetAttribute("Index")
					)
					local lit = LightPatterns.isLit(frame, channel)
					expect(m.Name .. "=" .. tostring(isOn(m))).toBe(m.Name .. "=" .. tostring(lit))
					if lit then
						expect(m.Color).toEqual(m:GetAttribute("OnColor"))
					end
				end
				expect(spillLights(model)).toBeBetween(1, 2)
			end
		end)

		t.it("adds a glow sprite per spill light at night only", function()
			local model = car(1007, "wigwag", 3)
			local lighting = env.game:GetService("Lighting")
			lighting.ClockTime = 22
			Controller.Start(Controller)
			local anyEnabled = false
			for i = 0, 10 do
				Controller.update(60 + i * 0.09, 0.09)
				local sprites = 0
				for _, d in model:GetDescendants() do
					if d:IsA("BillboardGui") then
						sprites += 1
						anyEnabled = anyEnabled or d.Enabled
					end
				end
				expect(sprites).toBeBetween(1, 2)
			end
			expect(anyEnabled).toBe(true)
			lighting.ClockTime = 12
			Controller.update(61.5, 0.09)
			for _, d in model:GetDescendants() do
				if d:IsA("BillboardGui") then
					expect(d.Enabled).toBe(false)
				end
			end
		end)

		t.it("shows the same flash on two clients at the same server time", function()
			local states = {}
			for run = 1, 2 do
				if run == 2 then
					env = t.newEnv({ side = "client" })
					env.addPlayer("Other", 2)
					VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
					Controller =
						env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/EmergencyLightsController")
					Controller.reducedOverride = false
				end
				local model = car(4242, "quad", 3)
				Controller.Start(Controller)
				Controller.update(777.123, 1 / 60)
				local s = {}
				for _, m in modules(model) do
					s[m.Name] = isOn(m)
				end
				states[run] = s
			end
			expect(states[2]).toEqual(states[1])
		end)

		t.it("reduced flashing uses the slow variant and no spill lights", function()
			local model = car(1003, "strobe", 3)
			Controller.reducedOverride = true
			Controller.Start(Controller)
			local phase = Controller.get(model).phase
			Controller.update(20.0, 1 / 60)
			local frame = LightPatterns.frameAt(LightPatterns.reduced[3], 20.0, phase)
			expect(isOn(model.Lightbar.L1)).toBe(frame.L1 == true)
			expect(spillLights(model)).toBe(0)
		end)

		t.it("recollects modules after a loadout change and survives streaming out", function()
			local model = car(1004, "standard", 3)
			Controller.Start(Controller)
			Controller.update(10, 1 / 60)
			local def = H.def("lights_car", H.SPECS.sedan)
			VehicleBuilder.applyLoadout(model, def, {})
			env.signal(model, "DescendantAdded"):Fire(model.Lightbar:GetChildren()[1])
			Controller.update(10.5, 1 / 60)
			expect(#Controller.get(model).modules).toBe(#modules(model))
			model.Parent = nil
			Controller.update(11, 1 / 60) -- no error while streamed out
			expect(Controller.get(model)).never.toBeNil()
		end)

		t.it("animates AI police units tagged EmergencyLights at code 3 by default", function()
			local Civ = env.require("ReplicatedStorage/Shared/Vehicle/CivilianBuilder")
			local unit = Civ.buildPolice()
			unit.Parent = env.workspace
			Controller.Start(Controller)
			local seen = { L = false, R = false }
			for i = 0, 40 do
				Controller.update(30 + i * 0.05, 0.05)
				seen.L = seen.L or isOn(unit.L1)
				seen.R = seen.R or isOn(unit.R1)
			end
			expect(seen.L).toBe(true)
			expect(seen.R).toBe(true)
		end)

		t.it("leaves far vehicles alone", function()
			local model = car(1005, "wigwag", 3)
			env.workspace.CurrentCamera.CFrame = CFrame.new(5000, 0, 0)
			Controller.Start(Controller)
			for i = 0, 10 do
				Controller.update(40 + i * 0.1, 0.1)
			end
			for _, m in modules(model) do
				expect(isOn(m)).toBe(false)
			end
		end)
	end)

	t.describe("road lamps", function()
		t.it("lamp logic is a pure function of motion, night and the pattern", function()
			local s = Controller.lampStates({ speed = 0, accel = 0, night = false, frame = {}, stage = 0 })
			expect(s.headL or s.brake or s.reverse).toBe(false)
			s = Controller.lampStates({ speed = 60, accel = -40, night = false, frame = {}, stage = 0 })
			expect(s.headL).toBe(true)
			expect(s.brake).toBe(true)
			s = Controller.lampStates({ speed = 60, accel = 5, night = false, frame = {}, stage = 0, brakeInput = 0.5 })
			expect(s.brake).toBe(true)
			s = Controller.lampStates({ speed = -4, accel = 0, night = true, frame = {}, stage = 0 })
			expect(s.reverse).toBe(true)
			expect(s.tail).toBe(true)
			s = Controller.lampStates({ speed = 30, accel = 0, night = true, frame = { HL = true }, stage = 3 })
			expect(s.headL).toBe(true)
			expect(s.headR).toBe(false)
			s = Controller.lampStates({
				speed = 0,
				accel = 0,
				night = false,
				frame = { IL = true, IR = true },
				stage = 1,
			})
			expect(s.indicatorL and s.indicatorR).toBe(true)
			-- the driver's signal wins over the hazards of a light pattern
			s = Controller.lampStates({
				speed = 0,
				accel = 0,
				night = false,
				frame = { IL = true, IR = true },
				stage = 1,
				signalL = true,
				signalR = false,
			})
			expect(s.indicatorL).toBe(true)
			expect(s.indicatorR).toBe(false)
		end)

		t.it("turn signals flash one side, hazard lights both, starting at once", function()
			local model = car(1008, "standard", 0)
			Controller.Start(Controller)
			local lamps = model.Lamps
			local function lit()
				local out = {}
				for _, name in { "IndicatorFL", "IndicatorFR", "IndicatorRL", "IndicatorRR" } do
					table.insert(out, if isOn(lamps[name]) then "x" else ".")
				end
				return table.concat(out)
			end
			Controller.update(10, 0.1)
			expect(lit()).toBe("....")
			model:SetAttribute("TurnSignal", "right")
			Controller.update(10.2, 0.1)
			expect(lit()).toBe(".x.x")
			Controller.update(10.6, 0.1) -- 0.4 s later: dark half
			expect(lit()).toBe("....")
			Controller.update(11.0, 0.1)
			expect(lit()).toBe(".x.x")
			model:SetAttribute("TurnSignal", "hazard")
			Controller.update(11.1, 0.1)
			expect(lit()).toBe("xxxx")
			model:SetAttribute("TurnSignal", "off")
			Controller.update(11.2, 0.1)
			expect(lit()).toBe("....")
		end)

		t.it("brake and reverse lamps follow the car's velocity", function()
			local model = car(1006, "standard", 0)
			Controller.Start(Controller)
			local root = model.PrimaryPart
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 60
			Controller.update(1, 0.1)
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 50
			Controller.update(1.1, 0.1)
			expect(isOn(model.Lamps.BrakeL)).toBe(true)
			expect(isOn(model.Lamps.HeadR)).toBe(true)
			root.AssemblyLinearVelocity = root.CFrame.LookVector * -3
			Controller.update(1.2, 0.1)
			Controller.update(1.3, 0.1)
			expect(isOn(model.Lamps.ReverseL)).toBe(true)
			expect(model.Lamps.ReverseL.Color).toEqual(model.Lamps.ReverseL:GetAttribute("OnColor"))
		end)
	end)
end
