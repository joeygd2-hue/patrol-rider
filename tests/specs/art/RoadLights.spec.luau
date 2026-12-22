-- RoadLights / SpillLights: the light cars throw on the road at night.
-- Checks the VehicleLooks values offline: the white pool ahead and the red
-- pool behind (owner recording 2: red ~2 car lengths, brightest under the
-- bumper), the emergency spill staying near the car, the light counts
-- (own car vs other cars) and the per-car instance budget.

return function(t)
	local expect = t.expect
	local ClientScene = t.load("sim/ClientScene")

	local CONTROLLERS = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"

	local function count(model, className, predicate)
		local n = 0
		for _, d in model:GetDescendants() do
			if d:IsA(className) and (predicate == nil or predicate(d)) then
				n += 1
			end
		end
		return n
	end

	t.describe("footprint maths", function()
		local env, RoadLights, VehicleLooks

		t.beforeEach(function()
			env = t.newEnv({ side = "client" })
			RoadLights = env.require("ReplicatedStorage/Shared/Vehicle/RoadLights")
			VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
		end)

		t.it("keeps every Range within the engine cap and every cone within 180 degrees", function()
			local L = VehicleLooks.Lights
			for _, beam in { L.head.low, L.head.high, L.remoteHead } do
				expect(beam.range).toBeLessOrEqual(L.maxRange)
				expect(beam.angle).toBeLessOrEqual(180)
			end
			expect(L.tail.range).toBeLessOrEqual(L.maxRange)
			expect(L.brake.range).toBeLessOrEqual(L.maxRange)
			expect(L.tail.angle).toBeLessOrEqual(180)
			for mph = 0, 200, 10 do
				local beam = RoadLights.headBeam(mph, "local")
				expect(beam.range).toBeLessOrEqual(L.maxRange)
			end
		end)

		t.it("throws a white pool from just ahead of the bumper far down the road", function()
			local height = 2.3 -- Sentinel HeadL centre above the road
			for _, case in { { mph = 0, name = "low" }, { mph = 120, name = "high" } } do
				local beam = RoadLights.headBeam(case.mph, "local")
				local f = RoadLights.footprint(height, beam.pitch, beam.angle, beam.range)
				local w20 = RoadLights.halfWidthAt(height, beam.pitch, beam.angle, beam.range, 20)
				print(
					string.format(
						"[measure] %s beam: pool from %.1f to %.1f studs ahead, axis on the road at %.1f, half width at 20 studs %.1f",
						case.name,
						f.near,
						f.far,
						f.centre,
						w20
					)
				)
				expect(f.near).toBeLessThan(8) -- lights the road right in front of the car
				expect(f.far).toBeGreaterThan(40) -- and well past two car lengths
				expect(w20).toBeGreaterThan(VehicleLooks.Lights.laneHalfWidth * 0.7) -- covers the lane
			end
			local remote = VehicleLooks.Lights.remoteHead
			local f = RoadLights.footprint(height, remote.pitch, remote.angle, remote.range)
			expect(f.far).toBeGreaterThan(25)
		end)

		t.it("throws the red pool about two car lengths behind every catalog car, brightest at the bumper", function()
			local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local Builder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
			local L = VehicleLooks.Lights
			local rows, cases = {}, {}
			for _, def in Catalog.all() do
				local model = Builder.build(def, {}, { plate = "T" })
				local tailL = model:FindFirstChild("Lamps"):FindFirstChild("TailL")
				local height = tailL.CFrame.Position.Y -- built resting on y = 0
				local length = def.body.length
				for _, braking in { false, true } do
					local beam = RoadLights.tailBeam(height, length, braking)
					local f = RoadLights.footprint(height, beam.pitch, beam.angle, beam.range)
					local widest = 0
					for x = 0, math.floor(f.far) do
						widest = math.max(widest, RoadLights.halfWidthAt(height, beam.pitch, beam.angle, beam.range, x))
					end
					table.insert(cases, {
						braking = braking,
						beam = beam,
						f = f,
						widest = widest,
						length = length,
						slant = math.sqrt(f.far * f.far + height * height),
					})
					table.insert(
						rows,
						string.format(
							"%s%s h%.2f pitch %.0f: %.1f-%.1f studs (%.2f lengths), axis %.1f, widest %.1f",
							def.id,
							if braking then " braking" else "",
							height,
							beam.pitch,
							f.near,
							f.far,
							f.far / length,
							f.centre,
							widest
						)
					)
				end
			end
			print("[measure] tail pools: " .. table.concat(rows, "; "))
			for _, c in cases do
				local f, beam, length = c.f, c.beam, c.length
				if not c.braking then
					expect(f.far / length).toBeBetween(L.tailReachRange[1], L.tailReachRange[2])
					expect(beam.brightness).toBeGreaterThan(VehicleLooks.Spill.brightness)
				else
					expect(beam.brightness).toBeGreaterOrEqual(L.tail.brightness * 1.5)
					expect(f.far).toBeGreaterOrEqual(L.tail.reach * length)
				end
				expect(f.near).toBeLessOrEqual(0.5) -- the pool starts under the bumper
				expect(f.centre).toBeLessThan(length / 2) -- brightest within half a car length
				expect(c.widest).toBeLessOrEqual(L.tailHalfWidthMax)
				expect(beam.range).toBeGreaterThan(c.slant) -- Range does not cut the pool short
			end
		end)
	end)

	t.describe("on cars", function()
		local function scene()
			local s = ClientScene.new(t, {
				controllers = { "ProfileController", "InputController", "VehicleController" },
			})
			s.model:SetAttribute("LightStage", 3)
			s.model:SetAttribute("LightPattern", "wigwag")
			s.model:AddTag("PlayerVehicle")
			local lights = s.env.require(CONTROLLERS .. "EmergencyLightsController")
			lights.reducedOverride = false
			s.env.game:GetService("Lighting").ClockTime = 22
			return s, lights
		end

		local function remoteCar(s, owner, z)
			local Catalog = s.env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local Builder = s.env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
			local def = Catalog.get("sentinel")
			local model = Builder.build(def, {}, { plate = "R" .. owner })
			model:SetAttribute("OwnerUserId", owner)
			model:SetAttribute("VehicleId", def.id)
			model:SetAttribute("LightStage", 3)
			model:PivotTo(s.env.roblox.CFrame.new(20, 0, z))
			model:AddTag("PlayerVehicle")
			model.Parent = s.env.workspace
			model.PrimaryPart.AssemblyLinearVelocity = s.env.roblox.Vector3.new(0, 0, 0)
			return model
		end

		t.it("gives the own car two shadowed headlights and a tail light, other cars one of each", function()
			local s, lights = scene()
			local before = #s.model:GetDescendants()
			local other = remoteCar(s, 2001, -40)
			s:sit()
			lights.Start(lights)
			lights.update(10, 1 / 60)
			local spots = count(s.model, "SpotLight")
			local shadowed = count(s.model, "SpotLight", function(d)
				return d.Shadows
			end)
			local spill = count(s.model, "PointLight")
			local otherSpots = count(other, "SpotLight")
			local otherShadowed = count(other, "SpotLight", function(d)
				return d.Shadows
			end)
			local otherSpill = count(other, "PointLight")
			local Builder = s.env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
			local added = #s.model:GetDescendants() - before
			local total = Builder.countInstances(s.model)
			print(
				string.format(
					"[measure] own car: %d SpotLights (%d shadowed), %d spill PointLights, +%d instances, %d total; other car: %d SpotLights (%d shadowed), %d spill",
					spots,
					shadowed,
					spill,
					added,
					total,
					otherSpots,
					otherShadowed,
					otherSpill
				)
			)
			expect(spots).toBe(3)
			expect(shadowed).toBe(2)
			expect(spill).toBe(2)
			expect(otherSpots).toBe(2)
			expect(otherShadowed).toBe(0)
			expect(otherSpill).toBe(1)
			expect(otherSpots + otherSpill).toBeLessThan(spots + spill)
			expect(total).toBeLessOrEqual(220)
		end)

		t.it("aims headlights forward and down, the tail light back and down, all lit at night", function()
			local s, lights = scene()
			s:sit()
			lights.Start(lights)
			lights.update(10, 1 / 60)
			local seen = { head = 0, tail = 0 }
			for _, d in s.model.PrimaryPart:GetChildren() do
				if d:IsA("Attachment") and (d.Name == "HeadBeam" or d.Name == "TailBeam") then
					local light = d:FindFirstChildOfClass("SpotLight")
					expect(light.Enabled).toBe(true)
					expect(light.Face).toBe(s.env.roblox.Enum.NormalId.Front)
					local look = d.CFrame.LookVector
					expect(look.Y).toBeLessThan(0)
					if d.Name == "HeadBeam" then
						seen.head += 1
						expect(look.Z).toBeLessThan(0)
					else
						seen.tail += 1
						expect(look.Z).toBeGreaterThan(0)
					end
				end
			end
			expect(seen.head).toBe(2)
			expect(seen.tail).toBe(1)
		end)

		t.it("brightens and lengthens the tail light while braking", function()
			local s, lights = scene()
			s:sit()
			lights.Start(lights)
			local root = s.model.PrimaryPart
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 60
			lights.update(1, 0.1)
			local tail = root:FindFirstChild("TailBeam"):FindFirstChildOfClass("SpotLight")
			local cruising = tail.Brightness
			root.AssemblyLinearVelocity = root.CFrame.LookVector * 50
			lights.update(1.1, 0.1)
			print(string.format("[measure] tail brightness %.1f, braking %.1f", cruising, tail.Brightness))
			expect(tail.Brightness).toBeGreaterThan(cruising * 1.5)
		end)

		t.it("keeps the spill disc on the road inside the lane lines", function()
			local s, lights = scene()
			local RoadLights = s.env.require("ReplicatedStorage/Shared/Vehicle/RoadLights")
			local SpillLights = s.env.require("ReplicatedStorage/Shared/Vehicle/SpillLights")
			local VehicleLooks = s.env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
			s:sit()
			lights.Start(lights)
			lights.update(10, 1 / 60)
			local n = 0
			for _, d in s.model:GetDescendants() do
				if d:IsA("PointLight") then
					n += 1
					local height = RoadLights.heightAboveRoad(s.model, d.Parent.CFrame.Position)
					local radius = SpillLights.groundRadius(d.Range, height)
					print(
						string.format(
							"[measure] spill light: Range %.1f at %.2f studs up, road disc radius %.1f, brightness %.1f",
							d.Range,
							height,
							radius,
							d.Brightness
						)
					)
					expect(radius).toBeLessOrEqual(VehicleLooks.Spill.maxGroundRadius)
					expect(d.Range).toBeGreaterThan(height) -- still reaches the car body and the road
					expect(d.Range).toBeLessThan(24) -- the value that flooded the road
				end
			end
			expect(n).toBe(2)
		end)

		t.it("puts no road lights up by day, fewer on graphicsLow, and only on the nearest other cars", function()
			local s, lights = scene()
			s:sit()
			local others = {}
			for i = 1, 5 do
				table.insert(others, remoteCar(s, 3000 + i, -30 * i))
			end
			lights.Start(lights)
			s.env.game:GetService("Lighting").ClockTime = 12
			lights.update(5, 1 / 60)
			expect(count(s.model, "SpotLight")).toBe(0)
			for _, other in others do
				expect(count(other, "SpotLight")).toBe(0)
			end

			s.env.game:GetService("Lighting").ClockTime = 23
			lights.update(6, 1 / 60)
			local lit = 0
			for _, other in others do
				if count(other, "SpotLight") > 0 then
					lit += 1
				end
			end
			expect(lit).toBe(3) -- VehicleLooks.Lights.remoteMax

			local Profile = s.env.require(CONTROLLERS .. "ProfileController")
			Profile.getSetting = function(key)
				return key == "graphicsLow"
			end
			lights.update(7, 1 / 60)
			expect(count(s.model, "SpotLight")).toBe(2)
			expect(count(s.model, "SpotLight", function(d)
				return d.Shadows
			end)).toBe(0)
		end)
	end)
end
