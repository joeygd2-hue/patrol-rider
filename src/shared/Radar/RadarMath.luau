--!strict
--[[
	RadarMath — pure traffic-radar maths shared by RadarController (display)
	and RadarService (authoritative verification).

	  * Beam: a corridor along the patrol car's axis (forward for the front
	    antenna, backward for the rear), `halfWidth` wide at the antenna and
	    widening by tan(spread), out to `range` studs.
	  * Eligible targets move (≥ MinTargetSpeed) roughly parallel to the beam
	    (cross traffic between 45° and 135° is ignored).
	  * Speed: the radar measures the closing speed along the line of sight
	    and corrects it by the patrol car's own speed along that line
	    (moving mode), giving the target's ground speed along the beam — with
	    the small cosine error of a real unit.
	  * TARGET = nearest eligible car in the beam; FAST = the fastest other
	    car faster than it. Auto-lock picks FAST, else TARGET, once it is at
	    least `threshold` over its lane limit; manual lock picks FAST, else
	    TARGET. A lock persists LockHold seconds after the car leaves the
	    beam.
]]

local RadarConfig = require(script.Parent.Parent.Config.RadarConfig)
local Types = require(script.Parent.Parent.Types)

type Contact = Types.RadarContact

local RadarMath = {}

local function antennaSpec(antenna: string): RadarConfig.Antenna
	return if antenna == "rear" then RadarConfig.Antennas.rear else RadarConfig.Antennas.front
end

export type Target = {
	id: number,
	position: Vector3,
	velocity: Vector3,
	speedLimit: number,
}

export type Tolerance = { rangeFactor: number?, widthPadding: number? }

export type Lock = {
	contact: Contact,
	lockedAt: number,
	lastSeen: number,
}

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

-- Unit beam axis of an antenna ("front" / "rear") for a patrol pose.
function RadarMath.axis(patrol: CFrame, antenna: string): Vector3
	local look = flat(patrol.LookVector)
	if look.Magnitude < 1e-6 then
		look = Vector3.new(0, 0, -1)
	end
	look = look.Unit
	return if antenna == "rear" then -look else look
end

-- Is `position` inside the antenna's beam? Returns inside, range (studs
-- from the antenna) and the signed lateral offset from the axis.
function RadarMath.inBeam(
	patrol: CFrame,
	antenna: string,
	position: Vector3,
	tolerance: Tolerance?
): (boolean, number, number)
	local spec = antennaSpec(antenna)
	local axis = RadarMath.axis(patrol, antenna)
	local offset = position - patrol.Position
	if math.abs(offset.Y) > RadarConfig.MaxVerticalGap then
		return false, math.huge, 0
	end
	local horizontal = flat(offset)
	local along = horizontal:Dot(axis)
	local right = Vector3.new(-axis.Z, 0, axis.X)
	local lateral = horizontal:Dot(right)
	local range = horizontal.Magnitude
	local rangeFactor = (tolerance and tolerance.rangeFactor) or 1
	local widthPadding = (tolerance and tolerance.widthPadding) or 0
	if along <= 0 or along > spec.range * rangeFactor then
		return false, range, lateral
	end
	local halfWidth = spec.halfWidth + along * math.tan(spec.spread) + widthPadding
	return math.abs(lateral) <= halfWidth, range, lateral
end

-- A radar contact for one target, or nil when it is outside the beam or not
-- eligible. `patrolVelocity` is the patrol car's ground velocity.
function RadarMath.measure(
	patrol: CFrame,
	patrolVelocity: Vector3,
	antenna: string,
	target: Target,
	tolerance: Tolerance?
): Contact?
	local inside, range = RadarMath.inBeam(patrol, antenna, target.position, tolerance)
	if not inside then
		return nil
	end
	local targetVelocity = flat(target.velocity)
	local groundSpeed = targetVelocity.Magnitude
	if groundSpeed < RadarConfig.MinTargetSpeed then
		return nil
	end
	local axis = RadarMath.axis(patrol, antenna)
	if math.abs(targetVelocity:Dot(axis)) / groundSpeed < RadarConfig.ParallelCos then
		return nil -- cross traffic
	end
	local los = flat(target.position - patrol.Position)
	local losUnit = if los.Magnitude > 1e-6 then los.Unit else axis
	-- closing speed seen by the antenna, then the moving-mode correction
	local closing = -(targetVelocity - flat(patrolVelocity)):Dot(losUnit)
	local patrolAlong = flat(patrolVelocity):Dot(losUnit)
	local speed = math.abs(patrolAlong - closing)
	local spec = antennaSpec(antenna)
	local strength = math.clamp(1 - range / spec.range, 0, 1) ^ RadarConfig.StrengthExponent
	return {
		carId = target.id,
		speed = speed,
		range = range,
		direction = if closing > 0 then "approaching" else "receding",
		strength = strength,
		overLimit = speed - target.speedLimit,
	}
end

-- Scans `targets[1..count]`. Returns TARGET (nearest) and FAST (fastest
-- other car faster than TARGET), either may be nil.
function RadarMath.scan(
	patrol: CFrame,
	patrolVelocity: Vector3,
	antenna: string,
	targets: { Target },
	count: number?
): (Contact?, Contact?)
	local nearest: Contact? = nil
	local fastest: Contact? = nil
	local secondFastest: Contact? = nil
	for index = 1, count or #targets do
		local contact = RadarMath.measure(patrol, patrolVelocity, antenna, targets[index])
		if contact then
			if not nearest or contact.range < nearest.range then
				nearest = contact
			end
			if not fastest or contact.speed > fastest.speed then
				secondFastest = fastest
				fastest = contact
			elseif not secondFastest or contact.speed > secondFastest.speed then
				secondFastest = contact
			end
		end
	end
	if not nearest then
		return nil, nil
	end
	local fast = if fastest and fastest.carId ~= nearest.carId then fastest else secondFastest
	if fast and fast.speed <= nearest.speed then
		fast = nil
	end
	return nearest, fast
end

-- Manual lock choice: FAST when showing, else TARGET.
function RadarMath.manualChoice(target: Contact?, fast: Contact?): Contact?
	return fast or target
end

-- Auto-lock choice: FAST, else TARGET, when at least `threshold` studs/s
-- over its lane limit; nil otherwise.
function RadarMath.autoLockChoice(target: Contact?, fast: Contact?, threshold: number): Contact?
	if fast and fast.overLimit >= threshold then
		return fast
	end
	if target and target.overLimit >= threshold then
		return target
	end
	return nil
end

-- Starts a lock on `contact` at time `now`.
function RadarMath.newLock(contact: Contact, now: number): Lock
	return { contact = contact, lockedAt = now, lastSeen = now }
end

-- Updates a lock with this scan's reading of the locked car (`seen`, nil
-- when it is not in the beam). Returns false once the lock must clear.
function RadarMath.updateLock(lock: Lock, seen: Contact?, now: number, hold: number?): boolean
	if seen and seen.carId == lock.contact.carId then
		lock.contact = seen
		lock.lastSeen = now
		return true
	end
	return now - lock.lastSeen <= (hold or RadarConfig.LockHold)
end

return RadarMath
