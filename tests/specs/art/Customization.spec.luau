-- Customization: catalogue rules, every visual item changes the built car,
-- the fullest loadout fits the instance budget, sanitize survives any input.

return function(t)
	local expect = t.expect
	local H = t.load("specs/art/ArtHelpers")

	local env, Customization, VehicleBuilder, VehicleCatalog

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	end)

	local function fingerprint(model)
		local lines = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				table.insert(
					lines,
					string.format(
						"%s|%s|%s|%.3f|%.3f|%s",
						d:GetFullName(),
						tostring(d.Color),
						d.Material.Name,
						d.Transparency,
						d.Reflectance,
						tostring(d.Size)
					)
				)
			elseif d:IsA("TextLabel") then
				table.insert(
					lines,
					string.format(
						"%s|%s|%s|%s",
						d:GetFullName(),
						d.Text,
						tostring(d.TextColor3),
						tostring(d.BackgroundColor3)
					)
				)
			end
		end
		for name, value in model:GetAttributes() do
			table.insert(lines, name .. "=" .. tostring(value))
		end
		table.sort(lines)
		return table.concat(lines, "\n")
	end

	t.describe("catalogue", function()
		t.it("has 120+ items over all twenty slots with sane fields", function()
			local all = Customization.allItems()
			print(string.format("[measure] customization items: %d", #all))
			expect(#all).toBeGreaterOrEqual(120)
			local rarities = { common = true, uncommon = true, rare = true, epic = true, legendary = true }
			local perSlot = {}
			for _, item in all do
				perSlot[item.slot] = (perSlot[item.slot] or 0) + 1
				expect(item.price).toBeGreaterOrEqual(0)
				expect(item.unlockRank).toBeBetween(1, 12)
				expect(rarities[item.rarity]).toBe(true)
				if item.passKey then
					expect(table.find(Customization.PASS_KEYS, item.passKey) ~= nil).toBe(true)
				end
				expect(Customization.getItem(item.id)).toBe(item)
			end
			for _, slotId in H.ALL_SLOTS do
				expect(perSlot[slotId] or 0).toBeGreaterOrEqual(4)
				local default = Customization.getItem(Customization.defaultItem(slotId))
				expect(default.price).toBe(0)
				expect(default.unlockRank).toBe(1)
				expect(default.passKey).toBeNil()
			end
			expect(#Customization.slots).toBe(20)
			for _, slot in Customization.slots do
				expect(table.find(H.ALL_SLOTS, slot.id) ~= nil).toBe(true)
			end
		end)

		t.it("every pass sells something and setups are never pass-gated", function()
			local passes = {}
			for _, item in Customization.allItems() do
				if item.passKey then
					passes[item.passKey] = true
				end
				if item.slot == "setup" then
					expect(item.passKey).toBeNil()
				end
			end
			for _, key in Customization.PASS_KEYS do
				expect(passes[key]).toBe(true)
			end
		end)

		t.it("setups trade one attribute for another within small bounds", function()
			local n = 0
			for _, item in Customization.itemsForSlot("setup", H.def("x", H.SPECS.sedan)) do
				local s = Customization.getSetup(item.id)
				expect(s).never.toBeNil()
				n += 1
				expect(s.finalDrive).toBeBetween(0.9, 1.1)
				expect(s.steeringRatio).toBeBetween(0.88, 1.12)
				expect(s.grip).toBeBetween(0.94, 1.06)
				expect(s.brakeBias).toBeBetween(-0.08, 0.08)
				if item.id ~= "setup_balanced" then
					-- agility gains are paid for in stability and the other way round
					local agility = (s.steeringRatio - 1) + (1 - s.grip) - s.brakeBias
					local changed = s.finalDrive ~= 1 or math.abs(agility) > 1e-9
					expect(changed).toBe(true)
					local handling = math.abs(s.steeringRatio - 1) + math.abs(s.grip - 1) + math.abs(s.brakeBias)
					if handling > 0 then
						-- a quicker car is less planted: steering and grip never both improve
						expect((s.steeringRatio > 1 and s.grip > 1) or (s.steeringRatio < 1 and s.grip < 1)).toBe(false)
					end
				end
			end
			expect(n).toBeGreaterOrEqual(6)
			expect(Customization.getSetup("paint_black")).toBeNil()
		end)

		t.it("itemsForSlot respects the vehicle's slots and sorts by price", function()
			local dart = VehicleCatalog.get("dart")
			expect(#Customization.itemsForSlot("pushbar", dart)).toBe(0)
			local paints = Customization.itemsForSlot("paint", dart)
			for i = 2, #paints do
				expect(paints[i].price).toBeGreaterOrEqual(paints[i - 1].price)
			end
			local loadout = Customization.defaultLoadout(dart)
			expect(loadout.pushbar).toBeNil()
			expect(loadout.paint).toBe("paint_black")
			-- implicit "nothing fitted" slots stay out of the loadout
			local sentinel = Customization.defaultLoadout(VehicleCatalog.get("sentinel"))
			expect(sentinel.spoiler).toBeNil()
			expect(sentinel.lightbar).toBe("lightbar_led")
		end)
	end)

	t.describe("applying items", function()
		t.it("every item changes the built car", function()
			local def = H.def("apply_car", H.SPECS.sedan)
			local base = Customization.defaultLoadout(def)
			local baseline = fingerprint(VehicleBuilder.build(def, base, { plate = "P" }))
			local checked, unchanged = 0, {}
			for _, item in Customization.allItems() do
				if item.id ~= Customization.defaultItem(item.slot) then
					local loadout = table.clone(base)
					loadout[item.slot] = item.id
					local model = VehicleBuilder.build(def, loadout, { plate = "P" })
					checked += 1
					if fingerprint(model) == baseline then
						table.insert(unchanged, item.id)
					end
				end
			end
			print(string.format("[measure] items applied and verified: %d", checked))
			expect(table.concat(unchanged, ", ")).toBe("")
		end)

		t.it("applyLoadout on a built car matches building with that loadout", function()
			local def = H.def("apply_car", H.SPECS.muscle)
			local loadout = Customization.defaultLoadout(def)
			loadout.paint, loadout.livery, loadout.lightbar, loadout.rims =
				"paint_navy", "livery_blackwhite", "lightbar_classic", "rims_chrome"
			local fresh = VehicleBuilder.build(def, loadout, { plate = "P" })
			local changed = VehicleBuilder.build(def, Customization.defaultLoadout(def), { plate = "P" })
			VehicleBuilder.applyLoadout(changed, def, loadout)
			expect(fingerprint(changed)).toBe(fingerprint(fresh))
		end)

		t.it("the fullest loadout fits the instance budget on every style", function()
			for _, style in H.STYLES do
				local def = H.def("max_" .. style, H.SPECS[style])
				local loadout = Customization.defaultLoadout(def)
				loadout.lightbar = "lightbar_pro"
				loadout.pushbar = "pushbar_guard"
				loadout.spoiler = "spoiler_wing"
				loadout.aux = "aux_advisor"
				loadout.livery = "livery_interceptor"
				local model = VehicleBuilder.build(def, loadout, { plate = "P" })
				local problems =
					H.contractProblems(model, VehicleBuilder.wheelAnchors(def), VehicleBuilder.INSTANCE_BUDGET)
				expect(style .. ": " .. table.concat(problems, "; ")).toBe(style .. ": ")
				expect(#model.Lightbar:GetChildren()).toBe(7)
				expect(model.Body:FindFirstChild("PushBar")).never.toBeNil()
				expect(model.Body:FindFirstChild("Spoiler")).never.toBeNil()
				expect(model.Body.DoorL:FindFirstChild("Markings")).never.toBeNil()
				expect(model.Body.DoorR:FindFirstChild("Markings")).never.toBeNil()
			end
		end)

		t.it("colours, materials and attributes land where they should", function()
			local def = H.def("look_car", H.SPECS.sedan)
			local loadout = Customization.defaultLoadout(def)
			loadout.paint, loadout.finish, loadout.livery = "paint_red", "finish_metallic", "livery_blackwhite"
			loadout.tint, loadout.rims, loadout.lightcolor, loadout.pattern =
				"tint_dark", "rims_gold", "lightcolor_bluewhite", "pattern_sweep"
			loadout.siren, loadout.setup, loadout.plate = "siren_highway", "setup_sprint", "plate_black"
			local model = VehicleBuilder.build(def, loadout, { plate = "P" })
			local red = Customization.getItem("paint_red").visual.paint
			expect(model.Body.Front.Color).toEqual(red)
			expect(model.Body.Front.Material.Name).toBe("Metal")
			expect(model.Body.DoorL.Color).never.toEqual(red) -- white door of the livery
			expect(model.Body.Windscreen.Transparency).toBeNear(0.12, 1e-3)
			expect(model.Wheels.FL.Rim.Color).toEqual(Customization.getItem("rims_gold").visual.rim)
			expect(model:GetAttribute("LightScheme")).toBe("bluewhite")
			expect(model:GetAttribute("LightPattern")).toBe("sweep")
			expect(model:GetAttribute("SirenSet")).toBe("highway")
			expect(model:GetAttribute("Setup")).toBe("sprint")
			expect(model.Lightbar.R1:GetAttribute("Color")).toBe("white")
			local plate = model.Body.FrontFascia.PlateFront.Text
			expect(plate.BackgroundColor3).toEqual(Customization.getItem("plate_black").visual.plate)
			expect(plate:FindFirstChild("Head")).toBeNil()
		end)

		t.it("state plates carry the state's name above the number, and lose it with another plate", function()
			local def = H.def("look_car", H.SPECS.sedan)
			local loadout = Customization.defaultLoadout(def)
			local model = VehicleBuilder.build(def, loadout, { plate = "MHP 204" })
			local count, names = 0, {}
			for _, item in Customization.itemsForSlot("plate", def) do
				if string.sub(item.id, 1, 12) ~= "plate_state_" then
					continue
				end
				count += 1
				loadout.plate = item.id
				VehicleBuilder.applyLoadout(model, def, loadout)
				for _, fascia in { model.Body.FrontFascia.PlateFront, model.Body.RearFascia.PlateRear } do
					local text = fascia.Text
					local head = text.Head
					expect(head.Text).toBe(string.upper(item.name))
					expect(text.Text).toBe("MHP 204")
					-- the name stays above the number and inside the plate
					local plateHeight = text.Size.Y.Offset
					expect(head.Size.Y.Offset).toBeLessOrEqual((plateHeight - text.TextSize) / 2 + 1)
					expect(#head.Text * head.TextSize * 0.68).toBeLessOrEqual(text.Size.X.Offset)
				end
				names[model.Body.FrontFascia.PlateFront.Text.Head.Text] = true
			end
			expect(count).toBe(14)
			expect(names.TEXAS).toBe(true)
			loadout.plate = "plate_standard"
			VehicleBuilder.applyLoadout(model, def, loadout)
			expect(model.Body.FrontFascia.PlateFront.Text:FindFirstChild("Head")).toBeNil()
		end)
	end)

	t.describe("sanitize", function()
		local function ownsNothing()
			return false
		end

		t.it("drops unknown, mismatched and unowned items and fills defaults", function()
			local def = VehicleCatalog.get("sentinel")
			local defaults = Customization.defaultLoadout(def)
			local result = Customization.sanitize(def, {
				paint = "rims_chrome", -- wrong slot
				rims = "rims_chrome", -- not owned
				turbo = "turbo_x", -- unknown slot
				tint = "tint_nonexistent",
				livery = "livery_supervisor", -- pass item, not owned
			}, ownsNothing)
			expect(result).toEqual(defaults)
			local owned = Customization.sanitize(
				def,
				{ rims = "rims_chrome", livery = "livery_supervisor" },
				function(id)
					return id == "rims_chrome" or id == "livery_supervisor"
				end
			)
			expect(owned.rims).toBe("rims_chrome")
			expect(owned.livery).toBe("livery_supervisor")
			expect(owned.paint).toBe("paint_black")
			-- picking a slot's free default is always allowed (and implicit "none" is stored as absent)
			local none =
				Customization.sanitize(def, { spoiler = "spoiler_none", lightbar = "lightbar_led" }, ownsNothing)
			expect(none.spoiler).toBeNil()
			expect(none.lightbar).toBe("lightbar_led")
		end)

		t.it("refuses slots the vehicle does not have, even when owned", function()
			local dart = VehicleCatalog.get("dart")
			local result = Customization.sanitize(dart, { pushbar = "pushbar_ram" }, function()
				return true
			end)
			expect(result.pushbar).toBeNil()
		end)

		t.it("never errors on hostile input", function()
			local def = VehicleCatalog.get("sentinel")
			local defaults = Customization.defaultLoadout(def)
			local hostile = {
				false,
				42,
				"paint_white",
				{ [1] = "paint_white", [true] = "x" },
				{ paint = 7, rims = { "rims_chrome" }, tint = false },
				{ paint = string.rep("x", 10000) },
				setmetatable({}, {
					__index = function()
						error("boom")
					end,
				}),
			}
			expect(#hostile).toBe(7)
			for i = 1, #hostile + 1 do -- the extra index passes nil
				local ok, result = pcall(Customization.sanitize, def, hostile[i], ownsNothing)
				expect(ok).toBe(true)
				expect(result).toEqual(defaults)
			end
			local ok, result = pcall(Customization.sanitize, def, { rims = "rims_chrome" }, function()
				error("owns failed")
			end)
			expect(ok).toBe(true)
			expect(result.rims).toBe("rims_steel")
		end)
	end)
end
