-- VehicleBuilder: the part-built car honours the model contract for every
-- body style, stays inside the instance budget, seats a default character
-- and gives each style its own silhouette.

return function(t)
	local expect = t.expect
	local H = t.load("specs/art/ArtHelpers")
	local roblox = require("@lune/roblox")
	local CFrame = roblox.CFrame
	local Vector3 = roblox.Vector3

	local env
	local VehicleBuilder, Geometry, Customization, VehicleCatalog

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Geometry = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Geometry")
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	end)

	local function build(style, options)
		local def = H.def("test_" .. style, H.SPECS[style])
		return VehicleBuilder.build(def, Customization.defaultLoadout(def), options), def
	end

	t.describe("model contract per body style", function()
		for _, style in H.STYLES do
			t.it(style .. ": contract, budget and symmetry", function()
				local model, def = build(style, { plate = "MHP 123", unit = "4-12" })
				local problems =
					H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
				expect(table.concat(problems, "; ")).toBe("")
				expect(table.concat(H.symmetryProblems(model), "; ")).toBe("")
				expect(VehicleBuilder.countInstances(model)).toBe(H.count(model))
				print(string.format("[measure] %s: %d instances, %d parts", style, H.count(model), #H.parts(model)))
			end)
		end

		t.it("the chassis is the only mass and sits at the pivot", function()
			local model, def = build("sedan")
			local chassis = model.PrimaryPart
			expect((model:GetPivot().Position - chassis.CFrame.Position).Magnitude).toBeLessThan(1e-6)
			expect(chassis.Size.X).toBeNear(def.body.width, 1e-4)
			expect(chassis.Size.Z).toBeNear(def.body.length, 1e-4)
			expect(chassis.CFrame.Position.Y).toBeNear(Geometry.chassisCentreHeight(def.body), 1e-4)
			expect(chassis.CollisionGroup).toBe("Vehicle")
			local massive = 0
			for _, part in H.parts(model) do
				if not part.Massless then
					massive += 1
				end
			end
			expect(massive).toBe(1)
		end)

		t.it("plates and the unit number carry the requested text", function()
			local model = build("sedan", { plate = "MHP 123", unit = "4-12" })
			local Labels = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Labels")
			expect(Labels.getText(model, "PlateFront")).toBe("MHP 123")
			expect(Labels.getText(model, "PlateRear")).toBe("MHP 123")
			expect(Labels.getText(model, "UnitNumber")).toBe("4-12")
			expect(VehicleBuilder.setText(model, "PlateRear", "XYZ 9")).toBe(true)
			expect(Labels.getText(model, "PlateRear")).toBe("XYZ 9")
			expect(VehicleBuilder.setText(model, "Nope", "x")).toBe(false)
		end)

		t.it("lamps are built dark with their on/off colours recorded", function()
			local model = build("sport")
			local lamps = model:FindFirstChild("Lamps")
			for _, lamp in lamps:GetChildren() do
				expect(lamp.Color).toEqual(lamp:GetAttribute("OffColor"))
				expect(lamp:GetAttribute("OnColor")).never.toEqual(lamp:GetAttribute("OffColor"))
			end
			expect(lamps.BrakeL:GetAttribute("LampKind")).toBe("brake")
			expect(lamps.IndicatorRR:GetAttribute("LampKind")).toBe("indicator")
		end)
	end)

	t.describe("driver seat", function()
		-- Assumed seated R15 character (scale 1, default proportions, typical
		-- hair), in the DriveSeat's space, studs above the seat part's top
		-- surface: head box 1.5 wide x 1.6 tall x 1.5 deep (rounded in side
		-- view: an ellipse inscribed in the box), top 4.9 (Roblox's
		-- SeatWeld holds the root ~2 studs above the seat, the head top is
		-- ~2.3-2.6 above the root, plus ~0.3 hair; matches the owner's avatar
		-- measured in docs/studio/2026-12-22-main-first-boot/03). Collidable
		-- LowerTorso underside 1.0, thigh underside 0.5. Values from
		-- Config/VehicleLooks.Occupant; checked against the BUILT parts (Roof,
		-- Windscreen, RearGlass, SideGlass, Chassis), not the layout maths.
		local function headRoom(model, def, VehicleLooks)
			local occ = VehicleLooks.Occupant
			local chassis = model.PrimaryPart
			local chassisY = Geometry.chassisCentreHeight(def.body)
			local function local_(part)
				local p = chassis.CFrame:PointToObjectSpace(part.CFrame.Position)
				return Vector3.new(p.X, p.Y + chassisY, p.Z), part.Size
			end
			local seat = model:FindFirstChild("DriveSeat")
			local seatPos, seatSize = local_(seat)
			local seatTop = seatPos.Y + seatSize.Y / 2
			local body = model:FindFirstChild("Body")
			local roofPos, roofSize = local_(body:FindFirstChild("Roof"))
			local wsPos, wsSize = local_(body:FindFirstChild("Windscreen"))
			local rgPos, rgSize = local_(body:FindFirstChild("RearGlass"))
			local sidePos, sideSize = local_(body:FindFirstChild("SideGlass"))
			local belt = sidePos.Y - sideSize.Y / 2
			local roofUnder = roofPos.Y - roofSize.Y / 2
			local wsBase, wsTop = wsPos.Z - wsSize.Z / 2, wsPos.Z + wsSize.Z / 2
			local rgTop, rgBase = rgPos.Z - rgSize.Z / 2, rgPos.Z + rgSize.Z / 2
			-- inner ceiling at z from the built glass: rising windscreen line,
			-- flat roof, falling rear-glass line
			local function ceiling(z)
				if z < wsTop then
					return belt + (roofUnder - belt) * math.max(z - wsBase, 0) / (wsTop - wsBase)
				elseif z > rgTop then
					return belt + (roofUnder - belt) * math.max(rgBase - z, 0) / (rgBase - rgTop)
				end
				return roofUnder
			end
			-- the head box rounded in side view: an ellipse inscribed in it
			local headZ = seatPos.Z + occ.headForward
			local headTop = seatTop + occ.headTop
			local ry = (occ.headTop - occ.headBottom) / 2
			local room = math.huge
			for i = -20, 20 do
				local u = i / 20
				local top = headTop - ry + ry * math.sqrt(1 - u * u)
				room = math.min(room, ceiling(headZ + u * occ.headHalfDepth) - top)
			end
			return {
				seat = seat,
				seatPos = seatPos,
				seatTop = seatTop,
				headTop = headTop,
				roofUnder = roofUnder,
				room = room,
				sideHalf = sideSize.X / 2,
				hips = seatTop + occ.hips,
				thighs = seatTop + occ.thighs,
			}
		end

		local function checkCar(model, def, VehicleLooks, label)
			local occ = VehicleLooks.Occupant
			local g = Geometry.layout(def.body)
			local r = headRoom(model, def, VehicleLooks)
			expect(r.seat.ClassName).toBe("VehicleSeat")
			print(
				string.format(
					"[measure] %s: seat top %.2f, head top %.2f, roof underside %.2f, head room %.2f, roof lift %.2f",
					label,
					r.seatTop,
					r.headTop,
					r.roofUnder,
					r.room,
					g.roofLift
				)
			)
			-- the head box is under the roof and the glass lines
			expect(r.room).toBeGreaterOrEqual(0)
			-- ...and inside the greenhouse width
			expect(math.abs(r.seatPos.X) + occ.headHalfWidth).toBeLessOrEqual(r.sideHalf)
			-- the collidable torso stays above the chassis floor, the thighs off the road
			expect(r.hips).toBeGreaterOrEqual(def.body.rideHeight + 0.05)
			expect(r.thighs).toBeGreaterOrEqual(0.05)
			-- seat on the driver's (left) side, inside the cabin
			expect(r.seatPos.X).toBeLessThan(0)
			expect(r.seatPos.Z).toBeBetween(g.wsBase, g.rgTop)
			expect(r.seat.CanCollide).toBe(false)
			expect(r.seat.MaxSpeed).toBe(0)
			return r, g
		end

		for _, style in H.STYLES do
			t.it(style .. ": a seated R15 head box fits under the roof", function()
				local model, def = build(style)
				local VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
				checkCar(model, def, VehicleLooks, style)
			end)
		end

		t.it("every catalog car seats an R15 driver under its roof; only low cars raise it", function()
			local VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
			local worst = math.huge
			for _, def in VehicleCatalog.all() do
				local model = VehicleBuilder.build(def, Customization.defaultLoadout(def))
				local r, g = checkCar(model, def, VehicleLooks, def.id)
				worst = math.min(worst, r.room)
				expect(g.roofLift).toBeLessOrEqual(VehicleLooks.Occupant.maxRoofLift)
				if def.body.style == "sedan" or def.body.style == "suv" then
					expect(g.roofLift).toBe(0)
				end
				-- the lightbar sits on the (possibly raised) roof
				local mount = model:GetAttribute("LightbarMount")
				expect(mount.Position.Y + g.chassisY).toBeNear(g.H, 1e-4)
			end
			print(string.format("[measure] smallest head room over the catalog: %.3f studs", worst))
		end)

		t.it("the Sentinel's head clears the roof that it pierced in Studio", function()
			local def = VehicleCatalog.get("sentinel")
			local VehicleLooks = env.require("ReplicatedStorage/Shared/Config/VehicleLooks")
			local model = VehicleBuilder.build(def, Customization.defaultLoadout(def))
			local r = checkCar(model, def, VehicleLooks, "sentinel (Studio 2026-12-22: seat top 1.65, hair top 6.55)")
			-- the seat that put the hair 1.35 above the roof top is gone
			expect(r.seatTop).toBeLessThan(1.65 - 1.3)
			expect(r.headTop).toBeLessOrEqual(def.body.height - 0.2 + 1e-6)
		end)
	end)

	t.describe("silhouettes", function()
		t.it("the seven styles are visibly different shapes", function()
			local sig = {}
			for _, style in H.STYLES do
				local g = Geometry.layout(H.SPECS[style])
				-- side-view signature: cowl, roof start, roof end, deck start (as
				-- fractions of length), beltline and glass height (of height)
				sig[style] = {
					(g.wsBase - g.front) / g.L,
					(g.wsTop - g.front) / g.L,
					(g.rgTop - g.front) / g.L,
					(g.rgBase - g.front) / g.L,
					g.belt / g.H,
					g.gh / g.H,
					g.H / g.L * 4,
				}
			end
			local closest = math.huge
			local pair = ""
			for i, a in H.STYLES do
				for j = i + 1, #H.STYLES do
					local b = H.STYLES[j]
					local d = 0
					for k = 1, #sig[a] do
						d += (sig[a][k] - sig[b][k]) ^ 2
					end
					d = math.sqrt(d)
					if d < closest then
						closest, pair = d, a .. "/" .. b
					end
				end
			end
			print(string.format("[measure] closest silhouettes %s, distance %.3f", pair, closest))
			expect(closest).toBeGreaterThan(0.08)
		end)

		t.it("glass is a dark tinted greenhouse and wheel openings are real gaps", function()
			local model, def = build("sedan")
			local body = model.Body
			local g = Geometry.layout(def.body)
			expect(body.Windscreen.Material).toBe(roblox.Enum.Material.Glass)
			expect(body.Windscreen.Shape).toBe(roblox.Enum.PartType.Wedge)
			expect(body.Windscreen.Transparency).toBeBetween(0.15, 0.4)
			-- nothing painted occupies the space just above the front tyre
			local probe = Vector3.new(g.W / 2 - 0.1, 2 * g.r + 0.05, g.axleF)
			for _, part in H.parts(body) do
				if part:GetAttribute("Skin") == "paint" then
					local p =
						part.CFrame:PointToObjectSpace(model.PrimaryPart.CFrame * CFrame.new(0, -g.chassisY, 0) * probe)
					local inside = math.abs(p.X) < part.Size.X / 2
						and math.abs(p.Y) < part.Size.Y / 2
						and math.abs(p.Z) < part.Size.Z / 2
					expect(inside and part.Name or "").toBe("")
				end
			end
		end)
	end)

	t.describe("display builds and moved cars", function()
		t.it("a display build is anchored, seatless and jointless", function()
			local model = build("gt", { display = true })
			expect(model:FindFirstChild("DriveSeat")).toBeNil()
			for _, part in H.parts(model) do
				expect(part.Anchored).toBe(true)
			end
			for _, d in model:GetDescendants() do
				expect(d:IsA("WeldConstraint") or d:IsA("Weld")).toBe(false)
			end
			expect(VehicleBuilder.countInstances(model)).toBeLessOrEqual(VehicleBuilder.INSTANCE_BUDGET)
		end)

		t.it("applyLoadout on a moved car rebuilds accessories relative to the chassis", function()
			local model, def = build("suv")
			local loadout = Customization.defaultLoadout(def)
			local function relative()
				local out = {}
				for _, part in model.Lightbar:GetChildren() do
					out[part.Name] = model.PrimaryPart.CFrame:ToObjectSpace(part.CFrame)
				end
				return out
			end
			local before = relative()
			local count = H.count(model)
			model:PivotTo(CFrame.new(500, 40, -900) * CFrame.Angles(0, 1.1, 0))
			VehicleBuilder.applyLoadout(model, def, loadout)
			local after = relative()
			local n = 0
			for name, cf in before do
				n += 1
				-- float32 CFrames after a far move and rotation: allow a thousandth of a stud
				expect((after[name].Position - cf.Position).Magnitude).toBeLessThan(1e-3)
			end
			expect(n).toBeGreaterThan(0)
			expect(H.count(model)).toBe(count)
			local problems = H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
			expect(table.concat(problems, "; ")).toBe("")
		end)
	end)

	t.describe("real catalog", function()
		t.it("every catalog vehicle builds within the contract", function()
			local ids = {}
			for _, def in VehicleCatalog.all() do
				local model = VehicleBuilder.build(def, Customization.defaultLoadout(def), { plate = "MHP 1" })
				local problems =
					H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
				expect(def.id .. ": " .. table.concat(problems, "; ")).toBe(def.id .. ": ")
				table.insert(ids, def.id .. "=" .. H.count(model))
			end
			print("[measure] catalog instance counts: " .. table.concat(ids, " "))
			expect(#ids).toBeGreaterOrEqual(14)
		end)
	end)

	t.describe("wet-road hook", function()
		t.it("tags head, tail and brake lamps and the roof bar for wet-road reflections", function()
			local env = t.newEnv({ side = "server" })
			local VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
			local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
			local def = VehicleCatalog.get("sentinel")
			local model = VehicleBuilder.build(def, Customization.defaultLoadout(def), {})
			local lamps = model:FindFirstChild("Lamps")
			for _, name in { "HeadL", "HeadR", "TailL", "TailR", "BrakeL", "BrakeR" } do
				t.expect(lamps:FindFirstChild(name, true):HasTag("WetReflect")).toBe(true)
			end
			t.expect(lamps:FindFirstChild("ReverseL", true):HasTag("WetReflect")).toBe(false)
			local tagged = 0
			for _, descendant in model:FindFirstChild("Lightbar"):GetDescendants() do
				if descendant:IsA("BasePart") and descendant:HasTag("WetReflect") then
					tagged += 1
				end
			end
			t.expect(tagged).toBeGreaterThan(0)
		end)
	end)
end
