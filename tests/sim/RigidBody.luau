--[[
	RigidBody — a minimal rigid-body integrator for the offline vehicle rig.

	It stands in for the Roblox physics engine in exactly one respect: it
	advances a single free body at 240 Hz under a force and torque that the
	caller holds constant between its own (slower) updates. Semi-implicit
	Euler, box inertia tensor, gyroscopic term included, rotation kept
	orthonormal. No collisions other than an optional solver contact that
	stops the hull corners from sinking into the ground (and records that it
	happened, so a test can assert the suspension never bottomed on the hull).

	The body record uses the field names of ChassisTypes.BodyState, so it is
	passed to ChassisSim.step unchanged. Plain numbers only.
]]

local RigidBody = {}

RigidBody.STEP = 1 / 240

-- A box of `width` (X) × `height` (Y) × `length` (Z) and uniform density,
-- centre of mass at (x, y, z), axes aligned with the world.
function RigidBody.new(options: {
	width: number,
	height: number,
	length: number,
	mass: number,
	gravity: number,
	x: number?,
	y: number?,
	z: number?,
	restitution: number?,
})
	local m = options.mass
	local w, hgt, l = options.width, options.height, options.length
	return {
		px = options.x or 0,
		py = options.y or 0,
		pz = options.z or 0,
		r00 = 1,
		r01 = 0,
		r02 = 0,
		r10 = 0,
		r11 = 1,
		r12 = 0,
		r20 = 0,
		r21 = 0,
		r22 = 1,
		vx = 0,
		vy = 0,
		vz = 0,
		wx = 0,
		wy = 0,
		wz = 0,
		mass = m,
		gravity = options.gravity,
		inertiaX = m / 12 * (hgt * hgt + l * l), -- pitch
		inertiaY = m / 12 * (w * w + l * l), -- yaw
		inertiaZ = m / 12 * (w * w + hgt * hgt), -- roll
		halfX = w / 2,
		halfY = hgt / 2,
		halfZ = l / 2,
		hullContacts = 0,
		restitution = options.restitution or 0, -- of the hull on the road
	}
end

-- Rotates the body about the world Y axis by `yaw` radians (positive turns
-- the nose to the left) and about its own X axis by `pitch`.
function RigidBody.setOrientation(body: any, yaw: number, pitch: number?, roll: number?)
	local cy, sy = math.cos(yaw), math.sin(yaw)
	local cp, sp = math.cos(pitch or 0), math.sin(pitch or 0)
	local cr, sr = math.cos(roll or 0), math.sin(roll or 0)
	-- R = Ry(yaw) * Rx(pitch) * Rz(roll)
	local a00, a01, a02 = cy, sy * sp, sy * cp
	local a10, a11, a12 = 0, cp, -sp
	local a20, a21, a22 = -sy, cy * sp, cy * cp
	body.r00, body.r01, body.r02 = a00 * cr + a01 * sr, -a00 * sr + a01 * cr, a02
	body.r10, body.r11, body.r12 = a10 * cr + a11 * sr, -a10 * sr + a11 * cr, a12
	body.r20, body.r21, body.r22 = a20 * cr + a21 * sr, -a20 * sr + a21 * cr, a22
end

local function orthonormalise(body: any)
	-- Gram-Schmidt on the columns: up, then right, then back = right × up.
	local ux, uy, uz = body.r01, body.r11, body.r21
	local inv = 1 / math.sqrt(ux * ux + uy * uy + uz * uz)
	ux, uy, uz = ux * inv, uy * inv, uz * inv
	local rx, ry, rz = body.r00, body.r10, body.r20
	local dot = rx * ux + ry * uy + rz * uz
	rx, ry, rz = rx - ux * dot, ry - uy * dot, rz - uz * dot
	inv = 1 / math.sqrt(rx * rx + ry * ry + rz * rz)
	rx, ry, rz = rx * inv, ry * inv, rz * inv
	body.r00, body.r10, body.r20 = rx, ry, rz
	body.r01, body.r11, body.r21 = ux, uy, uz
	body.r02, body.r12, body.r22 = ry * uz - rz * uy, rz * ux - rx * uz, rx * uy - ry * ux
end

-- One 240 Hz step under a world-space force at the centre of mass and a
-- world-space torque about it. `ground(x, z)` (optional) returns the ground
-- height and unit normal for the hull penalty contact.
function RigidBody.step(
	body: any,
	fx: number,
	fy: number,
	fz: number,
	tx: number,
	ty: number,
	tz: number,
	ground: ((x: number, z: number) -> (number, number, number, number))?
)
	local h = RigidBody.STEP
	local m = body.mass
	local r00, r01, r02 = body.r00, body.r01, body.r02
	local r10, r11, r12 = body.r10, body.r11, body.r12
	local r20, r21, r22 = body.r20, body.r21, body.r22

	if ground then
		-- Solver contact on the eight hull corners, like the engine's: each
		-- corner that is under the ground and closing gets the impulse that
		-- stops it (times 1 + restitution when it hits hard), then a slow push
		-- out of the ground. No friction.
		local ixx, iyy, izz = m / body.inertiaX, m / body.inertiaY, m / body.inertiaZ
		local bounce = body.restitution
		for sx = -1, 1, 2 do
			for sy = -1, 1, 2 do
				for sz = -1, 1, 2 do
					local lx, ly, lz = sx * body.halfX, sy * body.halfY, sz * body.halfZ
					local ox = r00 * lx + r01 * ly + r02 * lz
					local oy = r10 * lx + r11 * ly + r12 * lz
					local oz = r20 * lx + r21 * ly + r22 * lz
					local height, nx, ny, nz = ground(body.px + ox, body.pz + oz)
					local depth = (height - (body.py + oy)) * ny
					if depth > 0 then
						body.hullContacts += 1
						local closing = -(
							(body.vx + body.wy * oz - body.wz * oy) * nx
							+ (body.vy + body.wz * ox - body.wx * oz) * ny
							+ (body.vz + body.wx * oy - body.wy * ox) * nz
						)
						local target = math.min(depth * 10, 4) -- push-out speed
						if closing > 4 then
							target = math.max(target, bounce * closing)
						end
						local change = closing + target
						if change > 0 then
							local cx, cy, cz = oy * nz - oz * ny, oz * nx - ox * nz, ox * ny - oy * nx
							local bx = r00 * cx + r10 * cy + r20 * cz
							local by = r01 * cx + r11 * cy + r21 * cz
							local bz = r02 * cx + r12 * cy + r22 * cz
							local ax, ay, az = bx * ixx, by * iyy, bz * izz
							local push = change / (1 + bx * ax + by * ay + bz * az)
							body.vx += nx * push
							body.vy += ny * push
							body.vz += nz * push
							body.wx += (r00 * ax + r01 * ay + r02 * az) * push
							body.wy += (r10 * ax + r11 * ay + r12 * az) * push
							body.wz += (r20 * ax + r21 * ay + r22 * az) * push
						end
					end
				end
			end
		end
	end

	-- Linear
	body.vx += fx / m * h
	body.vy += (fy / m - body.gravity) * h
	body.vz += fz / m * h

	-- Angular, in the body frame: I·w' = torque − w × (I·w)
	local wx, wy, wz = body.wx, body.wy, body.wz
	local lwx = r00 * wx + r10 * wy + r20 * wz
	local lwy = r01 * wx + r11 * wy + r21 * wz
	local lwz = r02 * wx + r12 * wy + r22 * wz
	local ltx = r00 * tx + r10 * ty + r20 * tz
	local lty = r01 * tx + r11 * ty + r21 * tz
	local ltz = r02 * tx + r12 * ty + r22 * tz
	local ix, iy, iz = body.inertiaX, body.inertiaY, body.inertiaZ
	lwx += (ltx - (lwy * iz * lwz - lwz * iy * lwy)) / ix * h
	lwy += (lty - (lwz * ix * lwx - lwx * iz * lwz)) / iy * h
	lwz += (ltz - (lwx * iy * lwy - lwy * ix * lwx)) / iz * h
	wx = r00 * lwx + r01 * lwy + r02 * lwz
	wy = r10 * lwx + r11 * lwy + r12 * lwz
	wz = r20 * lwx + r21 * lwy + r22 * lwz
	body.wx, body.wy, body.wz = wx, wy, wz

	-- Pose
	body.px += body.vx * h
	body.py += body.vy * h
	body.pz += body.vz * h
	local hx, hy, hz = wx * h, wy * h, wz * h
	body.r00, body.r10, body.r20 = r00 + (hy * r20 - hz * r10), r10 + (hz * r00 - hx * r20), r20 + (hx * r10 - hy * r00)
	body.r01, body.r11, body.r21 = r01 + (hy * r21 - hz * r11), r11 + (hz * r01 - hx * r21), r21 + (hx * r11 - hy * r01)
	body.r02, body.r12, body.r22 = r02 + (hy * r22 - hz * r12), r12 + (hz * r02 - hx * r22), r22 + (hx * r12 - hy * r02)
	orthonormalise(body)
end

-- True when every kinematic value is a finite number.
function RigidBody.isFinite(body: any): boolean
	for _, key in
		{
			"px",
			"py",
			"pz",
			"vx",
			"vy",
			"vz",
			"wx",
			"wy",
			"wz",
			"r00",
			"r01",
			"r02",
			"r10",
			"r11",
			"r12",
			"r20",
			"r21",
			"r22",
		}
	do
		local value = body[key]
		if value ~= value or value == math.huge or value == -math.huge then
			return false
		end
	end
	return true
end

return RigidBody
