-- The first minute as the player sees it: the loading screen is only told to
-- go when the menu's picture is complete, and every trip between menu and
-- road happens behind black. (The loading screen itself: LoadingScreen.spec;
-- the staging area: world/Staging.spec.)

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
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

	-- The client before anything arrived; `scenery` is what the dressing reports.
	local function setup()
		local ui = UiEnv.new(t, { reducedMotion = false })
		local scenery = { ready = false, units = 0, queued = 0 }
		ui.controller("DressingController").getStats = function()
			return scenery
		end
		local trees = { queued = 0 }
		ui.controller("DecorController").getStats = function()
			return trees
		end
		ui.start(CONTROLLERS)
		return ui, ui.controller("MenuController"), scenery, trees
	end

	local function pad(ui)
		local part = ui.env.roblox.Instance.new("Part")
		part.Parent = ui.env.workspace
		part:AddTag(ui.module("Config/WorldConfig").Staging.tag)
	end

	local function finish(ui, scenery)
		local names = ui.module("Config/GameConfig").WorldAttributes
		ui.env.workspace:SetAttribute(names.Ready, true)
		pad(ui)
		scenery.ready, scenery.units = true, 40
	end

	local function black(ui)
		local gui = ui.gui("Transition")
		return if gui then 1 - ui.find(gui, "Black").BackgroundTransparency else 0
	end

	t.describe("loading screen", function()
		t.it("goes only when the city, the pad, the car and the streets around it stand", function()
			local ui, Menu, scenery, trees = setup()
			local SceneReady = ui.module("UI/SceneReady")
			local player = ui.env.game:GetService("Players").LocalPlayer
			local function ready()
				ui.env.advance(0.05, 6)
				return player:GetAttribute(Menu.READY_ATTRIBUTE) == true
			end
			expect(ready()).toBe(false)
			expect(SceneReady.missing()).toBe("city")
			ui.env.workspace:SetAttribute(ui.module("Config/GameConfig").WorldAttributes.Ready, true)
			expect(ready()).toBe(false)
			expect(SceneReady.missing()).toBe("staging area")
			pad(ui)
			expect(ready()).toBe(false)
			expect(SceneReady.missing()).toBe("car") -- the profile has not arrived
			ui.profile()
			expect(ready()).toBe(false)
			expect(SceneReady.missing()).toBe("car body") -- its meshes are still being built
			ui.controller("CarMeshController").isPending = function()
				return false
			end
			expect(SceneReady.missing()).toBe("buildings")
			scenery.ready, scenery.units, scenery.queued = true, 40, 12
			expect(ready()).toBe(false)
			scenery.queued = 0
			trees.queued = 3
			expect(ready()).toBe(false)
			expect(SceneReady.missing()).toBe("trees")
			trees.queued = 0
			expect(ready()).toBe(true)
			expect(SceneReady.missing()).toBeNil()
			expect(ui.env.errors()).toEqual({})
		end)

		t.it("does not wait forever for scenery once the city stands", function()
			local ui, Menu = setup()
			local player = ui.env.game:GetService("Players").LocalPlayer
			ui.env.workspace:SetAttribute(ui.module("Config/GameConfig").WorldAttributes.Ready, true)
			ui.env.advance(0.25, math.ceil((Menu.READY_TIMEOUT + 1) / 0.25))
			expect(player:GetAttribute(Menu.READY_ATTRIBUTE)).toBe(true)
			-- sooner than the loading screen's own limit for this stage
			expect(Menu.READY_TIMEOUT).toBeLessThan(20)
		end)
	end)

	t.describe("menu to road", function()
		t.it("goes black, then swaps menu for road, and opens behind the seated player", function()
			local ui, Menu, scenery = setup()
			finish(ui, scenery)
			ui.profile()
			ui.env.advance(0.05, 6)
			local MenuScene = ui.module("UI/MenuScene")
			local RoadEntry = ui.module("UI/RoadEntry")
			ui.env.onInvoke("RequestDeploy", function()
				return true, true
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			-- the server has answered, the picture is still the menu's
			expect(Menu.getState()).toBe("main")
			expect(MenuScene.getCar()).toBeTruthy()
			ui.env.advance(0.05, 10)
			expect(black(ui)).toBe(1)
			expect(Menu.getState()).toBe("hidden")
			expect(MenuScene.getCar()).toBeNil()
			-- not in the seat yet: stays black
			ui.env.advance(0.05, 40)
			expect(black(ui)).toBe(1)
			local model = ui.env.roblox.Instance.new("Model")
			ui.controller("VehicleController").getModel = function()
				return model
			end
			ui.env.advance(0.05, 2)
			expect(black(ui)).toBe(1) -- the camera settles first
			ui.env.advance(0.05, math.ceil((RoadEntry.SETTLE + 1) / 0.05))
			expect(black(ui)).toBe(0)
			local caption = ui.find(ui.gui("Transition"), "Caption")
			expect(ui.find(caption, "Title").Text).toBe(ui.module("Config/WorldConfig").Staging.name)
			expect(ui.find(caption, "Title").TextTransparency).toBeLessThan(0.1)
			ui.env.advance(0.1, 50)
			expect(ui.find(caption, "Title").TextTransparency).toBe(1)
			expect(ui.env.errors()).toEqual({})
		end)

		t.it("opens again even when the player never gets into the seat", function()
			local ui, _, scenery = setup()
			finish(ui, scenery)
			ui.profile()
			ui.env.onInvoke("RequestDeploy", function()
				return true, true
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			local RoadEntry = ui.module("UI/RoadEntry")
			ui.env.advance(0.1, math.ceil((RoadEntry.SEAT_TIMEOUT + RoadEntry.SETTLE + 2) / 0.1))
			expect(black(ui)).toBe(0)
		end)

		t.it("comes back to the menu with the reason when the server says no", function()
			local ui, Menu, scenery = setup()
			finish(ui, scenery)
			ui.profile()
			ui.env.advance(0.05, 6)
			ui.env.onInvoke("RequestDeploy", function()
				return true, false, "world_not_ready"
			end)
			ui.click(ui.find(ui.gui("Menu"), "Patrol"))
			ui.env.advance(0.05, 30)
			expect(black(ui)).toBe(0)
			expect(Menu.getState()).toBe("main")
			expect(ui.module("UI/MenuScene").getCar()).toBeTruthy()
			expect(ui.find(ui.gui("Menu"), "Status").Text).toContain("world_not_ready")
		end)

		t.it("writes the time of day like a clock", function()
			local clock = UiEnv.new(t).module("UI/RoadEntry").clock
			expect(clock(21.7)).toBe("9:42 PM")
			expect(clock(0)).toBe("12:00 AM")
			expect(clock(12.25)).toBe("12:15 PM")
			expect(clock(24.5)).toBe("12:30 AM")
		end)
	end)
end
