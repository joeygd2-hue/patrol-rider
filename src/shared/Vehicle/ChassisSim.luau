--!strict
--[[
	ChassisSim — raycast, single-rigid-body vehicle dynamics as a pure step
	function. No Instances, no services, no Roblox datatypes: numbers in,
	numbers out, so the same code runs in the engine, on a server-authority
	binding and in the offline test rig.

		local state = ChassisSim.newState(spec)
		local out = ChassisSim.step(spec, state, input, body, contacts, dt)
		-- hold out.fx..fz (force at the centre of mass) and out.tx..tz
		-- (torque) in world space until the next step

	Frame-rate robustness. The engine integrates the body at 240 Hz but our
	force is refreshed once per rendered frame (20-240 FPS) and held in
	between. A spring or tyre force evaluated at the start of the frame and
	held for 50 ms is unstable long before the model itself is. So the step
	does not return the force "now": it predicts the body through the hold
	period with its own rigid-body integrator, in sub-steps of at most
	1/120 s, re-evaluating suspension, tyres and driveline in each one, and
	returns the time-average of the force and torque. The real body then
	arrives at the end of the frame with the velocity the fine-stepped
	prediction had, whatever the frame rate, and the next frame starts again
	from the real body, so prediction errors never accumulate. Internal
	state (wheel spin, tyre deflection, engine speed) is integrated in the
	same sub-steps.

	Effective centre of gravity. The body's real centre of mass is the
	chassis part's centre (the builder contract). Weight distribution and
	centre-of-gravity height are tuning values, so wheel torques are taken
	about the *effective* centre (derived.cgY / cgZ) while the force acts on
	the real one; statically and in steady cornering this is exactly a car
	with its centre of gravity there.
]]

local ChassisDrift = require(script.Parent.ChassisDrift)
local ChassisSteer = require(script.Parent.ChassisSteer)
local ChassisTypes = require(script.Parent.ChassisTypes)
local Drivetrain = require(script.Parent.Drivetrain)
local Tires = require(script.Parent.Tires)

type ChassisSpec = ChassisTypes.ChassisSpec
type ChassisState = ChassisTypes.ChassisState
type ChassisInput = ChassisTypes.ChassisInput
type BodyState = ChassisTypes.BodyState
type WheelContact = ChassisTypes.WheelContact
type ChassisOutput = ChassisTypes.ChassisOutput

local ChassisSim = {}

local abs = math.abs
local sqrt = math.sqrt
local min = math.min
local max = math.max
local clamp = math.clamp
local atan2 = math.atan2
local sign = math.sign
local sin = math.sin
local cos = math.cos
local ceil = math.ceil

ChassisSim.SUBSTEP_HZ = 120 -- internal prediction rate
ChassisSim.MAX_SUBSTEPS = 8
ChassisSim.MAX_DT = 1 / 15 -- longest hold the prediction covers

local MIN_NORMAL_UP = 0.35 -- surfaces steeper than this (in the body frame) are not ground
local BUMP_RETURN = 0.3 -- share of the bump-stop force left while the wheel moves back down
local MAX_LOAD = 8 -- wheel load cap, multiple of the static load
local HOLD_SPEED = 3 -- studs/s under which the brakes hold a car left alone
local HOLD_BRAKE = 0.5
local ABS_MIN_SPEED = 4 -- studs/s; below it wheels may lock so the car can stop dead
local ABS_TARGET = 0.97 -- fraction of the available grip ABS lets the brakes use
local TCS_TARGET = 1.02 -- fraction of the available grip TCS lets the engine use
local TCS_FLOOR = 0.15
local STABILITY_MIN_SPEED = 25
local STABILITY_BRAKE = 0.35 -- g on the outer front wheel at full intervention
local STABILITY_CUT = 0.7 -- throttle removed at full intervention
local GOVERNOR_BAND = 0.024 -- fraction of top speed over which the governor closes the throttle
local SLIDE_MEMORY = 0.8 -- seconds after the handbrake until the yaw aids are fully back
local YAW_AID_IN_SLIDE = 0.1 -- share of the yaw damping left in a handbrake slide
local YAW_AID_MAX_RATE = 30 -- 1/s, strongest damping (sub-step stability)
local YAW_AID_LIMIT = 0.45 -- strongest yaw torque, share of the grip × half the wheelbase
local REAL_GRAVITY = 9.81 / ChassisTypes.METERS_PER_STUD -- studs/s²
local PRELOAD = 0.004 -- differential preload, g × radius per unit mass

-- Per-wheel scratch (the step is not re-entrant).
local planeHit = { false, false, false, false }
local planeNx = { 0, 0, 0, 0 }
local planeNy = { 0, 0, 0, 0 }
local planeNz = { 0, 0, 0, 0 }
local planeC = { 0, 0, 0, 0 }
local planeGrip = { 1, 1, 1, 1 }
local nbX = { 0, 0, 0, 0 }
local nbY = { 0, 0, 0, 0 }
local nbZ = { 0, 0, 0, 0 }
local comp = { 0, 0, 0, 0 }
local compRate = { 0, 0, 0, 0 }
local load = { 0, 0, 0, 0 }
local steerAngle = { 0, 0, 0, 0 }
local steerSin = { 0, 0, 0, 0 }
local steerCos = { 1, 1, 1, 1 }
local drive = { 0, 0, 0, 0 }
local wheelInertia = { 1, 1, 1, 1 }
local slipOut = { 0, 0, 0, 0 }

-- Fresh state for a vehicle at rest in first gear.
function ChassisSim.newState(spec: ChassisSpec): ChassisState
	local wheels = {}
	for index = 1, 4 do
		wheels[index] = { offset = 0, steer = 0, spin = 0, omega = 0, slip = 0, load = 1, grounded = false }
	end
	local out: ChassisOutput = {
		fx = 0,
		fy = 0,
		fz = 0,
		tx = 0,
		ty = 0,
		tz = 0,
		wheels = wheels,
		speed = 0,
		rpm = spec.engine.idle,
		gear = 1,
		slip = 0,
		grounded = false,
		groundedWheels = 0,
		shifting = false,
		absActive = false,
		tcsActive = false,
		stabilityActive = false,
		drift = 0,
		boost = 1,
		boosting = false,
		substeps = 1,
	}
	return {
		rpm = spec.engine.idle,
		gear = 1,
		shiftTimer = 0,
		shiftCooldown = 0,
		reverseTimer = 0,
		steer = 0,
		boost = 1,
		boosting = false,
		boostLockout = false,
		slide = 0,
		drift = 0,
		spool = 0,
		throttle = 0,
		wheelOmega = { 0, 0, 0, 0 },
		wheelAngle = { 0, 0, 0, 0 },
		deflectX = { 0, 0, 0, 0 },
		deflectY = { 0, 0, 0, 0 },
		capacity = { 0, 0, 0, 0 },
		out = out,
	}
end

-- Advances a vehicle by one rendered frame of `dt` seconds. `contacts` holds
-- the four wheel casts taken at the start of the frame. Returns the output
-- record owned by `state` (valid until the next step). Never yields.
function ChassisSim.step(
	spec: ChassisSpec,
	state: ChassisState,
	input: ChassisInput,
	body: BodyState,
	contacts: { WheelContact },
	dt: number
): ChassisOutput
	local d = spec.derived
	local geometry = spec.geometry
	local out = state.out
	local gravity = body.gravity

	if dt ~= dt or dt <= 0 or body.vx ~= body.vx or body.wx ~= body.wx or body.r00 ~= body.r00 then
		out.fx, out.fy, out.fz, out.tx, out.ty, out.tz = 0, 0, 0, 0, 0, 0
		return out
	end
	local frame = min(dt, ChassisSim.MAX_DT)
	local steps = clamp(ceil(frame * ChassisSim.SUBSTEP_HZ - 1e-4), 1, ChassisSim.MAX_SUBSTEPS)
	local h = frame / steps

	-- Predicted body: rotation (columns = right, up, back), velocity, spin.
	local r00, r01, r02 = body.r00, body.r01, body.r02
	local r10, r11, r12 = body.r10, body.r11, body.r12
	local r20, r21, r22 = body.r20, body.r21, body.r22
	local vx, vy, vz = body.vx, body.vy, body.vz
	local wx, wy, wz = body.wx, body.wy, body.wz
	local dpx, dpy, dpz = 0, 0, 0 -- displacement of the centre of mass since the frame started
	local invIx, invIy, invIz = body.mass / body.inertiaX, body.mass / body.inertiaY, body.mass / body.inertiaZ

	local wheelX: { number }, wheelY: { number }, wheelZ: { number } = geometry.wheelX, geometry.wheelY, geometry.wheelZ
	local radius: { number } = geometry.radius
	local castUp = geometry.castUp
	local share: { number } = d.share
	local cgY: number, cgZ: number = d.cgY, d.cgZ
	local knee: number, blowOff: number = d.damperKnee, d.damperBlowOff

	-- Frame-level driver logic -------------------------------------------
	local forward = -(r02 * vx + r12 * vy + r22 * vz)
	local side = r00 * vx + r10 * vy + r20 * vz
	local yawRate = r01 * wx + r11 * wy + r21 * wz
	local sideFront = side + yawRate * wheelZ[1]
	local sideRear = side + yawRate * wheelZ[3]

	local throttle, brake = Drivetrain.update(d, state, input, forward, radius[3], frame)
	local handbrake = input.handbrake == true
	if throttle < 0.02 and abs(forward) < HOLD_SPEED then
		brake = max(brake, HOLD_BRAKE)
	end
	local absOn = if input.abs == nil then spec.assists.abs else input.abs
	local tcsOn = if input.tcs == nil then spec.assists.tcs else input.tcs
	local stabilityOn = if input.stability == nil then spec.assists.stability else input.stability

	local steerLeft, steerRight = ChassisSteer.update(spec, state, input, forward, sideFront, sideRear, gravity, frame)
	steerAngle[1], steerSin[1], steerCos[1] = steerLeft, sin(steerLeft), cos(steerLeft)
	steerAngle[2], steerSin[2], steerCos[2] = steerRight, sin(steerRight), cos(steerRight)

	-- A slide the driver asked for (handbrake) keeps the yaw aids out of the way.
	state.slide = if handbrake then 1 else max(0, state.slide - frame / SLIDE_MEMORY)

	local stability, stabilityWheel = 0, 0
	if stabilityOn and not handbrake and forward > STABILITY_MIN_SPEED then
		local rearSlip = atan2(sideRear, forward)
		stability = clamp((abs(rearSlip) - d.stabilityStart) / d.stabilityRange, 0, 1) * (1 - state.slide)
		stabilityWheel = if rearSlip > 0 then 2 else 1
		throttle *= 1 - STABILITY_CUT * stability
	end

	-- Traction control off: a slide on the throttle is held. Otherwise a slide
	-- the handbrake started is caught once it is released (ChassisDrift).
	local holding = not tcsOn and input.throttle > 0.15
	local rolling = sqrt(forward * forward + side * side)
	state.drift = ChassisDrift.engage(
		state.drift,
		holding or (not handbrake and (state.slide > 0 or state.drift > 0)),
		atan2(-sideRear, forward),
		rolling,
		frame
	)
	local hold = if tcsOn then 0 else ChassisDrift.hold(input.throttle) * (1 - brake)
	local drift = state.drift

	local yawAid = 0
	if forward > 1 then
		-- natural frequency and damping of the linear bicycle model at this speed
		local lever = invIy * gravity
		local follow = d.steerFollow * ChassisSteer.highway(d, forward)
		local stiffFront: number, stiffRear: number = d.cornerFront * (1 - follow), d.cornerRear
		local armFront, armRear = abs(wheelZ[1] - cgZ), abs(wheelZ[3] - cgZ)
		local natural = lever * (stiffFront * armFront * armFront + stiffRear * armRear * armRear) / forward
			+ gravity * (stiffFront + stiffRear) / forward
		local square = lever * max(stiffRear * armRear - stiffFront * armFront, 0)
			+ lever * gravity * stiffFront * stiffRear * (armFront + armRear) ^ 2 / (forward * forward)
		yawAid = clamp(2 * d.yawDamping * sqrt(square) - natural, 0, YAW_AID_MAX_RATE)
		yawAid *= (1 - (1 - YAW_AID_IN_SLIDE) * state.slide) * (1 - drift)
	end
	local liftScale = max(1, gravity / REAL_GRAVITY)

	local boostGain = 1
	if not input.boost then
		state.boostLockout = false
	end
	if input.boost and not state.boostLockout and state.boost > 0 and throttle > 0.1 and state.gear > 0 then
		state.boosting = true
		state.boost = max(0, state.boost - frame / spec.boost.duration)
		boostGain = 1 + spec.boost.gain
		if state.boost <= 0 then
			-- empty: no more boost until the button is released
			state.boostLockout = true
		end
	else
		state.boosting = false
		state.boost = min(1, state.boost + frame / spec.boost.recharge)
	end

	-- Contact planes: n·x = c, x relative to the centre of mass at frame start.
	for index = 1, 4 do
		local contact = contacts[index]
		local hit = contact.hit and contact.distance == contact.distance
		planeHit[index] = hit
		if hit then
			local nx, ny, nz = contact.nx, contact.ny, contact.nz
			local ox, oy, oz = wheelX[index], wheelY[index] + castUp, wheelZ[index]
			local s = contact.distance
			local cx = r00 * ox + r01 * oy + r02 * oz - r01 * s
			local cy = r10 * ox + r11 * oy + r12 * oz - r11 * s
			local cz = r20 * ox + r21 * oy + r22 * oz - r21 * s
			planeNx[index], planeNy[index], planeNz[index] = nx, ny, nz
			planeC[index] = nx * cx + ny * cy + nz * cz - radius[index]
			planeGrip[index] = contact.grip
		end
	end

	local omega, angle = state.wheelOmega, state.wheelAngle
	local deflectX, deflectY = state.deflectX, state.deflectY
	local capacity: { number } = (state :: any).capacity
	local frontDrive: number = d.frontDrive
	local baseInertia: number = d.wheelInertia
	local limitSpeed = if state.gear < 0 then spec.limits.reverseSpeed else spec.limits.topSpeed
	local clutchHeld = handbrake and frontDrive < 1
	local absActive, tcsActive = false, false
	local sumFx, sumFy, sumFz, sumTx, sumTy, sumTz = 0, 0, 0, 0, 0, 0
	local grounded = 0
	local worstSlip = 0

	for _ = 1, steps do
		local vbx = r00 * vx + r10 * vy + r20 * vz
		local vby = r01 * vx + r11 * vy + r21 * vz
		local vbz = r02 * vx + r12 * vy + r22 * vz
		local wbx = r00 * wx + r10 * wy + r20 * wz
		local wby = r01 * wx + r11 * wy + r21 * wz
		local wbz = r02 * wx + r12 * wy + r22 * wz

		-- Suspension geometry ----------------------------------------------
		grounded = 0
		local meanNx, meanNy, meanNz = 0, 0, 0
		for index = 1, 4 do
			local droop: number = d.travelDroop[index]
			local compression = -droop
			local rate = 0
			local onGround = false
			if planeHit[index] then
				local nx, ny, nz = planeNx[index], planeNy[index], planeNz[index]
				local bx = r00 * nx + r10 * ny + r20 * nz
				local by = r01 * nx + r11 * ny + r21 * nz
				local bz = r02 * nx + r12 * ny + r22 * nz
				if by > MIN_NORMAL_UP then
					local c = planeC[index] - (nx * dpx + ny * dpy + nz * dpz)
					local hx, hz = wheelX[index], wheelZ[index]
					local s = (bx * hx + by * (wheelY[index] + castUp) + bz * hz - c - radius[index]) / by
					local extension = s - castUp
					if extension < droop then
						onGround = true
						compression = min(-extension, d.travelBump[index] * 1.3)
						local hy = wheelY[index] - extension
						local pvx = vbx + (wby * hz - wbz * hy)
						local pvy = vby + (wbz * hx - wbx * hz)
						local pvz = vbz + (wbx * hy - wby * hx)
						rate = -(bx * pvx + by * pvy + bz * pvz) / by
						nbX[index], nbY[index], nbZ[index] = bx, by, bz
						meanNx += bx
						meanNy += by
						meanNz += bz
						grounded += 1
					end
				end
			end
			comp[index] = compression
			compRate[index] = rate
			load[index] = if onGround then 1 else 0
		end

		-- Suspension forces --------------------------------------------------
		for index = 1, 4 do
			if load[index] > 0 then
				local compression = comp[index]
				local droop: number = d.travelDroop[index]
				local staticLoad = share[index] * gravity
				local force = staticLoad + d.kSpring[index] * compression
				local start: number = d.bumpStart[index]
				if compression > start then
					-- a bump stop is a rubber block: it gives back only part of
					-- what it took, or the car bounces like a ball after a crest
					local x = compression - start
					local stop = d.bumpRate[index] * x * x / max(d.travelBump[index] - start, 0.05)
					force += if compRate[index] < 0 then stop * BUMP_RETURN else stop
				end
				local fade = (droop + compression) / (0.25 * droop)
				if fade < 1 then
					force *= max(fade, 0)
				end
				local rate = compRate[index]
				-- blow-off: above the knee speed a damper stops getting stiffer
				if rate > knee then
					rate = knee + (rate - knee) * blowOff
				elseif rate < -knee then
					rate = -knee + (rate + knee) * blowOff
				end
				force += (if rate > 0 then d.cBump[index] else d.cRebound[index]) * rate
				local other = if index % 2 == 1 then index + 1 else index - 1
				force += d.kArb[index] * (compression - comp[other])
				load[index] = clamp(force, 0, staticLoad * MAX_LOAD)
			end
		end

		-- Driveline ------------------------------------------------------------
		local speedNow = abs(vbz)
		local governor = clamp((limitSpeed * (1 + GOVERNOR_BAND / 2) - speedNow) / (limitSpeed * GOVERNOR_BAND), 0, 1)
		local shaft = frontDrive * (omega[1] + omega[2]) * 0.5 + (1 - frontDrive) * (omega[3] + omega[4]) * 0.5
		local clutchOpen = clutchHeld or state.shiftTimer > 0
		local total, rpm, reflected = Drivetrain.engine(d, state, throttle * governor, boostGain, shaft, clutchOpen, h)
		state.rpm = rpm
		if tcsOn then
			-- launch control: the pull the real car gets on the road, more with boost
			local limit: number = d.launchTorque * (1 + 0.5 * (boostGain - 1))
			if abs(total) > limit then
				total = limit * sign(total)
			end
		end
		if state.shiftTimer > 0 then
			state.shiftTimer = max(0, state.shiftTimer - h)
		end
		local inertiaFront = baseInertia + reflected * frontDrive * 0.5
		local inertiaRear = baseInertia + reflected * (1 - frontDrive) * 0.5
		local torqueFront = total * frontDrive
		local torqueRear = total - torqueFront
		local preload = PRELOAD * gravity * radius[3]
		if d.centreLock > 0 then
			local limit = d.centreLock * abs(total) * 0.5 + preload
			local couple = 0.5
				* min(inertiaFront, inertiaRear)
				/ h
				* ((omega[3] + omega[4]) - (omega[1] + omega[2]))
				* 0.5
			couple = clamp(couple, -limit, limit)
			torqueFront += couple
			torqueRear -= couple
		end
		drive[1], drive[2], drive[3], drive[4] =
			torqueFront * 0.5, torqueFront * 0.5, torqueRear * 0.5, torqueRear * 0.5
		if d.diffLock > 0 then
			if frontDrive > 0 then
				local limit = d.diffLock * abs(torqueFront) * 0.5 + preload
				local lock = clamp(0.25 * inertiaFront / h * (omega[2] - omega[1]), -limit, limit)
				drive[1] += lock
				drive[2] -= lock
			end
			if frontDrive < 1 then
				local limit = d.diffLock * abs(torqueRear) * 0.5 + preload
				local lock = clamp(0.25 * inertiaRear / h * (omega[4] - omega[3]), -limit, limit)
				drive[3] += lock
				drive[4] -= lock
			end
		end
		wheelInertia[1], wheelInertia[2], wheelInertia[3], wheelInertia[4] =
			inertiaFront, inertiaFront, inertiaRear, inertiaRear
		if tcsOn and total ~= 0 then
			-- Ideal traction control: never ask a driven tyre for more than it has.
			local scale = 1
			for index = 1, 4 do
				local torque = drive[index]
				if torque * total > 0 then
					local limit = capacity[index] * radius[index] * TCS_TARGET
					if abs(torque) > limit then
						scale = min(scale, limit / abs(torque))
					end
				end
			end
			if scale < 0.999 then
				scale = max(scale, TCS_FLOOR)
				tcsActive = true
				drive[1] *= scale
				drive[2] *= scale
				drive[3] *= scale
				drive[4] *= scale
			end
		end

		-- Tyres ----------------------------------------------------------------
		local fbx, fby, fbz = 0, 0, 0 -- force, body frame
		local tbx, tby, tbz = 0, 0, 0 -- torque about the effective centre of gravity, body frame
		worstSlip = 0
		for index = 1, 4 do
			local wheelRadius = radius[index]
			local normal = load[index]
			local brakeTorque = brake * d.brake[index] * gravity * wheelRadius
			if stability > 0 and index == stabilityWheel then
				brakeTorque += stability * STABILITY_BRAKE * gravity * wheelRadius
			end
			if normal > 0 then
				local bx, by, bz = nbX[index], nbY[index], nbZ[index]
				local hx, hz = wheelX[index], wheelZ[index]
				local hy = wheelY[index] + comp[index]
				-- contact point and its velocity
				local px, py, pz = hx - bx * wheelRadius, hy - by * wheelRadius, hz - bz * wheelRadius
				local pvx = vbx + (wby * pz - wbz * py)
				local pvy = vby + (wbz * px - wbx * pz)
				local pvz = vbz + (wbx * py - wby * px)
				-- wheel heading projected on the road, and the road-plane axis to its right
				local sn, cs = steerSin[index], steerCos[index]
				local along = sn * bx - cs * bz
				local fx, fy, fz = sn - bx * along, -by * along, -cs - bz * along
				local inv = 1 / sqrt(max(fx * fx + fy * fy + fz * fz, 1e-9))
				fx, fy, fz = fx * inv, fy * inv, fz * inv
				local lx, ly, lz = fy * bz - fz * by, fz * bx - fx * bz, fx * by - fy * bx
				local vLong = pvx * fx + pvy * fy + pvz * fz
				local vLat = pvx * lx + pvy * ly + pvz * lz

				local staticLoad = share[index] * gravity
				local sensitivity = clamp(1 - d.loadSens[index] * (normal / staticLoad - 1), 0.6, 1.15)
				local muY = d.mu[index] * planeGrip[index] * sensitivity
				local muX = muY * d.longGrip[index]

				if absOn and abs(vLong) > ABS_MIN_SPEED then
					local limit = capacity[index] * wheelRadius * ABS_TARGET
					if brakeTorque > limit then
						brakeTorque = limit
						absActive = true
					end
				end
				if handbrake and index >= 3 then
					brakeTorque += d.handbrake * gravity * wheelRadius
				end
				brakeTorque += d.rolling * normal * wheelRadius

				local tyreX, tyreY, omegaNew, dX, dY, slip, cap = Tires.step(
					h,
					vLong,
					vLat,
					omega[index],
					deflectX[index],
					deflectY[index],
					normal,
					staticLoad,
					share[index],
					muX,
					muY,
					d.invPeakX[index],
					d.invPeakY[index],
					d.slide[index],
					d.relax[index],
					wheelRadius,
					wheelInertia[index],
					drive[index],
					brakeTorque
				)
				omega[index], deflectX[index], deflectY[index], capacity[index] = omegaNew, dX, dY, cap
				slipOut[index] = slip
				if slip > worstSlip then
					worstSlip = slip
				end

				local wfx = bx * normal + fx * tyreX + lx * tyreY
				local wfy = by * normal + fy * tyreX + ly * tyreY
				local wfz = bz * normal + fz * tyreX + lz * tyreY
				fbx += wfx
				fby += wfy
				fbz += wfz
				local ay, az = py - cgY, pz - cgZ
				tbx += ay * wfz - az * wfy
				tby += az * wfx - px * wfz
				tbz += px * wfy - ay * wfx
			else
				if handbrake and index >= 3 then
					brakeTorque += d.handbrake * gravity * wheelRadius
				end
				local _, _, omegaNew, dX, dY = Tires.step(
					h,
					0,
					0,
					omega[index],
					deflectX[index],
					deflectY[index],
					0,
					1,
					1,
					1,
					1,
					1,
					1,
					1,
					1,
					wheelRadius,
					wheelInertia[index],
					drive[index],
					brakeTorque
				)
				omega[index], deflectX[index], deflectY[index], capacity[index] = omegaNew, dX, dY, 0
				slipOut[index] = 0
			end
			angle[index] += omega[index] * h
		end

		-- Aerodynamics and grade gravity ---------------------------------------
		local speed = sqrt(vbx * vbx + vby * vby + vbz * vbz)
		local dragK: number = d.kDrag * speed
		fbx -= dragK * vbx
		fby -= dragK * vby
		fbz -= dragK * vbz
		-- downforce keeps its real share of the car's weight in the world's gravity
		local lift: number = d.kLift * liftScale * vbz * vbz
		if lift > 0 then
			fby -= lift
			local arm = d.liftFront * wheelZ[1] + (1 - d.liftFront) * wheelZ[3] - cgZ
			tbx += arm * lift
		end
		local gradeCancel = 1 - spec.gradeGravity / gravity
		if grounded > 0 and gradeCancel > 0 then
			local inv = 1 / sqrt(max(meanNx * meanNx + meanNy * meanNy + meanNz * meanNz, 1e-9))
			local nx, ny, nz = meanNx * inv, meanNy * inv, meanNz * inv
			-- gravity in the body frame is -g × the world-up row of the rotation
			local gx, gy, gz = -gravity * r10, -gravity * r11, -gravity * r12
			local along = gx * nx + gy * ny + gz * nz
			-- Roblox gravity is 5.6 real g; along the road only gradeGravity
			-- of it is kept, so grades climb and roll like real ones while
			-- loads, jumps and landings keep the world's gravity.
			local k = gradeCancel * grounded * 0.25
			fbx -= k * (gx - nx * along)
			fby -= k * (gy - ny * along)
			fbz -= k * (gz - nz * along)
		end

		-- Yaw damping ------------------------------------------------------------
		-- Tyre damping of the yaw oscillation falls with 1/speed. The aid adds
		-- what is missing to `yawDamping` critical, on the slip rate (path
		-- curvature minus yaw rate): it never fights a steady turn.
		if yawAid > 0 and grounded >= 2 and vbz < -1 then
			local pathRate = (fbx - gravity * r10) / vbz -- turning right = negative
			local limit = YAW_AID_LIMIT * d.frontGrip * gravity * geometry.wheelbase * 0.5 * grounded * 0.25
			tby += clamp(yawAid * (pathRate - wby) / invIy, -limit, limit)
		end

		if drift > 0 and grounded >= 2 then
			local torque, keepX, keepZ = ChassisDrift.aid(
				drift * grounded * 0.25,
				input.steer,
				hold,
				vbx,
				vbz,
				wby,
				fbx,
				fbz,
				d.frontGrip * gravity,
				geometry.wheelbase * 0.5,
				1 / invIy
			)
			tby += torque
			fbx += keepX
			fbz += keepZ
		end

		-- To world space; accumulate; integrate the predicted body --------------
		local fwx = r00 * fbx + r01 * fby + r02 * fbz
		local fwy = r10 * fbx + r11 * fby + r12 * fbz
		local fwz = r20 * fbx + r21 * fby + r22 * fbz
		local twx = r00 * tbx + r01 * tby + r02 * tbz
		local twy = r10 * tbx + r11 * tby + r12 * tbz
		local twz = r20 * tbx + r21 * tby + r22 * tbz
		sumFx += fwx
		sumFy += fwy
		sumFz += fwz
		sumTx += twx
		sumTy += twy
		sumTz += twz

		vx += fwx * h
		vy += (fwy - gravity) * h
		vz += fwz * h
		local ax, ay, az = tbx * invIx, tby * invIy, tbz * invIz
		wx += (r00 * ax + r01 * ay + r02 * az) * h
		wy += (r10 * ax + r11 * ay + r12 * az) * h
		wz += (r20 * ax + r21 * ay + r22 * az) * h
		dpx += vx * h
		dpy += vy * h
		dpz += vz * h
		-- R += h · (w × column)
		local hx, hy, hz = wx * h, wy * h, wz * h
		r00, r10, r20 = r00 + (hy * r20 - hz * r10), r10 + (hz * r00 - hx * r20), r20 + (hx * r10 - hy * r00)
		r01, r11, r21 = r01 + (hy * r21 - hz * r11), r11 + (hz * r01 - hx * r21), r21 + (hx * r11 - hy * r01)
		r02, r12, r22 = r02 + (hy * r22 - hz * r12), r12 + (hz * r02 - hx * r22), r22 + (hx * r12 - hy * r02)
	end

	-- Outputs ----------------------------------------------------------------
	local scale = body.mass / steps
	out.fx, out.fy, out.fz = sumFx * scale, sumFy * scale, sumFz * scale
	out.tx, out.ty, out.tz = sumTx * scale, sumTy * scale, sumTz * scale
	local wheels = out.wheels
	for index = 1, 4 do
		local wheel = wheels[index]
		wheel.offset = -comp[index]
		wheel.steer = if index <= 2 then steerAngle[index] else 0
		wheel.spin = angle[index]
		wheel.omega = omega[index]
		wheel.slip = clamp((slipOut[index] - 0.8) / 2.2, 0, 1)
		wheel.load = load[index] / (share[index] * gravity)
		wheel.grounded = load[index] > 0
	end
	state.throttle = throttle
	out.speed = forward
	out.rpm = state.rpm
	out.gear = state.gear
	out.slip = clamp((worstSlip - 0.8) / 2.2, 0, 1)
	out.grounded = grounded >= 2
	out.groundedWheels = grounded
	out.shifting = state.shiftTimer > 0
	out.absActive = absActive
	out.tcsActive = tcsActive
	out.stabilityActive = stability > 0
	out.drift = drift
	out.boost = state.boost
	out.boosting = state.boosting
	out.substeps = steps
	return out
end

return ChassisSim
