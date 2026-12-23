-- Noise walls: on the outer walls of the built-up roads, clear of signs,
-- exits, tunnels, other decks and the start lot; the server's plain strips
-- stand behind the modelled panels.

return function(t)
	local expect = t.expect
	local SHARED = "ReplicatedStorage/Shared/"

	local function load()
		local env = t.newEnv({ side = "server" })
		return env,
			env.require(SHARED .. "World/Map/NoiseWalls"),
			env.require(SHARED .. "World/Map/Layout"),
			env.require(SHARED .. "World/Map/Signs")
	end

	t.it("lines a fair part of the city loop and the bay road, with views between", function()
		local _, NoiseWalls, Layout = load()
		local walls = NoiseWalls.list()
		local length = { inner = 0, outer = 0 }
		for _, wall in walls do
			length[wall.road.name] += wall.to - wall.from
			expect(wall.to - wall.from).toBeBetween(290, 1000)
			for _, other in walls do
				if other ~= wall and other.road == wall.road and other.way == wall.way then
					local gap = math.max(other.from - wall.to, wall.from - other.to)
					expect(gap).toBeGreaterThan(800)
				end
			end
		end
		for name, sum in length do
			local share = sum / (2 * Layout.roads[name].length)
			print(
				string.format("[measure] noise walls on %s: %.0f studs, %.0f %% of both sides", name, sum, share * 100)
			)
			expect(share).toBeBetween(0.08, 0.4)
		end
	end)

	t.it("keeps clear of sign posts, tunnels, ramps and the start lot", function()
		local env, NoiseWalls, Layout, Signs = load()
		local Expressway = env.require(SHARED .. "World/Build/Expressway")
		for _, wall in NoiseWalls.list() do
			for _, sign in Signs.list() do
				if sign.road == wall.road and sign.way == wall.way then
					expect(sign.s < wall.from - 30 or sign.s > wall.to + 30).toBe(true)
				end
			end
			for _, span in Expressway.tunnels(wall.road) do
				expect(wall.to < span[1] - 40 or wall.from > span[2] + 40).toBe(true)
			end
			for s = wall.from, wall.to, 50 do
				local at = Layout.at(wall.road, s, wall.way * Layout.half(wall.road, s))
				expect((at - Layout.lot.centre).Magnitude).toBeGreaterThan(1000)
				for _, aux in wall.road.aux do
					if aux.way == wall.way then
						local a = Layout.station(wall.road, aux.way, aux.u0)
						local b = Layout.station(wall.road, aux.way, aux.u1)
						expect(s < math.min(a, b) or s > math.max(a, b) or math.abs(a - b) > 5000).toBe(true)
					end
				end
			end
		end
	end)

	t.it("hides the server's strips behind the modelled panels", function()
		local env = load()
		local KIT = env.require(SHARED .. "Config/RoadKitConfig")
		local MeshPack = env.require(SHARED .. "Vehicle/Mesh/MeshPack")
		local pack = env.require(SHARED .. "Vehicle/Mesh/PackLibrary").get("kit_highway")
		local mesh = MeshPack.read(pack, "NoiseWall18")
		-- the first surface a driver sees at height y: smallest x there
		local function face(y: number, z: number): number
			local low = math.huge
			for index = 1, #mesh.triangles, 3 do
				local a = mesh.vertices[mesh.triangles[index]]
				local b = mesh.vertices[mesh.triangles[index + 1]]
				local c = mesh.vertices[mesh.triangles[index + 2]]
				local area = (b.Y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (b.Z - a.Z)
				if math.abs(area) > 1e-9 then
					local u = ((y - a.Y) * (c.Z - a.Z) - (c.Y - a.Y) * (z - a.Z)) / area
					local v = ((b.Y - a.Y) * (z - a.Z) - (y - a.Y) * (b.Z - a.Z)) / area
					if u >= -1e-6 and v >= -1e-6 and u + v <= 1 + 1e-6 then
						low = math.min(low, a.X + (b.X - a.X) * u + (c.X - a.X) * v)
					end
				end
			end
			return low
		end
		local N = KIT.noise
		for _, z in { -7.3, 0.9, 6.1 } do
			for y = 0.3, N.low - 0.1, 0.7 do
				expect(face(y, z)).toBeLessThan(0.05 - 0.1 - 0.05)
			end
			-- along the leaning strip, from its lower to its upper end
			for i = -4, 4 do
				local along = i / 4 * N.top.length / 2
				local x = N.top.out + math.sin(N.top.lean) * along - 0.08 / math.cos(N.top.lean)
				local y = N.top.up + math.cos(N.top.lean) * along
				expect(face(y, z)).toBeLessThan(x)
			end
		end
	end)
end
