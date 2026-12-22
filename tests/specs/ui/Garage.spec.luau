-- Garage layout and helpers: brand split, five stat lines, card thumbnails
-- (built lazily, freed on close), search across tiers, one primary action,
-- touch-sized controls, fits a phone, instance budget. Purchase / customize
-- flows against the remotes are in Menus.spec.luau.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"GarageUiController",
	}

	local function card(ui: any, gui: any, id: string): any
		return ui.find(gui, "Cards"):FindFirstChild(id)
	end

	local function open(edit: ((profile: any) -> ())?)
		local ui = UiEnv.new(t, { controllers = CONTROLLERS, reducedMotion = true })
		ui.profile(edit)
		ui.env.advance(1 / 60, 2)
		local Garage = ui.controller("GarageUiController")
		Garage.open()
		return ui, Garage, ui.gui("Garage")
	end

	t.it("splits every catalog name into a maker and a model", function()
		local ui = UiEnv.new(t, { controllers = { "InputController" } })
		local GarageViews = ui.module("UI/GarageViews")
		local Catalog = ui.module("Config/VehicleCatalog")
		for _, def in Catalog.all() do
			local maker, model = GarageViews.brand(def)
			expect(#maker).toBeGreaterThan(0)
			expect(#model).toBeGreaterThan(0)
			expect(string.upper(def.name)).toBe(maker .. " " .. model)
		end
	end)

	t.it("gives every car five stat lines with bars in 0..1 and real figures", function()
		local ui = UiEnv.new(t, { controllers = { "InputController" } })
		local GarageViews = ui.module("UI/GarageViews")
		local Catalog = ui.module("Config/VehicleCatalog")
		local keys = {}
		for _, stat in GarageViews.STATS do
			table.insert(keys, stat.key)
		end
		expect(keys).toEqual({ "power", "accel", "speed", "weight", "handling" })
		local bestPower = 0
		for _, def in Catalog.all() do
			for _, key in keys do
				local line = GarageViews.statLine(def, key, "mph")
				expect(line.fraction).toBeGreaterThan(0)
				expect(line.fraction).toBeLessOrEqual(1)
				expect(#line.text).toBeGreaterThan(0)
			end
			bestPower = math.max(bestPower, GarageViews.statLine(def, "power", "mph").fraction)
			expect(GarageViews.statLine(def, "power", "mph").text).toBe(def.power .. " HP")
			expect(GarageViews.statLine(def, "speed", "mph").text).toContain("MPH")
			expect(GarageViews.statLine(def, "weight", "mph").text).toContain("KG")
		end
		expect(bestPower).toBe(1)
		expect(GarageViews.deltaText(250)).toBe("+250")
		expect(GarageViews.deltaText(-1500)).toBe("-1,500")
		expect(GarageViews.deltaText(0)).toBe("")
	end)

	t.it("builds a still for each visible card, only once, and frees them on close", function()
		local ui, Garage, gui = open()
		local Preview = ui.module("UI/GaragePreview")
		local Catalog = ui.module("Config/VehicleCatalog")
		local visible = 0
		for _, def in Catalog.all() do
			local item = card(ui, gui, def.id)
			if item.Visible then
				visible += 1
				local thumb = item:FindFirstChild("Thumb")
				expect(thumb.ClassName).toBe("ViewportFrame")
				expect(thumb:FindFirstChildOfClass("Model")).toBeTruthy()
				expect(thumb:FindFirstChildOfClass("Camera")).toBeTruthy()
			end
		end
		expect(visible).toBeGreaterThan(0)
		expect(Preview.thumbCount()).toBe(visible)
		Garage.refresh()
		expect(Preview.thumbCount()).toBe(visible) -- no rebuild
		Garage.setTier(2)
		expect(Preview.thumbCount()).toBeGreaterThan(visible)
		Garage.close()
		expect(Preview.thumbCount()).toBe(0)
		expect(Preview.getShowroom()).toBeNil()
	end)

	t.it("searches name, maker and class across every tier; a tier tab clears the search", function()
		local ui, Garage, gui = open()
		local Catalog = ui.module("Config/VehicleCatalog")
		Garage.search("suv")
		local shown = {}
		for _, def in Catalog.all() do
			if card(ui, gui, def.id).Visible then
				table.insert(shown, def)
				expect(string.lower(def.class)).toContain("suv")
			end
		end
		expect(#shown).toBeGreaterThan(0)
		local tiers = {}
		for _, def in shown do
			tiers[def.tier] = true
		end
		Garage.search("halberd")
		for _, def in Catalog.all() do
			expect(card(ui, gui, def.id).Visible).toBe(string.find(string.lower(def.name), "halberd", 1, true) ~= nil)
		end
		ui.click(ui.find(gui, "Tier1"))
		expect(ui.find(gui, "Search").Text).toBe("")
		for _, def in Catalog.all() do
			expect(card(ui, gui, def.id).Visible).toBe(def.tier == 1)
		end
	end)

	t.it("shows one primary action per car state", function()
		local ui, Garage, gui = open(function(p)
			p.xp = 2000
			p.credits = 100000
		end)
		local Theme = ui.module("UI/Theme")
		-- active car: CUSTOMIZE only
		expect(ui.find(gui, "Buy").Visible).toBe(false)
		expect(ui.find(gui, "Select").Visible).toBe(false)
		expect(ui.find(gui, "Customize").Visible).toBe(true)
		-- owned, not active: SET AS ACTIVE (lime) + CUSTOMIZE
		Garage.selectVehicle("dart")
		expect(ui.find(gui, "Select").Visible).toBe(true)
		expect(ui.find(gui, "Select").BackgroundColor3).toEqual(Theme.Color.Go)
		expect(ui.find(gui, "Buy").Visible).toBe(false)
		-- not owned: BUY (lime) only
		Garage.selectVehicle("outrider")
		expect(ui.find(gui, "Buy").Visible).toBe(true)
		expect(ui.find(gui, "Buy").BackgroundColor3).toEqual(Theme.Color.Go)
		expect(ui.find(gui, "Select").Visible).toBe(false)
		expect(ui.find(gui, "Customize").Visible).toBe(false)
		-- weight: lighter is better (green), heavier is worse
		local Catalog = ui.module("Config/VehicleCatalog")
		local GarageViews = ui.module("UI/GarageViews")
		local delta = GarageViews.statLine(Catalog.get("outrider"), "weight", "mph").raw
			- GarageViews.statLine(Catalog.get("sentinel"), "weight", "mph").raw
		local weight = ui.find(gui, "Stat_weight"):FindFirstChild("Delta")
		expect(weight.Text).toBe(GarageViews.deltaText(delta))
		if delta < 0 then
			expect(weight.TextColor3).toEqual(Theme.Color.Money)
		elseif delta > 0 then
			expect(weight.TextColor3 == Theme.Color.Money).toBe(false)
		end
	end)

	t.it("keeps controls touch-sized, fits a phone and stays within its budget", function()
		local ui, Garage, gui = open()
		for _, item in gui:GetDescendants() do
			local grid = item.Parent and item.Parent:FindFirstChildOfClass("UIGridLayout")
			if grid then
				-- grid cells size their buttons
				expect(grid.CellSize.Y.Offset).toBeGreaterOrEqual(44)
			elseif (item:IsA("TextButton") or item:IsA("TextBox")) and item.Size.Y.Scale == 0 then
				if item.Size.Y.Offset < 44 then
					error(item:GetFullName() .. " is " .. item.Size.Y.Offset .. " tall")
				end
			end
		end
		-- phone root (19.5:9 with the phone boost) is about 1612 x 745 units:
		-- the content area is 745 - 96 (shell margin) - 48 (padding) - 60 (title)
		-- = 541 tall; the showroom keeps at least 120 units of preview
		local preview = ui.find(gui, "Preview")
		local fixed = -preview.Size.Y.Offset + 2 * 16
		expect(541 - fixed).toBeGreaterOrEqual(120)
		-- budget without the car models inside the viewports
		local count = 0
		for _, item in gui:GetDescendants() do
			if not item:FindFirstAncestorOfClass("Model") and not item:IsA("Model") then
				count += 1
			end
		end
		local inModels = 0
		for _, item in gui:GetDescendants() do
			if item:FindFirstAncestorOfClass("Model") then
				inModels += 1
			end
		end
		print(string.format("[measure] garage UI: %d instances (models excluded), %d in car models", count, inModels))
		-- 700 with 14 cars; every further car adds one card of about 16 instances
		expect(count).toBeLessThan(700 + 16 * (#ui.module("Config/VehicleCatalog").all() - 14))
		Garage.close()
	end)
end
