--!strict
--[[
	ChassisProbe — turns shape casts into the four wheel contacts ChassisSim
	steps on. Pure numbers; the caller supplies the cast (the engine's
	Spherecast in VehicleController, exact boxes in the offline rig).

	Why two casts per wheel. A contact is a plane that ChassisSim holds for a
	whole rendered frame. At 200 mph a frame at 60 FPS is 5.3 studs of road, so
	the plane must describe the road the wheel is about to cross, not the one
	point under it now. A sphere cast that lands on the edge of a road slab
	reports the edge-to-centre direction as its normal: a 0.05-stud lip gives a
	17 degree "slope", which at 300 studs/s reads as an 87 studs/s compression
	and threw the car off the road (docs/reports/vehicle-dynamics.md, 2026-12-22).

	So the raw normal is not used for the slope. The probe casts at the wheel
	and again where the wheel will be LOOK_AHEAD later, and takes the plane
	through both tyre positions (the chord): a lip becomes the height it really
	is, a crest or a sag becomes its average slope. The sideways tilt comes from
	the two wheels of the axle for the same reason.

	Casts travel along the body's down axis. The first cast reaches farther than
	the suspension can droop, so a wheel in the air lands inside a frame instead
	of being found below the road at the next one.
]]

local ChassisTypes = require(script.Parent.ChassisTypes)

type ChassisSpec = ChassisTypes.ChassisSpec
type BodyState = ChassisTypes.BodyState
type WheelContact = ChassisTypes.WheelContact

-- cast(ox, oy, oz, dx, dy, dz, radius) -> hit, distance travelled, normal, surface grip
export type Cast = (
	number,
	number,
	number,
	number,
	number,
	number,
	number
) -> (boolean, number, number, number, number, number)

local ChassisProbe = {}

local sqrt = math.sqrt
local max = math.max
local clamp = math.clamp

ChassisProbe.LOOK_AHEAD = 1 / 60 -- seconds of road the contact plane covers at least
ChassisProbe.MIN_CHORD = 1 -- studs; the plane never covers less than this (tyre footprint)
ChassisProbe.EXTRA_REACH = 1.2 -- studs of cast beyond full droop
ChassisProbe.MAX_SLOPE = 0.6 -- steepest rise or fall of the chord relative to the body

-- Per-wheel scratch (not re-entrant).
local startX, startY, startZ = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
local centreX, centreY, centreZ = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
local rawX, rawY, rawZ = { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 }
local here = { false, false, false, false }

-- Fills the four `contacts` for a frame of `dt` seconds. `body` is the pose and
-- motion at the start of the frame. Two casts per wheel. Never yields.
function ChassisProbe.update(
	spec: ChassisSpec,
	body: BodyState,
	contacts: { WheelContact },
	dt: number,
	cast: Cast
)
	local geometry = spec.geometry
	local r00, r01, r02 = body.r00, body.r01, body.r02
	local r10, r11, r12 = body.r10, body.r11, body.r12
	local r20, r21, r22 = body.r20, body.r21, body.r22
	local vx, vy, vz = body.vx, body.vy, body.vz
	local wx, wy, wz = body.wx, body.wy, body.wz
	local ux, uy, uz = -r01, -r11, -r21 -- cast direction
	local sinking = max(0, vx * ux + vy * uy + vz * uz) * dt
	local reach = geometry.castLength + ChassisProbe.EXTRA_REACH + sinking
	local dx, dy, dz = ux * reach, uy * reach, uz * reach

	for index = 1, 4 do
		local lx, ly, lz = geometry.wheelX[index], geometry.wheelY[index] + geometry.castUp, geometry.wheelZ[index]
		local rx = r00 * lx + r01 * ly + r02 * lz
		local ry = r10 * lx + r11 * ly + r12 * lz
		local rz = r20 * lx + r21 * ly + r22 * lz
		local ox, oy, oz = body.px + rx, body.py + ry, body.pz + rz
		startX[index], startY[index], startZ[index] = ox, oy, oz
		local contact = contacts[index]
		local hit, distance, nx, ny, nz, grip = cast(ox, oy, oz, dx, dy, dz, geometry.radius[index])
		here[index] = hit and distance == distance and distance <= reach
		if here[index] then
			contact.distance = distance
			contact.grip = grip
			centreX[index], centreY[index], centreZ[index] = ox + ux * distance, oy + uy * distance, oz + uz * distance
			rawX[index], rawY[index], rawZ[index] = nx, ny, nz
		end
	end

	for index = 1, 4 do
		local contact = contacts[index]
		local lx, ly, lz = geometry.wheelX[index], geometry.wheelY[index], geometry.wheelZ[index]
		local rx = r00 * lx + r01 * ly + r02 * lz
		local ry = r10 * lx + r11 * ly + r12 * lz
		local rz = r20 * lx + r21 * ly + r22 * lz
		-- travel of the wheel over the look-ahead, in the body's floor plane
		local time = max(dt, ChassisProbe.LOOK_AHEAD)
		local mx = (vx + wy * rz - wz * ry) * time
		local my = (vy + wz * rx - wx * rz) * time
		local mz = (vz + wx * ry - wy * rx) * time
		local sink = mx * ux + my * uy + mz * uz
		mx, my, mz = mx - ux * sink, my - uy * sink, mz - uz * sink
		local span = sqrt(mx * mx + my * my + mz * mz)
		if span < ChassisProbe.MIN_CHORD then
			if span > 0.05 then
				local scale = ChassisProbe.MIN_CHORD / span
				mx, my, mz = mx * scale, my * scale, mz * scale
			else
				mx, my, mz = -r02 * ChassisProbe.MIN_CHORD, -r12 * ChassisProbe.MIN_CHORD, -r22 * ChassisProbe.MIN_CHORD
			end
			span = ChassisProbe.MIN_CHORD
		end
		local ox, oy, oz = startX[index] + mx, startY[index] + my, startZ[index] + mz
		local ahead, distance, nx, ny, nz, grip = cast(ox, oy, oz, dx, dy, dz, geometry.radius[index])
		ahead = ahead and distance == distance and distance <= reach

		if not here[index] and not ahead then
			contact.hit = false
			continue
		end
		contact.hit = true
		if not here[index] then
			-- in the air now, on the road ahead: carry that road back under the wheel
			local along = ux * nx + uy * ny + uz * nz
			if along > -0.35 then
				contact.hit = false
				continue
			end
			contact.distance = distance + (mx * nx + my * ny + mz * nz) / along
			contact.grip = grip
			contact.nx, contact.ny, contact.nz = nx, ny, nz
			continue
		end

		-- chord between the two tyre positions
		local drop
		if ahead then
			drop = distance - contact.distance
		else
			-- nothing within reach ahead: keep the slope of the face under the wheel
			local along = ux * rawX[index] + uy * rawY[index] + uz * rawZ[index]
			drop = if along < -0.35
				then -(mx * rawX[index] + my * rawY[index] + mz * rawZ[index]) / along
				else 0
		end
		drop = clamp(drop, -ChassisProbe.MAX_SLOPE * span, ChassisProbe.MAX_SLOPE * span)
		local ex, ey, ez = mx + ux * drop, my + uy * drop, mz + uz * drop

		-- sideways axis: across the axle, or the tilt of the face under a lone wheel
		local ax, ay, az
		local other = if index % 2 == 1 then index + 1 else index - 1
		if here[other] then
			local sign = if index % 2 == 1 then 1 else -1
			ax = (centreX[other] - centreX[index]) * sign
			ay = (centreY[other] - centreY[index]) * sign
			az = (centreZ[other] - centreZ[index]) * sign
		else
			local along = r00 * rawX[index] + r10 * rawY[index] + r20 * rawZ[index]
			ax, ay, az = r00 - rawX[index] * along, r10 - rawY[index] * along, r20 - rawZ[index] * along
		end

		-- the travel may point sideways or backwards (a slide): use its part
		-- across the axle so the plane is well defined, and its slope with it
		local aa = ax * ax + ay * ay + az * az
		local ea = (ex * ax + ey * ay + ez * az) / max(aa, 1e-9)
		local fx, fy, fz = ex - ax * ea, ey - ay * ea, ez - az * ea
		local ff = fx * fx + fy * fy + fz * fz
		if ff < 0.04 * (ex * ex + ey * ey + ez * ez) then
			-- sliding straight along the axle: only the sideways tilt is known
			fx, fy, fz = -r02, -r12, -r22
		end
		-- up = right × travel (flipped when the car moves backwards)
		local px, py, pz = ay * fz - az * fy, az * fx - ax * fz, ax * fy - ay * fx
		local length = sqrt(px * px + py * py + pz * pz)
		if length < 1e-9 then
			px, py, pz, length = -ux, -uy, -uz, 1
		end
		if px * ux + py * uy + pz * uz > 0 then
			length = -length
		end
		contact.nx, contact.ny, contact.nz = px / length, py / length, pz / length
	end
end

return ChassisProbe
