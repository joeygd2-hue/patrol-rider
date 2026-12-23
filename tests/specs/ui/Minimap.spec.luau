-- Minimap: built once from the real plan within an instance budget,
-- heading-up rotation, auto-zoom, cell culling, pooled route and markers,
-- no instance creation per frame.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"VehicleController",
		"TrafficController",
		"DispatchController",
		"PursuitController",
		"MinimapController",
	}

	local function setup()
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
		ui.profile()
		ui.sit()
		ui.env.advance(1 / 60, 2)
		return ui, ui.controller("MinimapController")
	end

	t.describe("MinimapGeometry", function()
		t.it("simplifies straight runs to their end points and keeps real bends", function()
			local ui = UiEnv.new(t)
			local Geometry = ui.module("UI/MinimapGeometry")
			local V3 = ui.env.roblox.Vector3
			local straight = {}
			for i = 0, 20 do
				table.insert(straight, V3.new(i * 10, 0, 0))
			end
			expect(#Geometry.simplify(straight, 1)).toBe(2)
			local bend =
				{ V3.new(0, 0, 0), V3.new(50, 0, 0), V3.new(100, 0, 0), V3.new(100, 0, 50), V3.new(100, 0, 100) }
			local simple = Geometry.simplify(bend, 1)
			expect(#simple).toBe(3)
			expect(simple[2]).toEqual(V3.new(100, 0, 0))
			expect(Geometry.zoomFor(0)).toBeGreaterThan(Geometry.zoomFor(200))
		end)

		t.it("buckets the real plan into cells and reports the reduction", function()
			local ui = UiEnv.new(t)
			local Geometry = ui.module("UI/MinimapGeometry")
			local plan = ui.module("World/WorldData").get().plan
			local map = Geometry.build(plan, { scale = 0.1, cell = 2000, tolerance = 5 })
			print(
				string.format(
					"[measure] minimap geometry: %d road points -> %d after simplification, %d segments in %d cells",
					map.pointsIn,
					map.pointsOut,
					map.segmentCount,
					#map.cellList
				)
			)
			expect(map.segmentCount).toBeGreaterThan(100)
			expect(map.pointsOut).toBeLessOrEqual(map.pointsIn)
			local total = 0
			for _, cell in map.cellList do
				total += #cell.segments
			end
			expect(total).toBe(map.segmentCount)
		end)
	end)

	t.it("builds from the real plan within its instance budget and creates nothing per frame", function()
		local ui, Minimap = setup()
		local gui = ui.gui("Minimap")
		expect(gui.Enabled).toBe(true)
		expect(gui.ResetOnSpawn).toBe(false)
		local count = Minimap.build()
		print(string.format("[measure] minimap: %d instances after the one-time build", count))
		expect(count).toBeLessThan(2500)
		local Dispatch = ui.controller("DispatchController")
		local V3 = ui.env.roblox.Vector3
		Dispatch.getRoute = function()
			local points = {}
			for i = 0, 200 do
				table.insert(points, V3.new(i * 20, 0, i * 5))
			end
			return points
		end
		local model = ui.scene.model
		for frame = 1, 90 do
			model:PivotTo(ui.env.roblox.CFrame.new(frame * 30, 3, frame * 10))
			ui.env.advance(1 / 60, 1)
		end
		expect(#gui:GetDescendants()).toBe(count)
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("turns heading-up, centres the car and zooms out with speed", function()
		local ui, Minimap = setup()
		local gui = ui.gui("Minimap")
		local CFrame, V3 = ui.env.roblox.CFrame, ui.env.roblox.Vector3
		local model = ui.scene.model
		-- on the bay straight, facing east
		model:PivotTo(CFrame.lookAt(V3.new(6800, 34, 4400), V3.new(7800, 34, 4400)))
		ui.env.advance(1 / 60, 1)
		local pivot = ui.find(gui, "Pivot")
		expect(pivot.Rotation).toBeNear(-90, 1e-3)
		local map = ui.find(gui, "Map")
		expect(map.Position.X.Offset).toBeNear(-6800 * Minimap.SCALE, 0.01)
		expect(map.Position.Y.Offset).toBeNear(-4400 * Minimap.SCALE, 0.01)
		local slow = Minimap.getZoom()
		local state = ui.controller("VehicleController").getState()
		state.speed = 300
		ui.env.advance(1 / 30, 90)
		expect(Minimap.getZoom()).toBeLessThan(slow)
		expect(ui.find(gui, "Zoom").Scale).toBeNear(Minimap.getZoom(), 1e-6)
		-- only cells near the car are drawn
		local shown, total = 0, 0
		for _, child in map:GetChildren() do
			if string.sub(child.Name, 1, 5) == "Cell_" then
				total += 1
				if child.Visible then
					shown += 1
				end
			end
		end
		expect(shown).toBeGreaterThan(0)
		expect(shown).toBeLessThan(total)
	end)

	t.it("draws the route from the pooled bars", function()
		local ui = setup()
		local V3 = ui.env.roblox.Vector3
		ui.controller("DispatchController").getRoute = function()
			return { V3.new(0, 0, 0), V3.new(100, 0, 0), V3.new(100, 0, 100) }
		end
		ui.env.advance(1 / 60, 40)
		local gui = ui.gui("Minimap")
		expect(ui.find(gui, "Route1").Visible).toBe(true)
		expect(ui.find(gui, "Route2").Visible).toBe(true)
		expect(ui.find(gui, "Route3").Visible).toBe(false)
		expect(ui.find(gui, "Route1").Size.X.Offset).toBeNear(100 * 0.1 + 3, 0.01)
	end)

	t.it("shows the suspect solid, flashing in the grace period and as a last-known X with a search ring", function()
		local ui = setup()
		local gui = ui.gui("Minimap")
		local V3, CFrame = ui.env.roblox.Vector3, ui.env.roblox.CFrame
		local Traffic = ui.controller("TrafficController")
		Traffic.getCar = function(id)
			return if id == 12 then { cframe = CFrame.new(300, 0, 300) } else nil
		end
		ui.env.receive("IncidentUpdate", {
			id = 4,
			kind = "stolen",
			title = "Stolen vehicle",
			phase = "Pursuit",
			priority = 3,
			origin = "dispatch",
			suspectCarId = 12,
			position = V3.new(300, 0, 300),
			road = "Ring Road",
			district = "Downtown",
			heading = "northbound",
			vehicleColor = "black",
			vehicleClass = "sedan",
			units = { 900 },
			createdAt = ui.env.serverTime(),
			difficulty = 3,
			resolve = 1,
			payout = 300,
		})
		local Codec = ui.module("Pursuit/PursuitHudCodec")
		local seq = 0
		local function hud(fields)
			seq += 1
			local base = {
				incidentId = 4,
				phase = "Pursuit",
				resolve = 0.8,
				distance = 200,
				inContact = true,
				pulseCharge = 0,
				elapsed = 10,
				cleanScore = 1,
				suspectSpeed = 120,
				unitsInContact = 1,
				seq = seq,
				mode = "pursuit",
				visual = "solid",
			}
			for k, v in fields or {} do
				base[k] = v
			end
			ui.env.receive("PursuitHud", Codec.encode(base))
			ui.env.advance(1 / 60, 2)
		end
		hud()
		local dot = ui.find(gui, "Suspect")
		expect(dot.Visible).toBe(true)
		expect(dot.Position.X.Offset).toBeNear(30, 0.01)
		hud({ visual = "grace" })
		local seen = { [true] = 0, [false] = 0 }
		for _ = 1, 30 do
			ui.env.advance(1 / 60, 1)
			seen[dot.Visible] += 1
		end
		expect(seen[true]).toBeGreaterThan(0)
		expect(seen[false]).toBeGreaterThan(0) -- flashing
		hud({ visual = "search", lastKnown = V3.new(500, 0, 200), searchRadius = 400 })
		expect(dot.Visible).toBe(false)
		expect(ui.find(gui, "LastKnown").Visible).toBe(true)
		expect(ui.find(gui, "SearchRing").Visible).toBe(true)
		expect(ui.find(gui, "SearchRing").Size.X.Offset).toBeNear(80, 0.01)
	end)
end
