-- Config/VehicleStyle and Vehicle/StyleApply: validation, every option shows
-- on the car, dressing twice equals dressing once, instance cost.

return function(t)
	local expect = t.expect
	local env, Style, StyleApply, VehicleBuilder, Catalog, Customization

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Style = env.require("ReplicatedStorage/Shared/Config/VehicleStyle")
		StyleApply = env.require("ReplicatedStorage/Shared/Vehicle/StyleApply")
		VehicleBuilder = env.require("ReplicatedStorage/Shared/Vehicle/VehicleBuilder")
		Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Customization = env.require("ReplicatedStorage/Shared/Config/Customization")
	end)

	local function fingerprint(model)
		local lines = {}
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				local on = d:GetAttribute("OnColor")
				table.insert(
					lines,
					table.concat({ d.Name, tostring(d.Color), d.Material.Name, tostring(d.Size), tostring(on) }, "|")
				)
			elseif d:IsA("TextLabel") then
				table.insert(lines, d.Text)
			end
		end
		table.sort(lines)
		return table.concat(lines, "\n")
	end

	local function another(option)
		if option.kind == "color" then
			return "FF8800"
		elseif option.kind == "digits" then
			return "417"
		elseif option.kind == "level" then
			return "-3"
		end
		for _, choice in option.choices do
			if choice.id ~= option.default then
				return choice.id
			end
		end
		return ""
	end

	t.it("every option names a real kit and a valid default", function()
		for _, option in Style.options do
			expect(Style.isValid(option.id, option.default)).toBe(true)
			if option.kit then
				expect(Style.getKit(option.kit)).toBeTruthy()
			end
			expect(Style.isValid(option.id, 5)).toBe(false)
		end
		for _, kit in Style.kits do
			expect(kit.price).toBeGreaterThan(0)
			expect(Customization.getItem(kit.id)).toBeNil() -- ids never clash with items
		end
		for _, hex in Style.SWATCHES do
			expect(Style.isValid("paint", hex)).toBe(true)
		end
		expect(Style.isValid("unit", "12345")).toBe(false)
		expect(Style.isValid("unit", "1a")).toBe(false)
	end)

	t.it("sound levels are whole steps inside the range and survive the model attribute", function()
		for value, good in { ["6"] = true, ["-6"] = true, ["0"] = true, ["7"] = false, ["+2"] = false, ["1.5"] = false } do
			expect(Style.isValid("exhaustPop", value)).toBe(good)
		end
		local style = { exhaustPop = "-4", sirenLow = "5", muffler = "delete" }
		expect(Style.decode(Style.encode(style))).toEqual(style)
		expect(Style.level(style, "exhaustPop")).toBe(-4)
		expect(Style.level(nil, "exhaustBass")).toBe(0)
	end)

	t.it("sanitize drops unknown, malformed, default and unowned values", function()
		local clean = Style.sanitize({
			paint = "ff8800",
			rimColor = "red",
			hood = "body",
			roof = "black",
			caliper = "gold",
			unit = "7",
			nope = "x",
		}, function(kit)
			return kit ~= "kit_calipers"
		end)
		expect(clean).toEqual({ paint = "FF8800", roof = "black", unit = "7" })
		expect(Style.sanitize("x")).toEqual({})
	end)

	t.it("every option changes the car and dressing is repeatable", function()
		local def = Catalog.get("sentinel")
		local loadout = Customization.defaultLoadout(def)
		local model = VehicleBuilder.build(def, loadout, { plate = "P", display = true })
		StyleApply.dress(model, def, loadout, {}, {})
		local base, count = fingerprint(model), #model:GetDescendants()
		local all = {}
		for _, option in Style.options do
			local style = { [option.id] = another(option) }
			all[option.id] = another(option)
			StyleApply.dress(model, def, loadout, style, { engine = 2 })
			local changed = fingerprint(model)
			-- underglow is off on duty; the sound options are only heard
			local silent = option.id == "underglow"
				or option.kind == "level"
				or option.id == "muffler"
				or option.id == "bannerColor" -- letters of a banner this car does not have
			if not silent and changed == base then
				error(option.id .. " does not change the car")
			end
			StyleApply.dress(model, def, loadout, style, { engine = 2 })
			expect(fingerprint(model)).toBe(changed)
			expect(#model:GetDescendants() - count).toBeLessOrEqual(StyleApply.MAX_INSTANCES)
		end
		StyleApply.dress(model, def, loadout, {}, {})
		expect(fingerprint(model)).toBe(base)
		expect(model:GetAttribute("Tune_engine")).toBe(0)
	end)

	t.it("a drivable car in full dress costs at most MAX_INSTANCES more, all welded and massless", function()
		local def = Catalog.get("sentinel")
		local loadout = Customization.defaultLoadout(def)
		local model = VehicleBuilder.build(def, loadout, { plate = "P" })
		local before = #model:GetDescendants()
		local style = {}
		for _, option in Style.options do
			style[option.id] = another(option)
		end
		style.spotlight, style.radar, style.computer = "both", "dual", "laptop"
		StyleApply.apply(model, def, loadout, style)
		local added = #model:GetDescendants() - before
		print(string.format("[measure] full style: %d extra instances", added))
		expect(added).toBeLessOrEqual(StyleApply.MAX_INSTANCES)
		-- the whole car stays inside the per-car budget (ARCHITECTURE §9), for every car
		for _, each in Catalog.all() do
			local worn = Customization.defaultLoadout(each)
			local car = VehicleBuilder.build(each, worn, { plate = "P" })
			StyleApply.apply(car, each, worn, style)
			expect(VehicleBuilder.countInstances(car)).toBeLessOrEqual(VehicleBuilder.INSTANCE_BUDGET)
		end
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") and part:GetAttribute("Optional") == "accessory" then
				expect(part.Massless).toBe(true)
				expect(part.CanCollide).toBe(false)
			end
		end
	end)

	t.it("puts the banner on the windscreen of every car, clear of the glass and facing out", function()
		local Banner = env.require("ReplicatedStorage/Shared/Vehicle/Parts/Banner")
		local measured = 0
		for _, def in Catalog.all() do
			local loadout = Customization.defaultLoadout(def)
			local model = VehicleBuilder.build(def, loadout, { plate = "P", display = true })
			StyleApply.dress(model, def, loadout, { banner = "highway", bannerColor = "lime" }, {})
			local strip = model:FindFirstChild(Banner.NAME, true)
			local label = strip.Gui.Text
			expect(label.Text).toBe("HIGHWAY PATROL")
			expect(label.TextColor3).toEqual(Style.color("bannerColor", "lime"))
			expect(#label.Text * label.TextSize * 0.68).toBeLessOrEqual(strip.Size.X * 80)
			local look = strip.CFrame.LookVector
			expect(look.Z).toBeLessThan(-0.1) -- to the front
			expect(look.Y).toBeGreaterThan(0.1) -- and up, like the glass
			expect(strip.CFrame.RightVector.X).toBeNear(1, 1e-4) -- reads the right way round from the front
			expect(strip.CFrame.UpVector.Y).toBeGreaterThan(0)
			local at, size = Banner.measured(def.id)
			if at then
				measured += 1
				expect(at.LookVector.Z).toBeLessThan(-0.1)
				expect(at.Position.Y).toBeBetween(3, def.body.height + 1)
				expect(size.X).toBeBetween(2.4, 3.6)
			end
			StyleApply.dress(model, def, loadout, {}, {})
			expect(model:FindFirstChild(Banner.NAME, true)).toBeNil()
		end
		expect(measured).toBe(20)
	end)

	t.it("carries the style on the model so a mesh rig can wear the same colors", function()
		local def = Catalog.get("sentinel")
		local loadout = Customization.defaultLoadout(def)
		local model = VehicleBuilder.build(def, loadout, { plate = "P", display = true })
		local style = { paint = "FF8800", caliper = another(Style.get("caliper")) }
		StyleApply.dress(model, def, loadout, style, {})
		expect(Style.decode(model:GetAttribute(StyleApply.ATTRIBUTE))).toEqual(style)
		local revision = model:GetAttribute(StyleApply.REVISION)
		StyleApply.dress(model, def, loadout, style, {})
		expect(model:GetAttribute(StyleApply.REVISION)).toBe(revision + 1)
		expect(Style.decode("paint=zz;what=1;;=")).toEqual({})
		expect(Style.decode(nil)).toEqual({})
		-- parts swapped in later: same Skin attribute, same color
		local rig = env.roblox.Instance.new("Model")
		local shell = env.roblox.Instance.new("MeshPart")
		shell:SetAttribute("Skin", "paint")
		shell.Parent = rig
		StyleApply.recolor(rig, loadout, Style.decode(model:GetAttribute(StyleApply.ATTRIBUTE)))
		expect(shell.Color).toBe(env.roblox.Color3.fromHex("FF8800"))
	end)
end
