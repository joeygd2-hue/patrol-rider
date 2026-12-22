--[[
	RoadScene — a collision world of oriented boxes for the vehicle rig, with
	exact shape casts, so the offline car drives over real part seams instead
	of a smooth formula.

		local scene = RoadScene.slabs({ { length = 200, step = 0.05 }, ... })
		local scene = RoadScene.fromParts(listOfBaseParts)   -- the game's own road parts
		local hit, distance, nx, ny, nz = scene:cast(ox, oy, oz, dx, dy, dz, radius)

	The cast copies the documented Roblox behaviour (research/05 pitfall 21,
	§2.3): the sphere travels along `d` (length = range), the distance is how
	far it moved, the normal is the contact normal (at a part's edge that is
	the direction from the edge to the sphere centre, NOT the face normal) and
	parts that already overlap the start sphere are ignored. radius 0 = ray.

	Boxes only (every road part of the game is a box). Plain numbers.
]]

local RoadScene = {}
RoadScene.__index = RoadScene

local CELL = 128

local function newScene()
	return setmetatable({ boxes = {}, cells = {}, grip = 1 }, RoadScene)
end

-- Adds a box: centre, rotation columns (right, up, back) and half sizes.
function RoadScene:addBox(c: { number }, r: { number }, half: { number }, name: string?)
	local box = {
		cx = c[1],
		cy = c[2],
		cz = c[3],
		-- r00, r01, r02, r10, ... (CFrame:GetComponents order)
		r00 = r[1],
		r01 = r[2],
		r02 = r[3],
		r10 = r[4],
		r11 = r[5],
		r12 = r[6],
		r20 = r[7],
		r21 = r[8],
		r22 = r[9],
		hx = half[1],
		hy = half[2],
		hz = half[3],
		name = name,
	}
	table.insert(self.boxes, box)
	local ex = math.abs(box.r00) * box.hx + math.abs(box.r01) * box.hy + math.abs(box.r02) * box.hz + 4
	local ez = math.abs(box.r20) * box.hx + math.abs(box.r21) * box.hy + math.abs(box.r22) * box.hz + 4
	for ix = math.floor((box.cx - ex) / CELL), math.floor((box.cx + ex) / CELL) do
		for iz = math.floor((box.cz - ez) / CELL), math.floor((box.cz + ez) / CELL) do
			local key = ix * 100000 + iz
			local cell = self.cells[key]
			if not cell then
				cell = {}
				self.cells[key] = cell
			end
			table.insert(cell, box)
		end
	end
end

-- Distance the sphere travels before touching `box` (nil = miss) and the
-- contact normal, by sphere tracing the rounded box (exact to 1e-6).
local function castBox(box, ox, oy, oz, ux, uy, uz, range, radius)
	local px, py, pz = ox - box.cx, oy - box.cy, oz - box.cz
	local lx = box.r00 * px + box.r10 * py + box.r20 * pz
	local ly = box.r01 * px + box.r11 * py + box.r21 * pz
	local lz = box.r02 * px + box.r12 * py + box.r22 * pz
	local vx = box.r00 * ux + box.r10 * uy + box.r20 * uz
	local vy = box.r01 * ux + box.r11 * uy + box.r21 * uz
	local vz = box.r02 * ux + box.r12 * uy + box.r22 * uz
	local hx, hy, hz = box.hx, box.hy, box.hz
	local t = 0
	for step = 1, 200 do
		local x, y, z = lx + vx * t, ly + vy * t, lz + vz * t
		local qx, qy, qz = x - math.clamp(x, -hx, hx), y - math.clamp(y, -hy, hy), z - math.clamp(z, -hz, hz)
		local d = math.sqrt(qx * qx + qy * qy + qz * qz)
		local gap = d - radius
		if step == 1 and gap <= 0 then
			return nil -- overlaps the start: shape casts ignore it
		end
		if gap < 1e-6 then
			local nx, ny, nz
			if d > 1e-9 then
				nx, ny, nz = qx / d, qy / d, qz / d
			else
				-- a ray (radius 0) touching a face: the face it entered through
				local ax, ay, az = math.abs(x) - hx, math.abs(y) - hy, math.abs(z) - hz
				nx, ny, nz = 0, 0, 0
				if ay >= ax and ay >= az then
					ny = if y > 0 then 1 else -1
				elseif ax >= az then
					nx = if x > 0 then 1 else -1
				else
					nz = if z > 0 then 1 else -1
				end
			end
			return t,
				box.r00 * nx + box.r01 * ny + box.r02 * nz,
				box.r10 * nx + box.r11 * ny + box.r12 * nz,
				box.r20 * nx + box.r21 * ny + box.r22 * nz
		end
		t += math.max(gap, 1e-7)
		if t > range then
			return nil
		end
	end
	return nil
end

-- First box the sphere (radius 0 = ray) touches along d. Returns
-- hit, distance, nx, ny, nz.
function RoadScene:cast(ox, oy, oz, dx, dy, dz, radius): (boolean, number, number, number, number)
	local range = math.sqrt(dx * dx + dy * dy + dz * dz)
	local ux, uy, uz = dx / range, dy / range, dz / range
	local best, bnx, bny, bnz = math.huge, 0, 1, 0
	local cell = self.cells[math.floor(ox / CELL) * 100000 + math.floor(oz / CELL)]
	if cell then
		for _, box in cell do
			local t, nx, ny, nz = castBox(box, ox, oy, oz, ux, uy, uz, range, radius)
			if t and t < best then
				best, bnx, bny, bnz = t, nx :: number, ny :: number, nz :: number
			end
		end
	end
	return best < math.huge, best, bnx, bny, bnz
end

-- Height of the road surface under (x, z) and its face normal (for the hull
-- contact and the spawn pose).
function RoadScene:ground(x: number, z: number, from: number?): (number, number, number, number)
	local top = from or 200
	local hit, distance, nx, ny, nz = self:cast(x, top, z, 0, -400, 0, 0)
	if not hit then
		return -1e4, 0, 1, 0
	end
	return top - distance, nx, ny, nz
end

--[[
	A straight road along -Z made of flat slabs, as the world builder lays
	them. `pieces` = { { length, step?, slope?, width?, bank? } }: `step` lifts
	(or drops) the slab relative to the end of the previous one, `slope` is
	rise/run of its surface toward -Z, `bank` rise/run toward +X.
	`extend` (studs) lengthens every slab at both ends along its own slope,
	like Roads.extend. The first slab starts 60 studs behind the origin.
]]
function RoadScene.slabs(pieces: { any }, extend: number?)
	local scene = newScene()
	local reach = extend or 0
	local z, y = 60, 0
	for _, piece in pieces do
		y += piece.step or 0
		local slope = piece.slope or 0
		local bank = piece.bank or 0
		local rise = slope * piece.length
		local inv = 1 / math.sqrt(1 + slope * slope)
		-- along = travel direction (0, slope, -1) normalised; back = -along
		local bx, by, bz = 0, -slope * inv, inv
		-- right: +X tilted by the bank, made orthogonal to back
		local rx, ry, rz = 1, bank, 0
		local dot = rx * bx + ry * by + rz * bz
		rx, ry, rz = rx - dot * bx, ry - dot * by, rz - dot * bz
		local rl = 1 / math.sqrt(rx * rx + ry * ry + rz * rz)
		rx, ry, rz = rx * rl, ry * rl, rz * rl
		-- up = back × right
		local ux, uy, uz = by * rz - bz * ry, bz * rx - bx * rz, bx * ry - by * rx
		local length = piece.length / inv + 2 * reach
		local thickness = 1.2
		local mx, my, mz = 0, y + rise / 2, z - piece.length / 2
		scene:addBox(
			{ mx - ux * thickness / 2, my - uy * thickness / 2, mz - uz * thickness / 2 },
			{ rx, ux, bx, ry, uy, by, rz, uz, bz },
			{ (piece.width or 400) / 2, thickness / 2, length / 2 },
			"slab"
		)
		z -= piece.length
		y += rise
	end
	return scene
end

-- The scene of a list of BaseParts (only CanCollide ones).
function RoadScene.fromParts(parts: { any })
	local scene = newScene()
	for _, part in parts do
		if part.CanCollide then
			local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = part.CFrame:GetComponents()
			local size = part.Size
			scene:addBox(
				{ x, y, z },
				{ r00, r01, r02, r10, r11, r12, r20, r21, r22 },
				{ size.X / 2, size.Y / 2, size.Z / 2 },
				part.Name
			)
		end
	end
	return scene
end

return RoadScene
