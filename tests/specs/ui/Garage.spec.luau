-- The motor pool: brand split, five stat lines, card thumbnails (built
-- lazily, freed on close), tier tabs and filters read from the catalog,
-- search, one lime action per car state, comparison with the active car,
-- test drive, terminals, gamepad, touch-sized controls, fits a phone,
-- instance budget. Purchase / spawn / customize flows through the menu are in
-- Menus.spec.luau.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"NotificationController",
		"GarageUiController",
	}

	local function card(ui: any, gui: any, id: string): any
		return ui.find(gui, "Cards"):FindFirstChild(id)
	end

	local function open(edit: ((profile: any) -> ())?, options: { [string]: any }?)
		local opts = options or {}
		local ui = UiEnv.new(t, { controllers = CONTROLLERS, reducedMotion = true, viewport = opts.viewport })
		if opts.device then
			ui.device(opts.device)
		end
		ui.profile(edit)
		ui.env.advance(1 / 60, 2)
		if opts.noPictures then
			ui.env.game:GetService("AssetService"):SetAttribute("ImageDenied", true)
		end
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
		expect(GarageViews.deltaText(-3.2)).toBe("-3.2")
		expect(GarageViews.deltaText(7.4 - 4.2 - 3.2)).toBe("") -- rounding noise
		expect(GarageViews.deltaText(0)).toBe("")
	end)

	t.it("shows each car's picture on its card, and no car that has no model yet", function()
		local ui, Garage, gui = open()
		local Preview = ui.module("UI/GaragePreview")
		local Picture = ui.module("UI/CarPicture")
		local Catalog = ui.module("Config/VehicleCatalog")
		ui.env.advance(1 / 60, #Catalog.all())
		local PackLibrary = ui.module("Vehicle/Mesh/PackLibrary")
		local pictures, soon = 0, 0
		for _, def in Catalog.all() do
			local item = card(ui, gui, def.id)
			local picture, thumb = item:FindFirstChild("ThumbPicture"), item:FindFirstChild("Thumb")
			expect(picture.Visible).toBe(PackLibrary.modelled(def.id)) -- every modelled car has its picture
			expect(Picture.has(def.id)).toBe(picture.Visible)
			expect(thumb:FindFirstChildOfClass("Model")).toBeNil()
			if picture.Visible then
				pictures += 1
				expect(picture.ImageContent.Uri).toContain("test://image/")
			else
				soon += 1
				expect(item:FindFirstChild("Tag").Text).toBe("COMING SOON")
			end
		end
		expect(pictures).toBeGreaterThan(15)
		print(pictures, "cars with a picture,", soon, "coming soon")
		expect(Preview.thumbCount()).toBe(0)
		-- opening again costs nothing: the images are kept
		local AssetService = ui.env.game:GetService("AssetService")
		local made = AssetService:GetAttribute("ImagesCreated")
		Garage.close()
		Garage.open()
		ui.env.advance(1 / 60, #Catalog.all())
		expect(AssetService:GetAttribute("ImagesCreated")).toBe(made)
		expect(#ui.env.warnings()).toBe(0)
	end)

	t.it("neither sells nor lends a car that has no model yet", function()
		local ui, Garage, gui = open(function(profile)
			profile.xp, profile.credits = 10000000, 99000000
		end)
		Garage.selectVehicle("apex")
		expect(ui.module("UI/GaragePreview").getShowroom()).toBeNil()
		expect(ui.find(gui, "Buy").Active).toBe(false)
		expect(ui.find(gui, "TestDrive").Visible).toBe(false)
		Garage.selectVehicle("monarch")
		expect(ui.module("UI/GaragePreview").getShowroom()).toBeTruthy()
		expect(ui.find(gui, "Buy").Active).toBe(true)
		expect(ui.find(gui, "TestDrive").Visible).toBe(true)
	end)

	t.it("previews the starter car in black and white, like the one that is spawned", function()
		local ui = open()
		local Customization = ui.module("Config/Customization")
		local def = ui.module("Config/VehicleCatalog").get("sentinel")
		-- a saved car holds only what was changed: nothing for a new player
		local worn = Customization.worn(def, {})
		expect(worn).toEqual(Customization.defaultLoadout(def))
		expect(worn.livery).toBe("livery_blackwhite")
		expect(Customization.worn(def, { paint = "nothing" })).toEqual(worn)
		local shown = ui.module("UI/GaragePreview").getShowroom()
		local fresh = ui.module("Vehicle/VehicleBuilder").build(def, worn, { display = true })
		local function colours(model)
			local seen = {}
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					local key = part.Color:ToHex()
					seen[key] = (seen[key] or 0) + 1
				end
			end
			return seen
		end
		expect(colours(shown)).toEqual(colours(fresh))
	end)

	t.it("falls back to a still model per visible card, built only once, freed on close", function()
		local ui, Garage, gui = open(nil, { noPictures = true })
		local Preview = ui.module("UI/GaragePreview")
		local Catalog = ui.module("Config/VehicleCatalog")
		expect(Garage.getTier()).toBe(0) -- ALL
		-- a few at once, the rest one per frame
		expect(Preview.thumbCount()).toBe(Preview.BURST)
		ui.env.advance(1 / 60, #Catalog.all())
		local PackLibrary = ui.module("Vehicle/Mesh/PackLibrary")
		local visible, stills = 0, 0
		for _, def in Catalog.all() do
			local item = card(ui, gui, def.id)
			if item.Visible then
				visible += 1
				local thumb = item:FindFirstChild("Thumb")
				expect(thumb.ClassName).toBe("ViewportFrame")
				expect(thumb:FindFirstChildOfClass("Model") ~= nil).toBe(PackLibrary.modelled(def.id))
				stills += if PackLibrary.modelled(def.id) then 1 else 0
				expect(thumb:FindFirstChildOfClass("Camera")).toBeTruthy()
			end
		end
		expect(visible).toBe(#Catalog.all())
		expect(Preview.thumbCount()).toBe(stills)
		local kept = card(ui, gui, "dart"):FindFirstChild("Thumb"):FindFirstChildOfClass("Model")
		Garage.refresh()
		Garage.setTier(2)
		ui.env.advance(1 / 60, 5)
		expect(Preview.thumbCount()).toBe(stills) -- no rebuild
		expect(card(ui, gui, "dart"):FindFirstChild("Thumb"):FindFirstChildOfClass("Model")).toBe(kept)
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

	t.it("has a tab for every tier of the catalog and filters by brand and body type", function()
		local ui, Garage, gui = open()
		local Catalog = ui.module("Config/VehicleCatalog")
		local Stats = ui.module("UI/GarageStats")
		local names = Stats.tierNames()
		local function shown(): { any }
			local list = {}
			for _, def in Catalog.all() do
				if card(ui, gui, def.id).Visible then
					table.insert(list, def)
				end
			end
			return list
		end
		for tier, name in names do
			local tab = ui.find(gui, "Tier" .. tier)
			expect(tab:FindFirstChild("Label").Text).toBe(name)
			ui.click(tab)
			expect(Garage.getTier()).toBe(tier)
			local list = shown()
			expect(#list).toBeGreaterThan(0)
			for _, def in list do
				expect(def.tier).toBe(tier)
			end
		end
		expect(ui.find(gui, "Tiers"):FindFirstChild("Tier" .. (#names + 1))).toBeNil()
		ui.click(ui.find(gui, "TierAll"))
		expect(#shown()).toBe(#Catalog.all())
		-- the brand list opens under its field, only while it is needed
		expect(ui.find(gui, "Browse"):FindFirstChild("BrandsList")).toBeNil()
		ui.click(ui.find(gui, "Brands"))
		local pick
		for _, item in ui.find(gui, "BrandsList"):GetChildren() do
			if item:IsA("TextButton") and item.Text == "CORVA" then
				pick = item
			end
		end
		ui.click(pick)
		expect(ui.find(gui, "Browse"):FindFirstChild("BrandsList")).toBeNil()
		expect(ui.find(gui, "Brands"):FindFirstChild("Label").Text).toBe("CORVA")
		local corva = shown()
		expect(#corva).toBeGreaterThan(0)
		for _, def in corva do
			expect((Stats.brand(def))).toBe("CORVA")
		end
		-- a filter without a match says so
		ui.click(ui.find(gui, "Types"))
		for _, item in ui.find(gui, "TypesList"):GetChildren() do
			if item:IsA("TextButton") and item.Text == "SUV" then
				pick = item
			end
		end
		ui.click(pick)
		for _, def in shown() do
			expect(Stats.kind(def)).toBe("SUV")
		end
		expect(ui.find(gui, "None").Visible).toBe(#shown() == 0)
		-- opening again starts from everything
		Garage.close()
		Garage.open()
		expect(#shown()).toBe(#Catalog.all())
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("shows one primary action per car state", function()
		local ui, Garage, gui = open(function(p)
			p.xp = 2000
			p.credits = 100000
		end)
		local Theme = ui.module("UI/Theme")
		local function lime(): { string }
			local names = {}
			for _, name in { "Buy", "Select", "TestDrive", "Customize" } do
				local button = ui.find(gui, name)
				if button.Visible and button.BackgroundColor3 == Theme.Color.Go then
					table.insert(names, name)
				end
			end
			return names
		end
		-- owned, active or not: SPAWN THIS VEHICLE (lime) + CUSTOMIZE
		for _, id in { "sentinel", "dart" } do
			Garage.selectVehicle(id)
			expect(lime()).toEqual({ "Select" })
			expect(ui.find(gui, "Select"):FindFirstChild("Label").Text).toBe("SPAWN THIS VEHICLE")
			expect(ui.find(gui, "Customize").Visible).toBe(true)
			expect(ui.find(gui, "Buy").Visible).toBe(false)
			expect(ui.find(gui, "TestDrive").Visible).toBe(false)
			expect(ui.find(gui, "Gate").Text).toBe(if id == "sentinel" then "ACTIVE VEHICLE" else "OWNED")
		end
		-- not owned: BUY (lime) + TEST DRIVE
		Garage.selectVehicle("outrider")
		expect(lime()).toEqual({ "Buy" })
		expect(ui.find(gui, "TestDrive").Visible).toBe(true)
		expect(ui.find(gui, "Select").Visible).toBe(false)
		expect(ui.find(gui, "Customize").Visible).toBe(false)
		-- the white tick marks the active car on every bar
		expect(ui.find(gui, "Stat_power"):FindFirstChild("Tick").Visible).toBe(true)
		expect(ui.find(gui, "Compare").Text).toContain("SENTINEL")
		-- deltas are in the unit of the figure: a quicker 0-60 is a minus, green
		local quick, slow = Garage.getSelected(), "sentinel"
		local list = ui.module("Config/VehicleCatalog")
		local gained = list.get(quick).zeroToSixty - list.get(slow).zeroToSixty
		expect(gained).toBeLessThan(0)
		local accel = ui.find(gui, "Stat_accel"):FindFirstChild("Delta")
		expect(accel.Text).toBe((string.gsub(string.format("-%.1f", -gained), "%.0$", "")))
		expect(accel.TextColor3).toEqual(Theme.Color.Money)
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

	t.it("test drives a car that is not owned and reports a refusal", function()
		local ui, Garage, gui = open()
		local asked, answer = nil, { true, false, "cooldown" }
		ui.env.onInvoke("TestDrive", function(id)
			asked = id
			return table.unpack(answer)
		end)
		Garage.selectVehicle("warden") -- locked: a drive is still allowed
		ui.click(ui.find(gui, "TestDrive"))
		expect(asked).toBe("warden")
		expect(Garage.isOpen()).toBe(true)
		expect(ui.find(gui, "Message").Text).toContain("test drive")
		answer = { true, true, 90 }
		ui.click(ui.find(gui, "TestDrive"))
		expect(Garage.isOpen()).toBe(false)
		expect(ui.hasText(ui.playerGui(), "TEST DRIVE")).toBe(true)
	end)

	t.it("opens from a garage terminal over a hidden HUD and gives it back", function()
		local ui, Garage, gui = open()
		Garage.close()
		local R = ui.env.roblox
		local kiosk = R.Instance.new("Part")
		local prompt = R.Instance.new("ProximityPrompt")
		prompt.Name = "GaragePrompt"
		prompt.Parent = kiosk
		kiosk.Parent = ui.env.workspace
		kiosk:AddTag("GarageTerminal")
		ui.env.game:GetService("CollectionService"):GetInstanceAddedSignal("GarageTerminal"):Fire(kiosk)
		ui.env.advance(1 / 60, 2)
		local hidden = {}
		local Hud = ui.controller("HudController")
		local original = Hud.setHidden
		Hud.setHidden = function(reason, on)
			hidden[reason] = on
			original(reason, on)
		end
		prompt.Triggered:Fire(ui.env.game:GetService("Players").LocalPlayer)
		expect(Garage.isOpen()).toBe(true)
		expect(hidden.motorpool).toBe(true)
		ui.click(ui.find(gui, "Back"))
		expect(Garage.isOpen()).toBe(false)
		expect(hidden.motorpool).toBe(false)
		Hud.setHidden = original
	end)

	t.it("steps through the tiers with L1 / R1 and leaves with B on a gamepad", function()
		local ui, Garage, gui = open(nil, { device = "gamepad" })
		local GuiService = ui.env.game:GetService("GuiService")
		local Input = ui.env.game:GetService("UserInputService")
		local Enum = ui.env.roblox.Enum
		expect(GuiService.SelectedObject).toBe(card(ui, gui, "sentinel"))
		local function key(code)
			Input.InputBegan:Fire({ KeyCode = code, UserInputType = Enum.UserInputType.Gamepad1 }, false)
		end
		key(Enum.KeyCode.ButtonR1)
		expect(Garage.getTier()).toBe(1)
		key(Enum.KeyCode.ButtonL1)
		key(Enum.KeyCode.ButtonL1)
		expect(Garage.getTier()).toBe(#ui.module("UI/GarageStats").tierNames())
		-- an open list closes first
		ui.click(ui.find(gui, "Brands"))
		key(Enum.KeyCode.ButtonB)
		expect(ui.find(gui, "Browse"):FindFirstChild("BrandsList")).toBeNil()
		expect(Garage.isOpen()).toBe(true)
		key(Enum.KeyCode.ButtonB)
		expect(Garage.isOpen()).toBe(false)
	end)

	t.it("frames every car inside its picture", function()
		local ui = UiEnv.new(t, { controllers = { "InputController" } })
		local Preview = ui.module("UI/GaragePreview")
		local V = ui.env.roblox.Vector3
		local size = V.new(7, 5, 18)
		local wide = Preview.distance(size, Preview.THUMB_VIEW, 30, 2.3, false)
		local narrow = Preview.distance(size, Preview.THUMB_VIEW, 30, 1, false)
		expect(narrow).toBeGreaterThan(wide)
		expect(Preview.distance(size, Preview.THUMB_VIEW, 30, 2.3, true)).toBeGreaterOrEqual(wide)
		expect(math.abs(Preview.distance(size * 2, Preview.THUMB_VIEW, 30, 2.3, false) - wide * 2)).toBeLessThan(0.01)
		-- the views look at the nose (-Z)
		expect(Preview.VIEW.Z).toBeLessThan(0)
		expect(Preview.THUMB_VIEW.Z).toBeLessThan(0)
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
		-- worst case: the top bar takes 58 of 390 pixels -> 634 units, margins 16
		local phone, _, small = open(nil, { device = "touch", viewport = ui.env.roblox.Vector2.new(844, 390) })
		local tight = phone.find(small, "Preview")
		expect(634 - 16 - 48 - 60 + tight.Size.Y.Offset - 2 * 16).toBeGreaterOrEqual(120)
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
