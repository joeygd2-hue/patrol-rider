-- The cockpit's working mirrors and centre screen: the scene behind the car
-- (RearScene, RearView, Mirrors), the pages (ScreenPages, Console, ScreenFeed)
-- and CockpitController opening and closing them.

return function(t)
	local expect = t.expect
	local ClientScene = t.load("sim/ClientScene")
	local roblox = require("@lune/roblox")
	local CFrame, Vector3, Color3, Instance = roblox.CFrame, roblox.Vector3, roblox.Color3, roblox.Instance
	local SHARED = "ReplicatedStorage/Shared/"
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	-- three straight lanes towards -Z, each of two pieces, lane 1 leftmost
	local function road()
		local lanes = {}
		for column = 1, 3 do
			for piece = 0, 1 do
				local id = column + piece * 3
				lanes[id] = {
					id = id,
					width = 12,
					left = if column > 1 then id - 1 else nil,
					right = if column < 3 then id + 1 else nil,
					next = if piece == 0 then { id + 3 } else {},
					connector = false,
					from = Vector3.new((column - 2) * 12, 0, -piece * 400),
				}
			end
		end
		local graph = {}
		function graph:lane(id)
			return lanes[id]
		end
		function graph:length()
			return 400
		end
		function graph:sampleCFrame(id, s, lateral)
			return CFrame.new(lanes[id].from + Vector3.new(lateral or 0, 0, -s))
		end
		function graph:nearest(position)
			local column = math.clamp(math.floor(position.X / 12 + 2.5), 1, 3)
			local piece = if position.Z < -400 then 1 else 0
			return {
				laneId = column + piece * 3,
				s = -position.Z - piece * 400,
				lateral = position.X - (column - 2) * 12,
				distance = 0,
			}
		end
		return graph, lanes
	end

	t.describe("the picture behind the car", function()
		local RearScene, RearView
		t.beforeEach(function()
			local env = t.newEnv({ side = "client" })
			RearScene = env.require(CLIENT .. "Cockpit/RearScene")
			RearView = env.require(CLIENT .. "Cockpit/RearView")
		end)

		local function shown(scene, first, count)
			local list = {}
			for index = first, first + count - 1 do
				if scene.slots[index].shown then
					table.insert(list, scene.slots[index])
				end
			end
			return list
		end

		local function sceneAt(position, cars)
			local graph, lanes = road()
			local scene = RearScene.new(graph, lanes)
			RearScene.update(scene, CFrame.new(position), cars or {}, 3.5, 17, Color3.new(0, 0, 0))
			return scene
		end

		t.it("follows the road back over the joint between two pieces", function()
			local graph, lanes = road()
			local scene = RearScene.new(graph, lanes)
			local lane, s = RearScene.behind(scene, 5, 30, 100)
			expect(lane).toBe(2)
			expect(s).toBeNear(330, 1e-6)
			-- the start of the road: stays at its end
			lane, s = RearScene.behind(scene, 2, 30, 100)
			expect(lane).toBe(2)
			expect(s).toBe(0)
		end)

		t.it("draws the road behind and hides it far from any road", function()
			local scene = sceneAt(Vector3.new(0, 2, -500))
			local strips = shown(scene, scene.road, 35)
			expect(#strips).toBe(35)
			-- the widest strip is the whole road and lies under the car
			expect(strips[1].size.X).toBeNear(36 + 2 * RearScene.RAIL, 1e-3)
			expect(strips[1].cframe.Position.Y).toBeLessThan(-1.9)
			expect(#shown(scene, scene.dashes, 20)).toBe(10) -- two lines between three lanes
			expect(#shown(sceneAt(Vector3.new(200, 2, -500)), 2, 35)).toBe(0)
		end)

		t.it("shows a car on the left on the left side of the mirror, and only cars behind", function()
			local function car(x, z)
				return {
					cframe = CFrame.new(x, 0, z),
					size = Vector3.new(7, 5, 18),
					color = Color3.new(1, 0, 0),
					lights = true,
					beacon = nil,
				}
			end
			local scene = sceneAt(Vector3.new(0, 2, -500), { car(-12, -460), car(0, -560) })
			local bodies = shown(scene, scene.cars, RearScene.CARS * 6)
			expect(#bodies).toBe(5) -- one car: shade, body, cabin, two lamps
			local lens = { from = Vector3.new(0, 2, -1), yaw = 0, pitch = 0, fov = 20, flank = false }
			local seen = RearView.pose(lens):PointToObjectSpace(bodies[2].cframe.Position)
			expect(seen.Z).toBeLessThan(0) -- in front of the lens
			expect(seen.X).toBeLessThan(0) -- left stays left, as in a mirror
			expect(RearView.project(lens, Vector3.new(-12, 0, 40), 400, 200)).toBeLessThan(200)
			expect(RearView.project(lens, Vector3.new(0, 0, -40), 400, 200)).toBe(nil)
		end)

		t.it("turns every box into an ordinary rotation", function()
			local pose = CFrame.new(3, 1, 20) * CFrame.Angles(0.1, 0.7, -0.2)
			local swapped = RearScene.swap(pose)
			local r, u, l = swapped.RightVector, swapped.UpVector, swapped.LookVector
			expect(r:Cross(u):Dot(-l)).toBeNear(1, 1e-4)
			expect(swapped.Position.X).toBeNear(-3, 1e-4)
			expect(l.X).toBeNear(-pose.LookVector.X, 1e-4)
			expect(l.Z).toBeNear(pose.LookVector.Z, 1e-4)
		end)
	end)

	t.describe("pages", function()
		local env, Console, ScreenPages
		t.beforeEach(function()
			env = t.newEnv({ side = "client" })
			Console = env.require(CLIENT .. "Cockpit/Console")
			ScreenPages = env.require(CLIENT .. "Cockpit/ScreenPages")
		end)

		t.it("cuts the lines of the map at its edge", function()
			local x1, y1, x2, y2 = ScreenPages.clip(-500, 0, 500, 0, 200, 100)
			expect(x1).toBeNear(-100, 1e-6)
			expect(x2).toBeNear(100, 1e-6)
			expect(y1 + y2).toBe(0)
			expect((ScreenPages.clip(-500, 60, 500, 60, 200, 100))).toBe(nil)
			expect((ScreenPages.clip(-10, -10, 10, 10, 200, 100))).toBe(-10)
		end)

		t.it("bends the guide lines to the side the wheels point", function()
			local info = { steer = 0, lock = 34, wheelbase = 10, half = 3.5, overhang = 3, ground = -2 }
			local straight = ScreenPages.guide(info, 1, 11, 8.5)
			expect(straight.X).toBeNear(3.8, 1e-6)
			info.steer = 0.5
			expect(ScreenPages.guide(info, 1, 11, 8.5).X).toBeGreaterThan(straight.X + 1)
			info.steer = -0.5
			expect(ScreenPages.guide(info, 1, 11, 8.5).X).toBeLessThan(straight.X - 1)
		end)

		t.it("shows the radio log and the plates it is given", function()
			local ScreenFeed = env.require(CLIENT .. "Cockpit/ScreenFeed")
			local part = Instance.new("Part")
			part.Size = Vector3.new(1, 0.6, 0.05)
			local view = Console.build(part, Color3.new(0, 0, 1))
			local info = ScreenFeed.new()
			info.log = {}
			for index = 1, 6 do
				table.insert(info.log, { who = "DISPATCH", text = "line " .. index, clock = "9:0" .. index .. " PM" })
			end
			info.reads = {
				{ plate = "7KDR204", look = "BLUE SEDAN", speed = "92 MPH", limit = "65", suspect = true },
				{ plate = "4ABC111", look = "WHITE VAN", speed = "61 MPH", limit = "65", suspect = false },
			}
			info.page = "radio"
			Console.update(view, info, 0.2)
			local texts = {}
			for _, item in view.page.frame:GetDescendants() do
				if item.Name == "Text" then
					table.insert(texts, item.Text)
				end
			end
			expect(texts).toEqual({ "line 3", "line 4", "line 5", "line 6" })
			info.page = "plate"
			Console.update(view, info, 0.2)
			expect(view.page.frame:FindFirstChild("Result").Text).toBe("WANTED")
			expect(view.page.frame.Shield.Plate.Text).toBe("7KDR204")
			expect(view.page.frame:FindFirstChild("Speed").Text).toBe("92 MPH  IN A 65")
			-- only the open page exists
			expect(view.root:FindFirstChild("Radio")).toBe(nil)
		end)
	end)

	t.describe("in the car", function()
		local function scene(id)
			local s = ClientScene.new(t, {
				controllers = {
					"ProfileController",
					"InputController",
					"VehicleController",
					"CameraController",
					"CockpitController",
				},
				vehicleId = id,
			})
			s.dt = 1 / 30
			s.model:AddTag("VehicleModel")
			s:sit()
			s.controllers.CameraController.setMode("cockpit")
			s.env.advance(s.dt, 20)
			function s.glass()
				local count = 0
				for _, part in s.model:GetChildren() do
					if part.Name == "MirrorGlass" then
						count += 1
					end
				end
				return count
			end
			function s.gear(gear)
				for _ = 1, 10 do
					s.controllers.VehicleController.getState().gear = gear
					s.controllers.CockpitController.update(s.dt)
				end
			end
			function s.screen(name)
				return s.model:FindFirstChild("DashScreen", true).Console:FindFirstChild(name, true)
			end
			return s
		end

		t.it("three mirrors in the cockpit view, none outside, one on low graphics", function()
			local s = scene("sentinel")
			expect(s.glass()).toBe(3)
			local left
			for _, part in s.model:GetChildren() do
				if part.Name == "MirrorGlass" and s.root.CFrame:PointToObjectSpace(part.CFrame.Position).X < -2 then
					left = part
				end
			end
			-- the picture faces the driver
			local facing = s.root.CFrame:VectorToObjectSpace(-left.CFrame.LookVector)
			expect(facing.Z).toBeGreaterThan(0.7)
			local pictures = {}
			for _, gui in s.env.game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui"):GetChildren() do
				if gui.Name == "Mirror" then
					pictures[gui.Adornee] = gui.RearView.Picture
				end
			end
			expect(pictures[left]:FindFirstChildOfClass("Camera")).toBeTruthy()
			-- nothing waits under the height where the engine deletes parts
			local boxes = 0
			for _, box in pictures[left]:GetChildren() do
				if box:IsA("BasePart") then
					boxes += 1
					expect(box.CFrame.Position.Y).toBeGreaterThan(-400)
				end
			end
			expect(boxes).toBeGreaterThan(50)
			s.controllers.CameraController.setMode("chase")
			s.env.advance(s.dt, 20)
			expect(s.glass()).toBe(0)
			expect(
				s.env.game:GetService("Players").LocalPlayer:FindFirstChildOfClass("PlayerGui"):FindFirstChild("Mirror")
			).toBeNil()
			local Profile = s.controllers.ProfileController
			local get = Profile.getSetting
			Profile.getSetting = function(key)
				return if key == "graphicsLow" then true else get(key)
			end
			s.controllers.CameraController.setMode("cockpit")
			s.env.advance(s.dt, 20)
			expect(s.glass()).toBe(1)
		end)

		t.it("the key turns the pages and reverse opens the camera", function()
			local s = scene("sentinel")
			expect(s.screen("Radar")).toBeTruthy()
			for _, name in { "Map", "Radio", "Plates", "Radar" } do
				s.controllers.InputController.press("ScreenNext", true)
				s.controllers.InputController.press("ScreenNext", false)
				s.env.advance(s.dt, 4)
				expect(s.screen(name)).toBeTruthy()
			end
			expect(s.screen("Reversing")).toBe(nil)
			s.gear(-1)
			expect(s.screen("Reversing").Camera.RearView).toBeTruthy()
			local guides = 0
			for _, bar in s.screen("Reversing"):GetChildren() do
				if bar.Name == "Guide" and bar.Visible then
					guides += 1
				end
			end
			expect(guides).toBeGreaterOrEqual(7)
			s.gear(1)
			expect(s.screen("Reversing")).toBe(nil)
			expect(s.screen("Radar")).toBeTruthy()
		end)

		t.it("light strips lie inside the car on both sides, in the colours of the dash theme", function()
			local s = scene("sentinel")
			local function strips()
				local list = {}
				for _, part in s.model:GetChildren() do
					if part.Name == "AmbientStrip" then
						table.insert(list, part)
					end
				end
				return list
			end
			local left, right = 0, 0
			local first = strips()
			for _, part in first do
				local at = s.root.CFrame:PointToObjectSpace(part.CFrame.Position)
				expect(math.abs(at.X)).toBeLessThan(s.def.body.width / 2)
				expect(at.Y).toBeBetween(0, 3)
				left += if at.X < 0 then 1 else 0
				right += if at.X > 0 then 1 else 0
			end
			expect(left).toBeGreaterOrEqual(2)
			expect(right).toBeGreaterOrEqual(2)
			expect(#first).toBeLessOrEqual(40)
			local before = first[1].Color
			s.model:SetAttribute("DashTheme", "night")
			s.env.advance(s.dt, 20)
			expect(#strips()).toBe(#first)
			expect(strips()[1].Color == before).toBe(false)
			s.controllers.CameraController.setMode("chase")
			s.env.advance(s.dt, 20)
			expect(#strips()).toBe(0)
		end)

		t.it("makes nothing new while driving", function()
			local s = scene("sentinel")
			local before = #s.model:GetDescendants()
			s.env.advance(s.dt, 60)
			expect(#s.model:GetDescendants()).toBe(before)
			print(string.format("[measure] cockpit view: %d instances in the car", before))
		end)
	end)
end
