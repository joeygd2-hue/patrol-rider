-- Main / pause menu, career file, garage (purchase / spawn / customize through
-- the bay, against stubbed remotes) and settings (round trip). The bay's own
-- screen is tested in tests/specs/garage/BayScreen.spec.luau.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"TrafficController",
		"DispatchController",
		"PursuitController",
		"RadarController",
		"HudController",
		"DispatchUiController",
		"RadarUiController",
		"MinimapController",
		"BayController",
		"GarageUiController",
		"SettingsUiController",
		"DailyUiController",
		"MenuController",
	}

	local function setup(options: { [string]: any }?)
		local opts = options or {}
		local ui = UiEnv.new(t, { drive = opts.drive, reducedMotion = true })
		if opts.configure then
			opts.configure(ui)
		end
		ui.start(CONTROLLERS)
		ui.profile(opts.profile)
		if opts.device then
			ui.device(opts.device)
		end
		return ui, ui.controller("MenuController")
	end

	t.describe("main menu", function()
		t.it("opens over the cinematic camera on join and hides the driving screens", function()
			for _, device in { "keyboard", "gamepad", "touch" } do
				local ui, Menu = setup({ device = device })
				expect(Menu.getState()).toBe("main")
				local gui = ui.gui("Menu")
				expect(gui.Enabled).toBe(true)
				expect(ui.gui("MenuBackdrop").Enabled).toBe(true)
				expect(ui.gui("MenuBackdrop").ScreenInsets).toBe(ui.env.roblox.Enum.ScreenInsets.None)
				local main = ui.find(gui, "Main")
				expect(ui.find(main, "Patrol").Visible).toBe(true)
				expect(ui.find(main, "Resume").Visible).toBe(false)
				expect(ui.find(main, "Station").Visible).toBe(false)
				expect(ui.find(main, "Rank").Text).toBe("CADET")
				expect(ui.find(main, "Credits").Text).toContain("$")
				expect(ui.find(main, "Vehicle").Text).toBe(
					string.upper(ui.module("Config/VehicleCatalog").get("sentinel").name)
				)
				ui.env.advance(1 / 60, 10)
				-- the menu camera films the car
				local camera = ui.env.workspace.CurrentCamera
				expect(camera.CameraType).toBe(ui.env.roblox.Enum.CameraType.Scriptable)
				if device == "gamepad" then
					local GuiService = ui.env.game:GetService("GuiService")
					expect(GuiService.SelectedObject).toBe(ui.find(main, "Patrol"))
				end
				expect(ui.env.errors()).toEqual({})
			end
		end)

		t.it("shows the active car on the staging area, frames it with focus, and clears it on deploy", function()
			local ui, Menu = setup()
			ui.env.advance(1 / 60, 5)
			local MenuScene = ui.module("UI/MenuScene")
			local car = MenuScene.getCar()
			expect(car).toBeTruthy()
			expect(car.Name).toBe("sentinel")
			-- standing on its spot of the staging area, client-only and inert
			local plan = ui.module("World/WorldData").get().plan
			local spot = ui.module("World/Build/Staging").show(plan)
			local def = ui.module("Config/VehicleCatalog").get("sentinel")
			local pivot = car:GetPivot()
			expect(
				(pivot.Position - (spot * ui.env.roblox.CFrame.new(0, def.chassis.geometry.comHeight, 0)).Position).Magnitude
			).toBeLessThan(0.01)
			for _, part in car:GetDescendants() do
				if part:IsA("BasePart") then
					expect(part.Anchored).toBe(true)
					expect(part.CanCollide).toBe(false)
					expect(part.CanQuery).toBe(false)
				end
			end
			-- the camera orbits the car at the showroom radius, depth of field on
			local camera = ui.env.workspace.CurrentCamera
			local distance = (camera.CFrame.Position - pivot.Position).Magnitude
			expect(distance).toBeGreaterThan(MenuScene.RADIUS - 0.5)
			expect(distance).toBeLessThan(MenuScene.RADIUS + MenuScene.HEIGHT + 0.5)
			-- it swings in front of the car and never goes round behind it
			for phase = 0, 6.2, 0.4 do
				local eye = spot:PointToObjectSpace(MenuScene.view(phase).Position)
				expect(eye.Z).toBeLessThan(-6)
				expect(math.abs(eye.X)).toBeLessThan(13)
			end
			expect(camera:FindFirstChild("PatrolriderMenuFocus").Enabled).toBe(true)
			expect(camera:FindFirstChild("PatrolriderMenuBlur").Enabled).toBe(false)
			-- a full-screen page blurs the scene
			ui.click(ui.find(ui.gui("Menu"), "Career"))
			expect(camera:FindFirstChild("PatrolriderMenuBlur").Enabled).toBe(true)
			ui.click(ui.find(ui.gui("Menu"), "Back"))
			expect(camera:FindFirstChild("PatrolriderMenuBlur").Enabled).toBe(false)
			-- Studio's free camera: the menu stops writing the camera
			ui.env.workspace:SetAttribute(Menu.FREE_CAMERA_ATTRIBUTE, true)
			local held = ui.env.roblox.CFrame.new(1, 2, 3)
			camera.CFrame = held
			ui.env.advance(1 / 60, 5)
			expect(camera.CFrame).toEqual(held)
			ui.env.workspace:SetAttribute(Menu.FREE_CAMERA_ATTRIBUTE, nil)
			-- deploying removes the car
			ui.env.onInvoke("RequestDeploy", function()
				return true, true
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			expect(MenuScene.getCar()).toBeNil()
			expect(ui.env.workspace:FindFirstChild("PatrolriderMenuScene")).toBeNil()
		end)

		t.it("lays out plain text buttons along the bottom, the lime PATROL bottom right, links top right", function()
			local ui = setup()
			local Theme = ui.module("UI/Theme")
			local main = ui.find(ui.gui("Menu"), "Main")
			local row = ui.find(main, "Row")
			local shown = {}
			for _, child in row:GetChildren() do
				if child:IsA("TextButton") and child.Visible then
					table.insert(shown, child)
				end
			end
			table.sort(shown, function(a, b)
				return a.LayoutOrder < b.LayoutOrder
			end)
			local names = {}
			for _, button in shown do
				table.insert(names, button.Name)
				expect(button.Size.Y.Offset).toBeGreaterOrEqual(44)
				expect(button.BackgroundTransparency).toBe(1) -- words, not boxes
			end
			expect(names).toEqual({ "Garage", "Career", "Controls", "Settings" })
			local patrol = ui.find(main, "Patrol")
			expect(patrol.Parent).toBe(main)
			expect(patrol.AnchorPoint.X).toBe(1)
			expect(patrol.BackgroundColor3).toEqual(Theme.Color.Go)
			expect(patrol.Label.TextColor3).toEqual(Theme.Color.TextOnLight)
			-- row width fits a 19.5:9 phone (about 1612 units wide) with the pause STATION too
			local width = 0
			for _, child in row:GetChildren() do
				if child:IsA("TextButton") then
					width += child.Size.X.Offset
				end
			end
			width += 4 * 4
			expect(width).toBeLessThan(1612 - 2 * 64 - patrol.Size.X.Offset)
			for _, id in { "Daily", "Modes", "Squad" } do
				expect(ui.find(ui.find(main, "Links"), id)).toBeTruthy()
			end
		end)

		t.it("counts finished, unclaimed daily orders on the DAILY link", function()
			local ui = setup({
				profile = function(p)
					p.daily.challenges = {
						{ id = "stops", goal = 3, progress = 3, rewardCredits = 400, rewardXp = 120, claimed = false },
						{
							id = "arrests",
							goal = 2,
							progress = 0,
							rewardCredits = 600,
							rewardXp = 200,
							claimed = false,
						},
						{ id = "speeders", goal = 5, progress = 5, rewardCredits = 300, rewardXp = 90, claimed = true },
					}
				end,
			})
			local badge = ui.find(ui.find(ui.gui("Menu"), "Daily"), "Badge")
			expect(badge.Visible).toBe(true)
			expect(badge.Text).toBe("1")
		end)

		t.it("deploys the active vehicle through RequestDeploy from Patrol", function()
			local ui, Menu = setup()
			local asked
			ui.env.onInvoke("RequestDeploy", function(vehicleId)
				asked = vehicleId
				return true, true
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			expect(asked).toBe("sentinel")
			expect(Menu.getState()).toBe("hidden")
		end)

		t.it("reports a failed deploy and stays on the menu", function()
			local ui, Menu = setup()
			ui.env.onInvoke("RequestDeploy", function()
				return true, false, "world_not_ready"
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			expect(Menu.getState()).toBe("main")
			expect(ui.find(ui.gui("Menu"), "Status").Text).toContain("world_not_ready")
		end)

		t.it("is skipped entirely with GameConfig.Debug.SkipMenu, which also keeps AutoDeploy on", function()
			local ui, Menu = setup({
				configure = function(u)
					local GameConfig = u.module("Config/GameConfig")
					GameConfig.Debug.SkipMenu = true
				end,
			})
			expect(Menu.getState()).toBe("hidden")
			expect(ui.gui("Menu").Enabled).toBe(false)
			local fresh = UiEnv.new(t)
			local GameConfig = fresh.module("Config/GameConfig")
			expect(GameConfig.Debug.SkipMenu).toBe(false)
			expect(GameConfig.Debug.AutoDeploy).toBe(GameConfig.Debug.SkipMenu)
		end)
	end)

	t.describe("pause menu and career file", function()
		t.it("pauses with the Menu action while driving, resumes and returns to the station", function()
			local ui, Menu = setup({ drive = "sentinel" })
			ui.sit()
			expect(Menu.getState()).toBe("hidden")
			expect(ui.gui("Hud").Enabled).toBe(true)
			ui.press("Menu")
			expect(Menu.getState()).toBe("pause")
			expect(ui.gui("Hud").Enabled).toBe(false)
			local main = ui.find(ui.gui("Menu"), "Main")
			expect(ui.find(main, "Resume").Visible).toBe(true)
			expect(ui.find(main, "Station").Visible).toBe(true)
			ui.click(ui.find(main, "Resume"))
			expect(Menu.getState()).toBe("hidden")
			expect(ui.gui("Hud").Enabled).toBe(true)
			ui.press("Menu")
			ui.env.clearFired()
			ui.click(ui.find(main, "Station"))
			expect(#ui.env.fired("RequestDespawn")).toBe(1)
		end)

		t.it("opens the car list from the driver's seat and goes back to the road", function()
			local ui, Menu = setup({ drive = "sentinel" })
			ui.sit()
			expect(Menu.getState()).toBe("hidden")
			expect(Menu.openPage("career")).toBe(false)
			expect(Menu.openPage("garage")).toBe(true)
			expect(Menu.getState()).toBe("garage")
			local Garage = ui.controller("GarageUiController")
			expect(Garage.isOpen()).toBe(true)
			expect(Menu.openPage("garage")).toBe(false)
			Garage.back()
			ui.env.advance(1 / 60, 2)
			expect(Menu.getState()).toBe("hidden")
			expect(Garage.isOpen()).toBe(false)
			expect(ui.controller("VehicleController").getModel()).toBeTruthy()
		end)

		t.it("lists every key and gamepad button on the controls page", function()
			local ui, Menu = setup()
			local Input = ui.controller("InputController")
			local View = ui.module("UI/ControlsView")
			ui.click(ui.find(ui.gui("Menu"), "Controls"))
			expect(Menu.getState()).toBe("controls")
			local page = ui.find(ui.gui("Menu"), "ControlsPage")
			expect(page.Visible).toBe(true)
			expect(ui.find(ui.gui("Menu"), "Main").Visible).toBe(false)
			-- no action missing, none listed that does not exist
			local listed = {}
			for _, group in View.GROUPS do
				for _, entry in group.rows do
					expect(listed[entry[1]]).toBeNil()
					listed[entry[1]] = true
					expect(Input.describe(entry[1], "keyboard") ~= "").toBe(true)
				end
			end
			for action in Input.BINDINGS do
				expect(listed[action]).toBe(true)
			end
			local left = ui.find(page, "SignalLeft")
			expect(left.Keyboard:FindFirstChild("Text").Text).toBe("1")
			expect(left.Gamepad:FindFirstChild("Text").Text).toBe("-")
			expect(ui.find(page, "DriveBrake").Gamepad:FindFirstChild("Text").Text).toBe("LT")
			-- both columns end above the line about phones (page 1080 - 96 - 48 - 60 high)
			for index = 1, 2 do
				local height = 0
				for _, group in View.GROUPS do
					if group.column == index then
						height += View.HEADING_HEIGHT + View.GAP
						height += #group.rows * (View.ROW_HEIGHT + View.GAP)
					end
				end
				expect(height).toBeLessThan(1080 - 96 - 48 - 60 - 34)
			end
			ui.click(ui.find(page, "Back"))
			expect(Menu.getState()).toBe("main")
			expect(page.Visible).toBe(false)
		end)

		t.it("shows the career file with the rank ladder and claims a finished daily challenge", function()
			local ui, Menu = setup({
				profile = function(p)
					p.xp = 800
					p.stats.arrest = 12
					p.daily.streak = 3
					p.daily.challenges = {
						{ id = "stops", goal = 3, progress = 3, rewardCredits = 400, rewardXp = 120, claimed = false },
						{ id = "stops", goal = 4, progress = 2, rewardCredits = 600, rewardXp = 160, claimed = false },
					}
				end,
			})
			local claimed
			ui.env.onInvoke("ClaimDaily", function(index)
				claimed = index
				return true, true
			end)
			ui.click(ui.find(ui.gui("Menu"), "Career"))
			expect(Menu.getState()).toBe("career")
			local page = ui.find(ui.gui("Menu"), "CareerPage")
			expect(page.Visible).toBe(true)
			local Theme = ui.module("UI/Theme")
			expect(ui.find(page, "Rank2").BackgroundColor3).toEqual(Theme.Color.Gold) -- 800 XP = Trooper
			expect(ui.find(page, "arrest"):FindFirstChild("Value").Text).toBe("12")
			expect(ui.find(page, "Daily1").Visible).toBe(true)
			expect(ui.find(page, "Daily1"):FindFirstChild("Claim").Visible).toBe(true)
			expect(ui.find(page, "Daily2"):FindFirstChild("Claim").Visible).toBe(false)
			expect(ui.find(page, "Streak").Text).toBe("Duty streak: 3 days")
			ui.click(ui.find(page, "Daily1"):FindFirstChild("Claim"))
			expect(claimed).toBe(1)
			ui.click(ui.find(page, "Back"))
			expect(Menu.getState()).toBe("main")
		end)
	end)

	t.describe("garage", function()
		local function garage(edit: ((profile: any) -> ())?)
			local ui, Menu = setup({ profile = edit })
			ui.click(ui.find(ui.gui("Menu"), "Garage"))
			return ui, Menu, ui.controller("GarageUiController")
		end

		t.it("opens on the active vehicle with a ViewportFrame preview and stat bars", function()
			local ui, Menu, Garage = garage()
			expect(Menu.getState()).toBe("garage")
			expect(Garage.isOpen()).toBe(true)
			local gui = ui.gui("Garage")
			expect(gui.Enabled).toBe(true)
			expect(Garage.getSelected()).toBe("sentinel")
			local preview = ui.find(gui, "Preview")
			expect(preview.ClassName).toBe("ViewportFrame")
			expect(preview:FindFirstChildOfClass("Camera")).toBeTruthy()
			expect(preview:FindFirstChildOfClass("Model")).toBeTruthy()
			expect(ui.find(gui, "VehicleName").Text).toBe(
				string.upper(ui.module("Config/VehicleCatalog").get("sentinel").name)
			)
			expect(ui.find(gui, "Gate").Text).toBe("ACTIVE VEHICLE")
			expect(ui.find(gui, "Customize").Visible).toBe(true)
			expect(ui.find(gui, "Buy").Visible).toBe(false)
			ui.click(ui.find(gui, "Back"))
			expect(Menu.getState()).toBe("main")
			expect(gui.Enabled).toBe(false)
		end)

		t.it("shows live stat deltas and the rank gate of a locked vehicle", function()
			local ui, _, Garage = garage()
			Garage.selectVehicle("warden")
			local gui = ui.gui("Garage")
			local Catalog = ui.module("Config/VehicleCatalog")
			local warden, sentinel = Catalog.get("warden"), Catalog.get("sentinel")
			-- in the unit of the figure next to it
			local Format = ui.module("UI/Format")
			local delta = Format.speedValue(warden.topSpeed, "mph") - Format.speedValue(sentinel.topSpeed, "mph")
			expect(ui.find(gui, "Stat_speed"):FindFirstChild("Delta").Text).toBe(
				if delta > 0 then "+" .. delta elseif delta < 0 then tostring(delta) else ""
			)
			expect(ui.find(gui, "Gate").Text).toContain("REQUIRES")
			expect(ui.find(gui, "Buy").Active).toBe(false)
		end)

		t.it("buys an unlocked vehicle and makes an owned one active through the garage remotes", function()
			local ui, _, Garage = garage(function(p)
				p.xp = 2000 -- rank 3
				p.credits = 100000
			end)
			local bought, selected
			ui.env.onInvoke("PurchaseVehicle", function(id)
				bought = id
				return true, true
			end)
			ui.env.onInvoke("SelectVehicle", function(id)
				selected = id
				return true, true
			end)
			Garage.selectVehicle("outrider")
			local gui = ui.gui("Garage")
			expect(ui.find(gui, "Buy").Active).toBe(true)
			ui.click(ui.find(gui, "Buy"))
			expect(bought).toBe("outrider")
			expect(ui.find(gui, "Message").Text).toBe("Added to your garage.")
			Garage.selectVehicle("dart")
			ui.click(ui.find(gui, "Select"))
			expect(selected).toBe("dart")
		end)

		t.it("explains a refused purchase", function()
			local ui, _, Garage = garage(function(p)
				p.xp = 2000
				p.credits = 100000
			end)
			ui.env.onInvoke("PurchaseVehicle", function()
				return true, false, "insufficient_funds"
			end)
			Garage.selectVehicle("outrider")
			ui.click(ui.find(ui.gui("Garage"), "Buy"))
			expect(ui.find(ui.gui("Garage"), "Message").Text).toBe("Not enough credits.")
		end)

		t.it("spawns an owned car: makes it active, deploys it and leaves the menu", function()
			local ui, Menu, Garage = garage()
			local calls = {}
			ui.env.onInvoke("SelectVehicle", function(id)
				table.insert(calls, "select " .. id)
				return true, true
			end)
			ui.env.onInvoke("RequestDeploy", function(id)
				table.insert(calls, "deploy " .. id)
				return true, true
			end)
			Garage.selectVehicle("dart")
			ui.click(ui.find(ui.gui("Garage"), "Select"))
			expect(calls).toEqual({ "select dart", "deploy dart" })
			expect(Garage.isOpen()).toBe(false)
			expect(Menu.getState()).toBe("hidden")
			expect(ui.gui("Menu").Enabled).toBe(false)
		end)

		t.it("stays open with the reason when a spawn is refused", function()
			local ui, Menu, Garage = garage()
			ui.env.onInvoke("RequestDeploy", function()
				return true, false, "busy"
			end)
			ui.click(ui.find(ui.gui("Garage"), "Select"))
			expect(Garage.isOpen()).toBe(true)
			expect(Menu.getState()).toBe("garage")
			expect(#ui.find(ui.gui("Garage"), "Message").Text).toBeGreaterThan(0)
		end)

		t.it("CUSTOMIZE rolls the car into the bay; leaving the bay returns to the garage", function()
			local ui, Menu, Garage = garage()
			local Bay = ui.controller("BayController")
			local MenuScene = ui.module("UI/MenuScene")
			Garage.selectVehicle("dart")
			ui.click(ui.find(ui.gui("Garage"), "Customize"))
			expect(Bay.isOpen()).toBe(true)
			expect(Bay.getSession().scene.car.Name).toBe("dart")
			expect(Garage.isOpen()).toBe(false)
			expect({ MenuScene.getBlur() }).toEqual({ false, false })
			ui.press("Menu") -- one step back: out of the bay, not out of the menu
			expect(Bay.isOpen()).toBe(false)
			expect(Garage.isOpen()).toBe(true)
			expect(Garage.getSelected()).toBe("dart")
			expect(Menu.getState()).toBe("garage")
			expect({ MenuScene.getBlur() }).toEqual({ true, true })
			ui.click(ui.find(ui.gui("Garage"), "Back"))
			expect(Menu.getState()).toBe("main")
			expect(ui.env.errors()).toEqual({})
		end)
	end)

	t.describe("settings", function()
		t.it("has a control for every setting the player can change", function()
			local ui = setup()
			local Settings = ui.controller("SettingsUiController")
			local Schema = ui.module("Progression/SettingsSchema")
			local internal = {}
			for key, spec in Schema.specs do
				if spec.internal then
					table.insert(internal, key)
				else
					expect(Settings.control(key)).toBeTruthy()
				end
			end
			expect(internal).toEqual({ "graphicsChosen" })
			expect(Settings.control("hudScale")).toBeTruthy()
		end)

		t.it("round-trips: controls change the setting, the server patch goes out, snapshots redraw", function()
			local ui, Menu = setup()
			ui.click(ui.find(ui.gui("Menu"), "Settings"))
			expect(Menu.getState()).toBe("settings")
			local gui = ui.gui("Settings")
			expect(gui.Enabled).toBe(true)
			local Profile = ui.controller("ProfileController")
			ui.env.clearFired()
			ui.click(ui.find(gui, "engineVolume"):FindFirstChild("Minus"))
			ui.click(ui.find(gui, "speedUnit"):FindFirstChild("Next"))
			ui.click(ui.find(gui, "subtitles"):FindFirstChild("Toggle"))
			expect(Profile.getSetting("engineVolume")).toBeNear(0.75, 1e-9)
			expect(Profile.getSetting("speedUnit")).toBe("kph")
			expect(Profile.getSetting("subtitles")).toBe(false)
			expect(ui.find(gui, "engineVolume"):FindFirstChild("Value").Text).toBe("75%")
			expect(ui.find(gui, "speedUnit"):FindFirstChild("Value").Text).toBe("KM/H")
			ui.env.advance(0.1, 6)
			local patches = ui.env.fired("UpdateSettings")
			expect(#patches).toBe(1)
			local patch = patches[1].args[1]
			expect(patch.engineVolume).toBeNear(0.75, 1e-9)
			expect(patch.speedUnit).toBe("kph")
			expect(patch.subtitles).toBe(false)
			-- a later snapshot from the server redraws the rows
			ui.profile(function(p)
				p.settings.radarThreshold = 25
				p.settings.engineVolume = 0.75
				p.settings.speedUnit = "kph"
				p.settings.subtitles = false
			end)
			expect(ui.find(gui, "radarThreshold"):FindFirstChild("Value").Text).toBe("+25")
			ui.click(ui.find(gui, "Back"))
			expect(Menu.getState()).toBe("main")
		end)

		t.it("applies HUD scale at once through the layout", function()
			local ui = setup()
			local Settings = ui.controller("SettingsUiController")
			local Layout = ui.module("UI/Layout")
			Settings.change("hudScale", 1.2)
			expect(Layout.getHudScale()).toBeNear(1.2, 1e-9)
			expect(Settings.value("hudScale")).toBeNear(1.2, 1e-9)
			expect(ui.find(ui.gui("Hud"), "Scale").Scale).toBeNear(1.2, 1e-6)
		end)
	end)
end
