--!strict
--[[
	Tires — one wheel's tyre and wheel-spin model. Pure numbers.

	Model. The tyre carcass is a 2-D spring between the wheel and the road
	(a "relaxation length" brush model). Its deflection d follows

		d' = slipVelocity - (rollingSpeed / relaxation) * d

	so at speed it settles to relaxation × slip (the classic slip-ratio /
	slip-angle behaviour) and at a standstill it is a plain spring anchored
	to the road — real static friction, no creep, no division by a small
	speed. The force rises with normalised deflection rho as 2·rho − rho²,
	reaches the friction ellipse at rho = 1 and is clamped there (combined
	slip), then drops toward `slide` × peak as the contact patch actually
	slides. A viscous term damps the carcass spring at low speed, where the
	relaxation term alone would leave it ringing.

	Wheel spin is solved implicitly against that spring every sub-step, so
	the light, stiffly coupled wheel never limits the step size; the brake
	is a true friction element that can hold the wheel at exactly zero.

	Everything is per unit of vehicle mass: loads and forces are
	accelerations (studs/s²), torques are studs²/s², inertia is studs².
]]

local Tires = {}

local abs = math.abs
local sqrt = math.sqrt
local exp = math.exp
local max = math.max
local min = math.min

-- Damping ratio of the carcass spring at a standstill.
local CARCASS_DAMPING = 0.8
-- Rolling speed (studs/s) below which slip is normalised as if rolling at
-- this speed (keeps the sliding fall-off defined at a standstill).
local MIN_SLIP_SPEED = 3
-- Normalised slip at which the fall-off from peak to sliding grip completes.
local SLIDE_RANGE = 3
-- Share of the peak longitudinal grip the driver aids may always use.
local ASSIST_FLOOR = 0.6

-- Rising part of the force curve: fraction of peak force at normalised
-- deflection rho (0..1).
function Tires.rise(rho: number): number
	if rho >= 1 then
		return 1
	end
	return rho * (2 - rho)
end

-- Fraction of peak grip left when the patch slides at normalised slip rk.
function Tires.tail(rk: number, slide: number): number
	if rk <= 1 then
		return 1
	end
	local x = min(1, (rk - 1) / SLIDE_RANGE)
	return 1 - (1 - slide) * x * x * (3 - 2 * x)
end

--[[
	Advances one wheel by h seconds.

	vLong, vLat   velocity of the body at the contact patch along / across
	              the wheel heading (studs/s)
	omega         wheel speed, rad/s (positive = rolling forward)
	dX, dY        carcass deflection (studs)
	load          normal load (acceleration units)
	staticLoad    the wheel's load at rest
	share         the wheel's share of the vehicle mass (staticLoad / g)
	muX, muY      peak friction coefficients for this step
	invPeakX      1 / peak slip ratio;  invPeakY  1 / tan(peak slip angle)
	slide         sliding / peak grip
	relax         relaxation length (studs)
	radius        tyre radius (studs)
	inertia       wheel + reflected driveline inertia
	drive         drive torque on the wheel (signed)
	brake         brake friction torque available (>= 0)

	Returns fx, fy (force on the body along / across the heading), the new
	omega, dX, dY, the normalised slip (0 = rolling .. >1 = sliding) and the
	longitudinal force the tyre could still take (for ABS / TCS).
]]
function Tires.step(
	h: number,
	vLong: number,
	vLat: number,
	omega: number,
	dX: number,
	dY: number,
	load: number,
	staticLoad: number,
	share: number,
	muX: number,
	muY: number,
	invPeakX: number,
	invPeakY: number,
	slide: number,
	relax: number,
	radius: number,
	inertia: number,
	drive: number,
	brake: number
): (number, number, number, number, number, number, number)
	if load <= 1e-6 then
		-- Airborne: only the driveline and the brake act on the wheel.
		local drive0 = drive + inertia * omega / h
		local omegaAir = 0
		if abs(drive0) > brake then
			local sign = if drive0 > 0 then 1 else -1
			omegaAir = omega + h * (drive - brake * sign) / inertia
			if omegaAir * sign < 0 then
				omegaAir = 0
			end
		end
		local keep = exp(-20 * h)
		return 0, 0, omegaAir, dX * keep, dY * keep, 0, 0
	end

	local rimSpeed = omega * radius
	local rolling = max(abs(rimSpeed), abs(vLong))
	local lambda = rolling / relax
	local x = lambda * h
	local keep, gain -- d(t+h) = keep * d + gain * slipVelocity
	if x < 1e-4 then
		keep = 1 - x
		gain = h * (1 - 0.5 * x)
	else
		keep = exp(-x)
		gain = (1 - keep) / lambda
	end

	local peakX = muX * load
	local peakY = muY * load
	local scaleX = invPeakX / relax -- deflection -> normalised
	local scaleY = invPeakY / relax

	-- Secant stiffness of the carcass at the current deflection.
	local ux0 = dX * scaleX
	local uy0 = dY * scaleY
	local rho0 = sqrt(ux0 * ux0 + uy0 * uy0)
	local secant = if rho0 < 1 then 2 - rho0 else 1
	local kx = peakX * secant * scaleX -- longitudinal secant stiffness (the lateral solve needs none)

	-- Low-speed carcass damping: fades out as the relaxation term (lambda)
	-- takes over, and with the load on the tyre.
	local loadFraction = min(1, load / staticLoad)
	local kx0 = 2 * muX * staticLoad * scaleX
	local ky0 = 2 * muY * staticLoad * scaleY
	local cx = max(0, 2 * CARCASS_DAMPING * sqrt(kx0 * share) - lambda * share) * loadFraction
	local cy = max(0, 2 * CARCASS_DAMPING * sqrt(ky0 * share) - lambda * share) * loadFraction

	-- Lateral deflection does not depend on wheel speed.
	local dYn = keep * dY + gain * vLat
	local uy = dYn * scaleY

	-- Longitudinal capacity left once the lateral demand is served.
	local used = min(1, uy * uy)
	local capacity = peakX * sqrt(max(0.04, 1 - used))
	-- What ABS / TCS may ask for: they keep at least ASSIST_FLOOR of the
	-- peak even at full lateral demand, so the car still slows in a corner.
	local assist = peakX * sqrt(max(ASSIST_FLOOR * ASSIST_FLOOR, 1 - used))

	-- Implicit wheel-speed solve against the carcass spring.
	local stiffness = kx * gain + cx -- d(force)/d(slip velocity)
	local slip0 = vLong - rimSpeed
	local force0 = -(kx * (keep * dX + gain * slip0) + cx * slip0) -- force if omega stays
	local forceLocked = force0 - stiffness * rimSpeed -- force if omega becomes 0
	if forceLocked > capacity then
		forceLocked = capacity
	elseif forceLocked < -capacity then
		forceLocked = -capacity
	end
	local drive0 = drive - radius * forceLocked + inertia * omega / h
	local omegaN = 0
	if abs(drive0) > brake then
		local sign = if drive0 > 0 then 1 else -1
		local net = drive - brake * sign
		local omegaL = omega + h * (net - radius * force0) / (inertia + h * stiffness * radius * radius)
		local forceL = force0 + stiffness * radius * (omegaL - omega)
		if forceL > capacity then
			omegaN = omega + h * (net - radius * capacity) / inertia
		elseif forceL < -capacity then
			omegaN = omega + h * (net + radius * capacity) / inertia
		else
			omegaN = omegaL
		end
		if omegaN * sign < 0 then
			omegaN = 0
		end
	end

	-- Deflection with the solved wheel speed, clamped to the friction ellipse.
	local slipX = vLong - omegaN * radius
	local dXn = keep * dX + gain * slipX
	local ux = dXn * scaleX
	local rho = sqrt(ux * ux + uy * uy)
	if rho > 1 then
		local inv = 1 / rho
		dXn *= inv
		dYn *= inv
		ux *= inv
		uy *= inv
		rho = 1
	end
	local shape = 2 - rho -- rise(rho) / rho

	-- Sliding fall-off from the kinematic slip.
	local reference = max(rolling, MIN_SLIP_SPEED)
	local kx1 = slipX * invPeakX / reference
	local ky1 = vLat * invPeakY / reference
	local rk = sqrt(kx1 * kx1 + ky1 * ky1)
	local grip = Tires.tail(rk, slide)

	local fx = -(peakX * shape * ux * grip) - cx * slipX
	local fy = -(peakY * shape * uy * grip) - cy * vLat
	local ex = fx / peakX
	local ey = fy / peakY
	local usage = sqrt(ex * ex + ey * ey)
	if usage > grip then
		local inv = grip / usage
		fx *= inv
		fy *= inv
	end

	return fx, fy, omegaN, dXn, dYn, rk, assist
end

return Tires
