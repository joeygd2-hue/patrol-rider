-- Full-screen map: the Map action opens it (with the dispatch calls board)
-- while driving and closes both; districts with names, roads built once,
-- HQ, the player arrow and the route; leaves the calls board's column free.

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
		"DispatchUiController",
		"MapUiController",
	}

	local function driving()
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS, reducedMotion = true })
		ui.profile()
		ui.env.advance(1 / 60, 2)
		ui.sit()
		ui.env.advance(1 / 60, 3)
		return ui, ui.controller("MapUiController"), ui.controller("DispatchUiController")
	end

	t.it("opens with the calls board on Map while driving and closes both", function()
		local ui, Map, Dispatch = driving()
		expect(Map.isOpen()).toBe(false)
		ui.press("Map")
		expect(Map.isOpen()).toBe(true)
		expect(ui.gui("Map").Enabled).toBe(true)
		expect(ui.find(ui.gui("Map"), "MapCredit").Text).toBe("Road layout: © OpenStreetMap contributors")
		expect(Dispatch.isCallsOpen()).toBe(true)
		ui.press("Map")
		expect(Map.isOpen()).toBe(false)
		expect(ui.gui("Map").Enabled).toBe(false)
		expect(Dispatch.isCallsOpen()).toBe(false)
		-- the CLOSE MAP button
		ui.press("Map")
		ui.click(ui.find(ui.gui("Map"), "Close"))
		expect(Map.isOpen()).toBe(false)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("stays shut on foot", function()
		local ui = UiEnv.new(t, { controllers = CONTROLLERS })
		ui.profile()
		ui.env.advance(1 / 60, 2)
		local Map = ui.controller("MapUiController")
		ui.press("Map")
		expect(Map.isOpen()).toBe(false)
	end)

	t.it(
		"draws the water, every place with its name, the roads once, the start lot, the player and the route",
		function()
			local ui, Map = driving()
			local WorldData = ui.module("World/WorldData")
			local plan = WorldData.get().plan
			local V3 = ui.env.roblox.Vector3
			ui.controller("DispatchController").getRoute = function()
				return { V3.new(0, 0, 0), V3.new(800, 0, 0), V3.new(800, 0, 900) }
			end
			Map.open()
			ui.env.advance(1 / 60, 40)
			local view = Map.getView()
			local names = 0
			for _, district in plan.districts do
				local label = view.labels:FindFirstChild("Label_" .. district.name)
				expect(label).toBeTruthy()
				expect(label.Text).toBe(string.upper(district.name))
				names += 1
				-- no name on top of another
				for _, other in view.labels:GetChildren() do
					local dx = math.abs(other.Position.X.Offset - label.Position.X.Offset)
					local dy = math.abs(other.Position.Y.Offset - label.Position.Y.Offset)
					expect(other == label or dy >= 22 or dx > 5 * (#other.Text + #label.Text) + 16).toBe(true)
				end
			end
			expect(names).toBeGreaterThan(8)
			local roads = #view.roads:GetChildren()
			expect(roads).toBeGreaterThan(200)
			expect(#view.districts:GetChildren()).toBeGreaterThan(60)
			expect(view.hq.Visible).toBe(true)
			-- player arrow on the car
			local pivot = ui.controller("VehicleController").getModel():GetPivot()
			local x, y = Map.toCanvas(pivot.Position)
			expect(view.player.Position.X.Offset).toBeNear(x, 1)
			expect(view.player.Position.Y.Offset).toBeNear(y, 1)
			-- route in lime
			local shown = 0
			for _, bar in view.routeBars do
				if bar.Visible then
					shown += 1
					expect(bar.BackgroundColor3).toEqual(ui.module("UI/Theme").Map.Route)
				end
			end
			expect(shown).toBe(2)
			expect(view.where.Text).toContain("YOU ARE IN")
			-- reopening does not rebuild the roads
			Map.close()
			Map.open()
			expect(#view.roads:GetChildren()).toBe(roads)
			local total = #ui.gui("Map"):GetDescendants()
			print(string.format("[measure] full map: %d instances (%d road segments)", total, roads))
			expect(total).toBeLessThan(2000)
		end
	)

	t.it("fits the map left of the calls board at 16:9", function()
		local ui, Map = driving()
		Map.open()
		local view = Map.getView()
		local MapViews = ui.module("UI/MapViews")
		local DispatchViews = ui.module("UI/DispatchViews")
		local area = view.area
		local right = area.Position.X.Offset + area.Size.X.Offset
		local columnLeft = 1920 - DispatchViews.RIGHT - DispatchViews.WIDTH
		expect(right).toBeLessOrEqual(columnLeft)
		-- the canvas keeps the map's aspect inside the area
		local canvas = view.canvas
		expect(canvas.Size.X.Offset).toBeLessOrEqual(area.Size.X.Offset + 1e-6)
		expect(canvas.Size.Y.Offset).toBeLessOrEqual(area.Size.Y.Offset + 1e-6)
		local scale, w, h = MapViews.fit({ minX = 0, maxX = 100, minZ = 0, maxZ = 50 }, 400, 400)
		expect(scale).toBe(4)
		expect(w).toBe(400)
		expect(h).toBe(200)
	end)
end
