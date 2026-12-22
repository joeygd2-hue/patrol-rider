-- The modelled trees (pack kit_trees): one for every plain tree, at the same
-- place and height, clear of the road, leaves only near the camera, and each
-- clone tinted on its own.

return function(t)
	local expect = t.expect
	local Vector3 = require("@lune/roblox").Vector3
	local SHARED = "ReplicatedStorage/Shared/"
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	local cache = nil
	local function world()
		if cache then
			return cache
		end
		local env = t.newEnv({ side = "server" })
		local Decor = env.require(SHARED .. "World/Build/Decor")
		local plan = env.require(SHARED .. "World/WorldData").get().plan
		cache = {
			env = env,
			plan = plan,
			Decor = Decor,
			set = Decor.build(plan),
			W = env.require(SHARED .. "Config/WorldConfig"),
			KIT = env.require(SHARED .. "Config/RoadKitConfig"),
			MeshPack = env.require(SHARED .. "Vehicle/Mesh/MeshPack"),
			pack = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_trees"),
		}
		return cache
	end

	local function names(): { string }
		local KIT = world().KIT
		local found = {}
		for name in KIT.trees.height do
			table.insert(found, name)
		end
		table.sort(found)
		return found
	end

	-- Widest reach from the trunk, lowest and highest point of a piece.
	local function extent(piece: string): (number, number, number)
		local w = world()
		local reach, low, high = 0, math.huge, -math.huge
		for _, v in w.MeshPack.read(w.pack, piece).vertices do
			reach = math.max(reach, Vector3.new(v.X, 0, v.Z).Magnitude)
			low, high = math.min(low, v.Y), math.max(high, v.Y)
		end
		return reach, low, high
	end

	t.it("models every tree at the height the config says, foot in the ground", function()
		local w = world()
		for _, name in names() do
			local reach, low, high = extent(name)
			expect(low).toBeBetween(-1, 0)
			expect(high).toBeNear(w.KIT.trees.height[name], 2.5)
			expect(reach).toBeLessThan(13)
			local leafReach, leafLow, leafHigh = extent(name .. "Leaf")
			expect(leafReach).toBeLessThan(13)
			expect(leafLow).toBeGreaterThan(0) -- no leaves in the grass
			expect(leafHigh).toBeLessThan(w.KIT.trees.height[name] + 3)
		end
	end)

	t.it("puts one modelled tree where each plain one stands", function()
		local w = world()
		local trunks, crowns, leaves = {}, {}, 0
		local isTree = {}
		for _, name in names() do
			isTree["Kit" .. name] = name
		end
		local function at(item): string
			return string.format("%.2f %.2f", item.cframe.Position.X, item.cframe.Position.Z)
		end
		local used, bushes = {}, 0
		for _, cell in w.set.cells do
			for _, item in cell.all do
				local name = isTree[item.kind]
				if item.kind == "TreeTrunk" then
					trunks[at(item)] = true
				elseif name then
					expect(crowns[at(item)]).toBeNil()
					crowns[at(item)] = true
					used[name] = (used[name] or 0) + 1
					expect(item.cframe.Position.Y).toBeNear(0, 1e-6)
					local V = w.W.Vegetation
					expect(item.size.Y * w.KIT.trees.height[name]).toBeBetween(V.height[1], V.height[2] * 1.1)
				elseif isTree[string.gsub(item.kind, "Leaf$", "")] then
					leaves += 1
					expect(item.variant).toBeLessOrEqual(w.KIT.trees.near)
				elseif item.kind == "KitBush" then
					bushes += 1
				end
			end
		end
		local count = 0
		for key in trunks do
			count += 1
			expect(crowns[key]).toBe(true)
		end
		print(string.format("[measure] %d trees, %d with leaves, %d bushes", count, leaves, bushes))
		expect(count).toBeGreaterThan(1000)
		expect(leaves).toBeBetween(count / 3, count - 1)
		for _, name in names() do
			expect(used[name] or 0).toBeGreaterThan(50)
		end
	end)

	t.it("keeps the widest crown off the road", function()
		local w = world()
		local widest = 0
		for _, name in names() do
			local tall = w.W.Vegetation.height[2] * 1.1 / w.KIT.trees.height[name]
			widest = math.max(widest, math.max((extent(name)), (extent(name .. "Leaf"))) * tall * 1.15)
		end
		print(string.format("[measure] widest crown reaches %.1f studs from its trunk", widest))
		expect(widest).toBeLessThan(w.W.Vegetation.clearZone)
	end)

	t.it("shows either the plain or the modelled trees, leaves in the near layer", function()
		local w = world()
		for _, kit in { false, true } do
			w.Decor.choose(w.set, kit)
			expect((w.set.counts.TreeTrunk or 0) > 0).toBe(not kit)
			expect((w.set.counts.Canopy or 0) > 0).toBe(not kit)
			expect((w.set.counts.KitOak or 0) > 0).toBe(kit)
			expect((w.set.counts.KitOakLeaf or 0) > 0).toBe(kit)
		end
		expect(w.Decor.KINDS.KitOak.near == true).toBe(false)
		expect(w.Decor.KINDS.KitOakLeaf.near).toBe(true)
	end)

	t.it("tints each clone and keeps the trees known to the city's dressing", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 901)
		local MeshFactory = env.require(CLIENT .. "CarMesh/MeshFactory")
		local Controller = env.require(CLIENT .. "Controllers/DecorController")
		local Dressing = env.require(CLIENT .. "Controllers/DressingController")
		local CONFIG = env.require(SHARED .. "Config/WorldConfig").Decor
		env.workspace.CurrentCamera.CFrame = env.roblox.CFrame.new(1000, 8, -4769)
		Controller:Init()
		Controller:Start()
		local before = #Dressing.decorTrees()
		local frames = 0
		while not (MeshFactory.get("kit_road") and MeshFactory.get("kit_trees")) and frames < 2400 do
			env.advance(1 / 60)
			frames += 1
		end
		for _ = 1, 40 do
			Controller.update(CONFIG.interval)
		end
		print(string.format("[measure] both kits ready after %d frames", frames))
		local colours, trees = {}, 0
		for _, part in env.workspace.LocalDecor:GetChildren() do
			expect(part.Name).never.toBe("TreeTrunk")
			if part.Name == "KitOak" or part.Name == "KitLime" or part.Name == "KitElm" then
				trees += 1
				colours[part.Color:ToHex()] = true
				expect(part:IsA("MeshPart")).toBe(true)
				expect(part.CanCollide).toBe(false)
			end
		end
		local shades = 0
		for _ in colours do
			shades += 1
		end
		expect(trees).toBeGreaterThan(5)
		expect(shades).toBeGreaterThan(1)
		expect(before).toBeGreaterThan(1000)
		expect(#Dressing.decorTrees()).toBe(before)
		expect(env.errors()).toEqual({})
	end)
end
