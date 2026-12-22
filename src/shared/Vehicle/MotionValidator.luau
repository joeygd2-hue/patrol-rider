--!strict
--[[
	MotionValidator — server-side plausibility check of a client-simulated
	vehicle (classic network ownership; research/05 §3.1). Pure numbers.

	The server samples the car at ~10 Hz and feeds pose and velocity here.
	Suspicious samples add points to a leaky bucket; the bucket drains over
	time, so one odd sample (a ram, a kerb launch, a hitch) never trips it,
	while a sustained or blatant cheat does:

	  non-finite pose/velocity            trips at once ("nonfinite")
	  speed over the governed top speed   "overspeed"     (+ margin and slack)
	  horizontal speed gained faster than any engine can  "acceleration"
	  moved farther than its speed explains               "teleport"
	  absurd spin                                         "spin"

	Replication stalls: when packets are late the server sees the car stand
	still at speed, then jump the missed distance (120 studs for 0.3 s at 400
	studs/s). Travel the reported speed explains but the position has not made
	yet is kept as credit, up to CREDIT_SECONDS of the allowed speed, and pays
	for the jump. The average speed over the stall stays bounded.

	After a server-initiated move (spawn, recover, reset) call grace(): the
	next samples only re-anchor the track.
]]

local MotionValidator = {}

local CREDIT_SECONDS = 1 -- longest replication stall whose missed travel is accepted afterwards

export type Config = {
	topSpeed: number, -- governed top speed, studs/s
	speedMargin: number, -- allowed fraction over topSpeed
	speedSlack: number, -- studs/s always allowed on top (downhill, rams)
	maxGain: number, -- horizontal speed gain rate allowed, studs/s²
	teleportSlack: number, -- studs of unexplained travel tolerated per sample
	maxSpin: number, -- rad/s
	capacity: number, -- bucket level that trips
	leak: number, -- points drained per second
}

export type Track = {
	bucket: number,
	time: number?,
	px: number,
	py: number,
	pz: number,
	speed: number, -- horizontal speed at the last sample
	credit: number, -- studs the reported speed explains but the car has not travelled yet
	moved: number, -- studs driven at the last sample: accepted and explained by the reported speed
	graceUntil: number,
	worst: string?, -- reason that added the most points since the last trip
	worstPoints: number,
}

-- Defaults for a vehicle governed at `topSpeed` studs/s.
function MotionValidator.config(topSpeed: number): Config
	return {
		topSpeed = topSpeed,
		speedMargin = 0.15,
		speedSlack = 20,
		maxGain = 260,
		teleportSlack = 25,
		maxSpin = 40,
		capacity = 10,
		leak = 2.5,
	}
end

function MotionValidator.newTrack(): Track
	return {
		bucket = 0,
		time = nil,
		px = 0,
		py = 0,
		pz = 0,
		speed = 0,
		credit = 0,
		moved = 0,
		graceUntil = -math.huge,
		worst = nil,
		worstPoints = 0,
	}
end

-- Ignore scoring until `now + seconds` (server moved the car).
function MotionValidator.grace(track: Track, now: number, seconds: number)
	track.graceUntil = now + seconds
	track.time = nil
	track.credit = 0
end

local function finite(value: number): boolean
	return value == value and value ~= math.huge and value ~= -math.huge
end

local function add(track: Track, points: number, reason: string)
	track.bucket += points
	if points > track.worstPoints then
		track.worstPoints = points
		track.worst = reason
	end
end

--[[
	Scores one sample at time `now` (seconds). Returns the violation reason
	when the bucket trips (the bucket then empties), nil otherwise.
]]
function MotionValidator.check(
	track: Track,
	config: Config,
	now: number,
	px: number,
	py: number,
	pz: number,
	vx: number,
	vy: number,
	vz: number,
	spin: number
): string?
	for _, value in { px, py, pz, vx, vy, vz, spin } do
		if not finite(value) then
			track.bucket = 0
			track.time = nil
			return "nonfinite"
		end
	end
	local speed = math.sqrt(vx * vx + vz * vz)
	local last = track.time
	track.time = now
	local lx, lz = track.px, track.pz
	local lastSpeed = track.speed
	track.px, track.py, track.pz, track.speed = px, py, pz, speed
	track.moved = 0
	if last == nil or now < track.graceUntil then
		return nil
	end
	local dt = now - last
	if dt <= 0 then
		return nil
	end
	track.bucket = math.max(0, track.bucket - config.leak * dt)

	local limit = config.topSpeed * (1 + config.speedMargin) + config.speedSlack
	if speed > limit then
		add(track, if speed > limit * 2 then 10 else 2 + 4 * (speed - limit) / limit, "overspeed")
	end

	if (speed - lastSpeed) / dt > config.maxGain then
		add(track, 2, "acceleration")
	end

	local dx, dz = px - lx, pz - lz
	local travelled = math.sqrt(dx * dx + dz * dz)
	local claimed = math.min(math.max(speed, lastSpeed), limit) * dt
	local explained = math.max(claimed, limit * 0.5 * dt) * 1.5 + config.teleportSlack
	if travelled > explained + track.credit then
		add(track, if travelled > (explained + track.credit) * 4 then 12 else 6, "teleport")
		track.credit = 0
	else
		-- the slack above forgives noise, but it is not mileage
		track.moved = math.min(travelled, claimed + track.credit)
		track.credit = math.clamp(track.credit + claimed - travelled, 0, limit * CREDIT_SECONDS)
	end

	if spin > config.maxSpin then
		add(track, 2, "spin")
	end

	if track.bucket >= config.capacity then
		local reason = track.worst or "motion"
		track.bucket = 0
		track.worst = nil
		track.worstPoints = 0
		return reason
	end
	return nil
end

return MotionValidator
