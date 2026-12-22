--[[
	VehicleRig — drives the real ChassisSim against RigidBody the way the
	engine would: once per rendered frame it casts the four wheels, calls
	ChassisSim.step and then HOLDS the returned force and torque while the
	body is integrated at 240 Hz until the next frame.

		local VehicleRig = t.load("sim/VehicleRig")
		local rig = VehicleRig.new(env, "sentinel", { fps = 60 })
		rig:run(3, function(input, time) input.throttle = 1 end)
		print(rig:mph(), rig.out.gear)

	Ground: an analytic height field. Default is the plane y = 0; options.ground
	may be { slope = degrees, bank = degrees } (a tilted plane; slope rises
	toward -Z, bank rises toward +X) or { bump = { z, length, height } } (a
	smooth hump across the road). The wheel cast is the exact sphere-vs-plane
	sweep the chassis documents (ChassisTypes.WheelContact), against the
	tangent plane under the wheel.

	This validates the model's mathematics. It is not the Roblox physics
	engine: no collisions, no solver, no network.
]]

local RigidBody = require("./RigidBody")

local VehicleRig = {}
VehicleRig.__index = VehicleRig

local MPH_PER_SPS = 0.28 * 2.2369362921
VehicleRig.MPH_PER_SPS = MPH_PER_SPS
VehicleRig.GRAVITY = 196.2

export type GroundOptions = {
	slope: number?,
	bank: number?,
	bump: { z: number, length: number, height: number }?,
	grip: number?,
}

local function makeGround(options: GroundOptions?): (x: number, z: number) -> (number, number, number, number)
	local slope = math.tan(math.rad(options and options.slope or 0))
	local bank = math.tan(math.rad(options and options.bank or 0))
	local bump = options and options.bump
	return function(x: number, z: number): (number, number, number, number)
		-- height = -slope·z + bank·x (+ bump); normal = normalise(-dh/dx, 1, -dh/dz)
		local height = -slope * z + bank * x
		local dx, dz = bank, -slope
		if bump then
			local u = (z - bump.z) / bump.length
			if u > -0.5 and u < 0.5 then
				height += bump.height * 0.5 * (1 + math.cos(2 * math.pi * u))
				dz += -bump.height * math.pi / bump.length * math.sin(2 * math.pi * u)
			end
		end
		local inv = 1 / math.sqrt(dx * dx + 1 + dz * dz)
		return height, -dx * inv, inv, -dz * inv
	end
end

--[[
	options:
	  fps        rendered frames per second (default 60)
	  ground     see above
	  mass       body mass override (default: chassis volume × 0.7)
	  gravity    default 196.2
	  heading    initial yaw in radians (positive = nose left)
	  drop       extra height above ride height at spawn (studs)
	  manual     manual gearbox
	  abs, tcs, stability, steerAssist   assist overrides (nil = spec default)
	  spec       a ChassisSpec to use instead of the catalog one
	  scene      a RoadScene (tests/sim/RoadScene): boxes with exact shape casts
	             instead of the analytic ground
	  x, z       start position (default 0, 0)
]]
function VehicleRig.new(env: any, vehicleId: string, options: { [string]: any }?)
	local opts = options or {}
	local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local ChassisSim = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSim")
	local def = VehicleCatalog.get(vehicleId)
	assert(def, "unknown vehicle " .. vehicleId)
	local spec = opts.spec or def.chassis
	local geometry = spec.geometry
	local bodySpec = def.body

	local width = bodySpec.width
	local height = bodySpec.height - bodySpec.rideHeight
	local length = bodySpec.length
	local gravity = opts.gravity or VehicleRig.GRAVITY
	local scene = opts.scene
	local ground = makeGround(opts.ground)
	if scene then
		ground = function(x: number, z: number): (number, number, number, number)
			return scene:ground(x, z, opts.above)
		end
	end
	local startX, startZ = opts.x or 0, opts.z or 0

	local body = RigidBody.new({
		width = width,
		height = height,
		length = length,
		mass = opts.mass or width * height * length * 0.7,
		gravity = gravity,
	})
	-- Sit the body on the ground at ride height, aligned with the surface:
	-- up = surface normal, back = the heading's back vector projected on it.
	local groundHeight, nx, ny, nz = ground(startX, startZ)
	local heading = opts.heading or 0
	local bx, by, bz = math.sin(heading), 0, math.cos(heading)
	local along = bx * nx + by * ny + bz * nz
	bx, by, bz = bx - nx * along, by - ny * along, bz - nz * along
	local inv = 1 / math.sqrt(bx * bx + by * by + bz * bz)
	bx, by, bz = bx * inv, by * inv, bz * inv
	-- right = up × back
	local rx, ry, rz = ny * bz - nz * by, nz * bx - nx * bz, nx * by - ny * bx
	body.r00, body.r10, body.r20 = rx, ry, rz
	body.r01, body.r11, body.r21 = nx, ny, nz
	body.r02, body.r12, body.r22 = bx, by, bz
	local rest = geometry.comHeight + (opts.drop or 0)
	body.px, body.py, body.pz = startX + nx * rest, groundHeight + ny * rest, startZ + nz * rest

	local contacts = {}
	for index = 1, 4 do
		contacts[index] = { hit = false, distance = 0, nx = 0, ny = 1, nz = 0, grip = 1 }
	end

	local self = setmetatable({
		env = env,
		def = def,
		spec = spec,
		sim = ChassisSim,
		state = ChassisSim.newState(spec),
		body = body,
		ground = ground,
		scene = scene,
		grip = opts.ground and opts.ground.grip or 1,
		contacts = contacts,
		fps = opts.fps or 60,
		time = 0,
		frames = 0,
		physicsDebt = 0,
		input = {
			throttle = 0,
			brake = 0,
			steer = 0,
			handbrake = false,
			shiftUp = false,
			shiftDown = false,
			boost = false,
			manual = opts.manual == true,
			abs = opts.abs,
			tcs = opts.tcs,
			stability = opts.stability,
			steerAssist = opts.steerAssist,
		},
		out = nil,
		shifts = 0,
		lastGear = 1,
		maxSubsteps = 0,
	}, VehicleRig)
	self.out = self.state.out
	return self
end

-- Sphere casts for the four wheels from the current body pose.
function VehicleRig:cast()
	local body = self.body
	local geometry = self.spec.geometry
	local ground = self.ground
	local castUp, castLength = geometry.castUp, geometry.castLength
	local scene = self.scene
	-- cast direction: body down
	local ux, uy, uz = -body.r01, -body.r11, -body.r21
	for index = 1, 4 do
		local lx, ly, lz = geometry.wheelX[index], geometry.wheelY[index] + castUp, geometry.wheelZ[index]
		local ox = body.px + body.r00 * lx + body.r01 * ly + body.r02 * lz
		local oy = body.py + body.r10 * lx + body.r11 * ly + body.r12 * lz
		local oz = body.pz + body.r20 * lx + body.r21 * ly + body.r22 * lz
		local radius = geometry.radius[index]
		local contact = self.contacts[index]
		contact.hit = false
		if scene then
			local hit, distance, nx, ny, nz =
				scene:cast(ox, oy, oz, ux * castLength, uy * castLength, uz * castLength, radius)
			contact.hit = hit
			contact.distance = distance
			contact.nx, contact.ny, contact.nz = nx, ny, nz
			contact.grip = scene.grip
			continue
		end
		-- two passes: refine the tangent plane at the predicted contact
		local sx, sz = ox, oz
		for _ = 1, 2 do
			local height, nx, ny, nz = ground(sx, sz)
			local approach = nx * ux + ny * uy + nz * uz
			if approach < -1e-3 then
				-- plane through (sx, height, sz) with normal n; sphere centre o + u·s
				local clearance = nx * (ox - sx) + ny * (oy - height) + nz * (oz - sz)
				local s = (radius - clearance) / approach
				if s <= castLength then
					contact.hit = true
					contact.distance = math.max(s, 0)
					contact.nx, contact.ny, contact.nz = nx, ny, nz
					contact.grip = self.grip
					sx = ox + ux * s - nx * radius
					sz = oz + uz * s - nz * radius
				else
					contact.hit = false
					break
				end
			else
				contact.hit = false
				break
			end
		end
	end
end

-- One rendered frame: cast, step the chassis, hold its output while the body
-- integrates at 240 Hz.
function VehicleRig:step()
	local dt = 1 / self.fps
	self:cast()
	local out = self.sim.step(self.spec, self.state, self.input, self.body, self.contacts, dt)
	self.input.shiftUp = false
	self.input.shiftDown = false
	if out.gear ~= self.lastGear then
		self.shifts += 1
		self.lastGear = out.gear
	end
	if out.substeps > self.maxSubsteps then
		self.maxSubsteps = out.substeps
	end
	local fx, fy, fz, tx, ty, tz = out.fx, out.fy, out.fz, out.tx, out.ty, out.tz
	self.physicsDebt += dt
	local body = self.body
	while self.physicsDebt >= RigidBody.STEP - 1e-9 do
		RigidBody.step(body, fx, fy, fz, tx, ty, tz, self.ground)
		self.physicsDebt -= RigidBody.STEP
	end
	self.time += dt
	self.frames += 1
	return out
end

-- Runs for `seconds`; `drive(input, time, rig)` may set inputs before each
-- frame and may return true to stop early. Returns the time actually run.
function VehicleRig:run(seconds: number, drive: ((input: any, time: number, rig: any) -> boolean?)?): number
	local start = self.time
	local frames = math.floor(seconds * self.fps + 0.5)
	for _ = 1, frames do
		if drive and drive(self.input, self.time - start, self) then
			break
		end
		self:step()
	end
	return self.time - start
end

-- Signed speed along the body's forward axis, studs/s.
function VehicleRig:forwardSpeed(): number
	local body = self.body
	return -(body.r02 * body.vx + body.r12 * body.vy + body.r22 * body.vz)
end

function VehicleRig:speed(): number
	local body = self.body
	return math.sqrt(body.vx * body.vx + body.vy * body.vy + body.vz * body.vz)
end

function VehicleRig:mph(): number
	return self:speed() * MPH_PER_SPS
end

-- Heading in radians, positive = nose turned left of -Z.
function VehicleRig:yaw(): number
	local body = self.body
	return math.atan2(body.r02, body.r22)
end

-- Body sideslip angle in radians (velocity direction relative to heading).
function VehicleRig:sideslip(): number
	local body = self.body
	local side = body.r00 * body.vx + body.r10 * body.vy + body.r20 * body.vz
	return math.atan2(side, math.max(math.abs(self:forwardSpeed()), 1e-6))
end

-- Height of the centre of mass above the ground under it, along the normal.
function VehicleRig:rideHeight(): number
	local body = self.body
	local height, _, ny = self.ground(body.px, body.pz)
	return (body.py - height) * ny
end

function VehicleRig:isFinite(): boolean
	local out = self.out
	for _, key in { "fx", "fy", "fz", "tx", "ty", "tz", "rpm", "speed" } do
		local value = out[key]
		if value ~= value or math.abs(value) == math.huge then
			return false
		end
	end
	return RigidBody.isFinite(self.body)
end

-- Places the car at a given forward speed (studs/s) in a suitable gear,
-- wheels rolling, so a scenario does not have to accelerate up to it.
function VehicleRig:setSpeed(speed: number)
	local body = self.body
	body.vx, body.vy, body.vz = -body.r02 * speed, -body.r12 * speed, -body.r22 * speed
	local geometry = self.spec.geometry
	for index = 1, 4 do
		self.state.wheelOmega[index] = speed / geometry.radius[index]
	end
	local d = self.spec.derived
	local gear = 1
	for candidate = 1, d.gearCount do
		gear = candidate
		local rpm = speed / geometry.radius[3] * d.gearTotal[candidate] * 60 / (2 * math.pi)
		if rpm < d.upshift * 0.9 then
			break
		end
	end
	self.state.gear = gear
	self.lastGear = gear
end

-- Yaw rate about the body's up axis, rad/s (positive = turning left).
function VehicleRig:yawRate(): number
	local body = self.body
	return body.r01 * body.wx + body.r11 * body.wy + body.r21 * body.wz
end

-- Lateral acceleration of a car in a steady turn, studs/s² (speed × yaw rate).
function VehicleRig:lateralAccel(): number
	return math.abs(self:speed() * self:yawRate())
end

local function resetInput(input: any)
	input.throttle, input.brake, input.steer, input.handbrake, input.boost = 0, 0, 0, false, false
end

-- Simple speed hold: throttle / brake toward `target` studs/s.
local function holdSpeed(rig: any, input: any, target: number)
	local error = target - rig:forwardSpeed()
	input.throttle = math.clamp(error * 0.25, 0, 1)
	input.brake = math.clamp(-error * 0.08, 0, 1)
end
VehicleRig.holdSpeed = holdSpeed

--[[ Scenarios. Each starts from the rig's current state and returns plain
numbers; times in seconds, distances in studs, speeds in studs/s. ]]

-- Full-throttle launch from rest: seconds to 60 and 100 mph (nil if not reached).
function VehicleRig:launch(maxSeconds: number?): (number?, number?)
	local t60: number?, t100: number?
	resetInput(self.input)
	self:run(maxSeconds or 30, function(input, time, rig)
		input.throttle = 1
		local mph = rig:mph()
		if not t60 and mph >= 60 then
			t60 = time
		end
		if not t100 and mph >= 100 then
			t100 = time
			return true
		end
		return false
	end)
	return t60, t100
end

-- Full throttle for `seconds` from the current state; returns the highest and
-- final forward speed (studs/s).
function VehicleRig:flatOut(seconds: number): (number, number)
	local best = 0
	resetInput(self.input)
	self:run(seconds, function(input, _, rig)
		input.throttle = 1
		best = math.max(best, rig:forwardSpeed())
		return false
	end)
	return best, self:forwardSpeed()
end

-- Full braking from `speed` (studs/s) to a stop: distance (studs) and time.
function VehicleRig:brakeFrom(speed: number): (number, number)
	self:setSpeed(speed)
	resetInput(self.input)
	local x0, z0 = self.body.px, self.body.pz
	local elapsed = self:run(20, function(input, _, rig)
		input.brake = 1
		return rig:forwardSpeed() < 0.5
	end)
	local dx, dz = self.body.px - x0, self.body.pz - z0
	return math.sqrt(dx * dx + dz * dz), elapsed
end

-- Steady full-lock cornering at `speed` (studs/s): average lateral
-- acceleration (studs/s²) over the last second of `seconds`, and the worst
-- body sideslip seen (radians).
function VehicleRig:skidpad(speed: number, seconds: number?): (number, number)
	self:setSpeed(speed)
	resetInput(self.input)
	local total, samples, worstSlip = 0, 0, 0
	local duration = seconds or 5
	self:run(duration, function(input, time, rig)
		holdSpeed(rig, input, speed)
		input.steer = math.min(1, time / 0.6)
		worstSlip = math.max(worstSlip, math.abs(rig:sideslip()))
		if time > duration - 1 then
			total += rig:lateralAccel()
			samples += 1
		end
		return false
	end)
	return total / math.max(samples, 1), worstSlip
end

-- Single lane change of `offset` studs at `speed`: a full sine of steering
-- input. Returns the worst sideslip (radians), the residual yaw rate after
-- settling (rad/s), the heading error at the end (radians) and the sideways
-- offset gained (studs, absolute).
function VehicleRig:laneChange(speed: number, steer: number, period: number): (number, number, number, number)
	self:setSpeed(speed)
	resetInput(self.input)
	local yaw0 = self:yaw()
	local x0, z0 = self.body.px, self.body.pz
	local rx, rz = self.body.r00, self.body.r20
	local worst = 0
	self:run(period + 3, function(input, time, rig)
		holdSpeed(rig, input, speed)
		input.steer = if time < period then steer * math.sin(2 * math.pi * time / period) else 0
		worst = math.max(worst, math.abs(rig:sideslip()))
		return false
	end)
	local heading = self:yaw() - yaw0
	heading = (heading + math.pi) % (2 * math.pi) - math.pi
	local offset = (self.body.px - x0) * rx + (self.body.pz - z0) * rz
	return worst, math.abs(self:yawRate()), math.abs(heading), math.abs(offset)
end

-- Handbrake turn: at `speed`, steer and pull the handbrake for `seconds`.
-- Returns the heading change (radians, absolute) and the peak sideslip.
function VehicleRig:handbrakeTurn(speed: number, seconds: number): (number, number)
	self:setSpeed(speed)
	resetInput(self.input)
	local yaw0 = self:yaw()
	local worst = 0
	self:run(seconds, function(input, _, rig)
		input.steer = -1
		input.handbrake = true
		worst = math.max(worst, math.abs(rig:sideslip()))
		return false
	end)
	local heading = self:yaw() - yaw0
	heading = (heading + math.pi) % (2 * math.pi) - math.pi
	return math.abs(heading), worst
end

return VehicleRig
