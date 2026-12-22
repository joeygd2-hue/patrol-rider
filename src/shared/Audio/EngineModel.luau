--!strict
--[[
	EngineModel — what one car's engine sounds like this frame (pure).

	Input: drivetrain rpm, throttle, gear (and the shifting flag for the local
	car). Output: a gain and a pitch for every loop of the bank, plus a master
	level, the limiter state, turbo / supercharger layers and one-shot events
	("bark", "pop", "bang", "blowoff", "blip"). `tune` (EngineAudio.tune) is
	what the exhaust and the garage stages make of it.

	  audio rpm    follows the drivetrain rpm (RPM_TAU); during a shift it
	               glides to rpm x shiftDrop (upshift) or blips to
	               rpm / shiftDrop (downshift) instead of following the
	               drivetrain's free-revving clutch-open rpm
	  load         smoothed throttle; 0 during an upshift cut
	  weights      idle loop around idle rpm (hands over earlier under load);
	               the rest split on/off by load^ON_CURVE, and within each
	               group by rpm (AudioMath.bandWeights)
	  gains        sqrt(weight) x layer-group level (equal power)
	  pitch        audio rpm x profile tone / loop refRpm (clamped)
	  level        rpm curve (idle..redline dB) + tune + shift cut + re-engage
	               bump
	  shots        overrun crackle after a lift, a volley at a launch, shots on
	               the limiter; never closer together than POP_GAP

	State lives in a table per car; `step` reuses its output tables (no
	allocation per frame).
]]

local Shared = script.Parent.Parent
local AudioMath = require(script.Parent.AudioMath)
local EngineAudio = require(Shared.Config.EngineAudio)

local EngineModel = {}

export type Layer = { kind: string, ref: number }

export type Input = {
	rpm: number,
	throttle: number, -- 0..1
	gear: number, -- -1 reverse, 0 neutral, 1..n
	shifting: boolean?, -- nil for remote cars
	idle: number,
	redline: number,
}

export type Mix = {
	gains: { number },
	pitches: { number },
	level: number, -- linear, multiplies every gain
	rpm: number, -- audio rpm
	load: number,
	limiter: boolean,
	limiterHz: number,
	boost: number,
	inductionGain: number,
	inductionPitch: number,
	events: { string },
}

export type State = {
	rpm: number,
	load: number,
	gear: number,
	shiftKind: string, -- "" | "up" | "down"
	shiftTime: number,
	shiftTarget: number,
	bump: number, -- dB, decays
	boost: number,
	lastThrottle: number,
	crackleTime: number,
	shotGap: number, -- seconds until the next shot may sound
	launchShots: number, -- volleys still to come
	launchTime: number, -- seconds until the next one
	random: Random,
	-- scratch
	refs: { [string]: { number } },
	weights: { [string]: { number } },
	mix: Mix,
}

-- A new engine state at idle. `seed` makes pops / timing reproducible (tests).
function EngineModel.new(idleRpm: number, seed: number?): State
	return {
		rpm = idleRpm,
		load = 0,
		gear = 0,
		shiftKind = "",
		shiftTime = 0,
		shiftTarget = idleRpm,
		bump = 0,
		boost = 0,
		lastThrottle = 0,
		crackleTime = 0,
		shotGap = 0,
		launchShots = 0,
		launchTime = 0,
		random = if seed then Random.new(seed) else Random.new(),
		refs = { on = {}, off = {} },
		weights = { on = {}, off = {} },
		mix = {
			gains = {},
			pitches = {},
			level = 1,
			rpm = idleRpm,
			load = 0,
			limiter = false,
			limiterHz = 14,
			boost = 0,
			inductionGain = 0,
			inductionPitch = 1,
			events = {},
		},
	}
end

--[[
	Weights (sum 1) of `layers` at an rpm and load; layer order is the
	caller's. Missing groups hand their share to the others (a profile with no
	idle loop plays the low band at idle; with no overrun loops the on loops
	play off throttle too). Writes into `out`. Pure apart from `state` scratch.
]]
function EngineModel.weights(
	state: State,
	layers: { Layer },
	rpm: number,
	load: number,
	idleRpm: number,
	out: { number }
): { number }
	local onRefs, offRefs = state.refs.on, state.refs.off
	table.clear(onRefs)
	table.clear(offRefs)
	local hasIdle = false
	for _, layer in layers do
		if layer.kind == "on" then
			table.insert(onRefs, layer.ref)
		elseif layer.kind == "off" then
			table.insert(offRefs, layer.ref)
		elseif layer.kind == "idle" then
			hasIdle = true
		end
	end
	local idleW = 0
	if hasIdle then
		local center = idleRpm
			* AudioMath.lerp(EngineAudio.IDLE_CENTER_NO_LOAD, EngineAudio.IDLE_CENTER_FULL_LOAD, math.clamp(load, 0, 1))
		local u = (math.log(math.max(rpm, 1), 2) - math.log(center, 2)) / EngineAudio.IDLE_FADE_OCTAVES
		idleW = 1 - AudioMath.smooth01(u + 0.5)
		if #onRefs == 0 and #offRefs == 0 then
			idleW = 1
		end
	end
	local rest = 1 - idleW
	local onShare = math.clamp(load, 0, 1) ^ EngineAudio.ON_CURVE
	if #offRefs == 0 then
		onShare = 1
	elseif #onRefs == 0 then
		onShare = 0
	end
	local onW = AudioMath.bandWeights(onRefs, rpm, EngineAudio.XFADE_OCTAVES, state.weights.on)
	local offW = AudioMath.bandWeights(offRefs, rpm, EngineAudio.XFADE_OCTAVES, state.weights.off)
	local onIndex, offIndex = 0, 0
	for index, layer in layers do
		if layer.kind == "idle" then
			out[index] = idleW
		elseif layer.kind == "on" then
			onIndex += 1
			out[index] = rest * onShare * onW[onIndex]
		elseif layer.kind == "off" then
			offIndex += 1
			out[index] = rest * (1 - onShare) * offW[offIndex]
		else
			out[index] = 0
		end
	end
	for index = #layers + 1, #out do
		out[index] = nil
	end
	return out
end

local function startShift(state: State, profile: EngineAudio.Profile, kind: string, redline: number)
	state.shiftKind = kind
	state.shiftTime = 0
	if kind == "up" then
		state.shiftTarget = state.rpm * profile.shiftDrop
	else
		state.shiftTarget = math.min(state.rpm / profile.shiftDrop, redline * 0.97)
	end
end

-- A backfire, unless the last one is too recent.
local function shoot(state: State, event: string)
	if state.shotGap <= 0 then
		state.shotGap = EngineAudio.POP_GAP
		table.insert(state.mix.events, event)
	end
end

--[[
	Advances one car's engine by `dt` seconds and returns its mix (the state's
	reused table). `layers` in the caller's order; `induction` nil, "turbo" or
	"supercharger" with `inductionLevel` 0..1. Pure (randomness from the
	state's Random). `tune` nil = the profile as it comes (EngineAudio.tune).
]]
function EngineModel.step(
	state: State,
	profile: EngineAudio.Profile,
	layers: { Layer },
	input: Input,
	dt: number,
	induction: string?,
	inductionLevel: number?,
	tune: EngineAudio.Tune?
): Mix
	local mix = state.mix
	local events = mix.events
	table.clear(events)
	local shift = EngineAudio.SHIFT
	local idle = math.max(input.idle, 300)
	local redline = math.max(input.redline, idle + 500)
	local throttle = math.clamp(input.throttle, 0, 1)
	local bark = if tune then tune.bark else profile.bark
	local crackle = if tune then tune.crackle else profile.crackle
	local crackleTime = if tune then tune.crackleTime else 0.9
	state.shotGap = math.max(0, state.shotGap - dt)

	-- gear changes start a shift in the sound
	local gear = input.gear
	if gear ~= state.gear then
		if state.gear >= 1 and gear > state.gear then
			startShift(state, profile, "up", redline)
		elseif gear >= 1 and gear < state.gear then
			startShift(state, profile, "down", redline)
			table.insert(events, "blip")
		end
		state.gear = gear
	end

	-- audio rpm and load target
	local targetRpm = input.rpm
	local rpmTau = EngineAudio.RPM_TAU
	local targetLoad = throttle
	local levelDb = if tune then tune.levelDb else 0
	if state.shiftKind ~= "" then
		state.shiftTime += dt
		targetRpm = state.shiftTarget
		if state.shiftKind == "up" then
			rpmTau = shift.glideTau
			targetLoad = 0
			levelDb += shift.cutDb
		else
			rpmTau = shift.blipTau
			if state.shiftTime < shift.blipTime then
				targetLoad = math.max(throttle, shift.blipLoad)
			end
		end
		local done
		if input.shifting == nil then
			done = state.shiftTime >= shift.remoteTime
		else
			done = (not input.shifting and state.shiftTime >= shift.minTime) or state.shiftTime >= shift.maxTime
		end
		if done then
			if state.shiftKind == "up" then
				state.bump = shift.bumpDb
				if bark > 0 and throttle >= shift.barkMinThrottle then
					table.insert(events, "bark")
				end
			elseif throttle < 0.1 and crackle > 0 then
				state.crackleTime = crackleTime
			end
			state.shiftKind = ""
		end
	end
	state.rpm += (targetRpm - state.rpm) * AudioMath.approach(rpmTau, dt)
	local loadTau = if targetLoad > state.load then EngineAudio.LOAD_TAU_UP else EngineAudio.LOAD_TAU_DOWN
	state.load += (targetLoad - state.load) * AudioMath.approach(loadTau, dt)
	state.bump *= math.exp(-dt / shift.bumpTau)
	levelDb += state.bump

	-- overrun crackle after a lift at high rpm
	local lifted = state.lastThrottle > 0.5 and throttle < 0.1
	if lifted and state.rpm >= redline * EngineAudio.CRACKLE_RPM_SHARE and crackle > 0 then
		state.crackleTime = crackleTime
	end
	if state.crackleTime > 0 then
		state.crackleTime -= dt
		if throttle >= 0.1 then
			state.crackleTime = 0
		elseif state.random:NextNumber() < crackle * dt then
			shoot(state, "pop")
		end
	end

	-- launch: a volley when the throttle is floored in first gear at low rpm
	local launch = EngineAudio.LAUNCH
	if
		tune
		and tune.launch > 0
		and gear == 1
		and throttle >= launch.minThrottle
		and state.lastThrottle < launch.fromThrottle
		and state.rpm < idle + (redline - idle) * launch.rpmShare
	then
		state.launchShots = tune.launch
		state.launchTime = launch.first
	end
	if state.launchShots > 0 then
		state.launchTime -= dt
		if throttle < 0.5 then
			state.launchShots = 0
		elseif state.launchTime <= 0 then
			state.launchShots -= 1
			state.launchTime = launch.gap * (0.8 + 0.4 * state.random:NextNumber())
			shoot(state, "bang")
		end
	end

	-- forced induction
	local boostTarget = 0
	local rpmShare = math.clamp((state.rpm - idle) / (redline - idle), 0, 1)
	if induction == "turbo" then
		local spool = EngineAudio.TURBO.spoolShare
		boostTarget = math.clamp((rpmShare - spool) / (1 - spool) * 1.6, 0, 1) * state.load
		if lifted and state.boost >= EngineAudio.TURBO.blowoffMinBoost then
			table.insert(events, "blowoff")
			state.boost *= 0.4
		end
	end
	local boostTau = if boostTarget > state.boost
		then (if tune then tune.spoolTau else EngineAudio.TURBO.tauUp)
		else EngineAudio.TURBO.tauDown
	state.boost += (boostTarget - state.boost) * AudioMath.approach(boostTau, dt)
	state.lastThrottle = throttle

	local level = inductionLevel or 0
	if induction == "turbo" then
		mix.inductionGain = level * state.boost ^ 1.5
		mix.inductionPitch = AudioMath.lerp(EngineAudio.TURBO.pitchLow, EngineAudio.TURBO.pitchHigh, state.boost)
			* (0.85 + 0.3 * rpmShare)
	elseif induction == "supercharger" then
		mix.inductionGain = level * (0.3 + 0.7 * state.load) * rpmShare ^ 1.2
		mix.inductionPitch = math.clamp(state.rpm / EngineAudio.SUPERCHARGER.refRpm, 0.1, 4)
	else
		mix.inductionGain = 0
		mix.inductionPitch = 1
	end

	-- layer gains and pitches
	local weights =
		EngineModel.weights(state, layers, state.rpm * profile.tone, state.load, idle * profile.tone, mix.gains)
	local idleGain = AudioMath.dbToGain(profile.idleDb)
	local offGain = AudioMath.dbToGain(profile.offDb)
	for index, layer in layers do
		local w = math.sqrt(math.max(weights[index], 0))
		if layer.kind == "idle" then
			w *= idleGain
		elseif layer.kind == "off" then
			w *= offGain
		end
		mix.gains[index] = w
		mix.pitches[index] =
			math.clamp(state.rpm * profile.tone / math.max(layer.ref, 1), EngineAudio.PITCH_MIN, EngineAudio.PITCH_MAX)
	end
	for index = #layers + 1, #mix.pitches do
		mix.pitches[index] = nil
	end
	levelDb += AudioMath.lerp(profile.loudIdleDb, profile.loudRedlineDb, rpmShare ^ 0.8)
	mix.level = AudioMath.dbToGain(levelDb)
	mix.rpm = state.rpm
	mix.load = state.load
	mix.boost = state.boost
	mix.limiterHz = profile.limiterHz
	mix.limiter = state.shiftKind == ""
		and input.rpm >= redline * EngineAudio.LIMITER.rpmShare
		and throttle >= EngineAudio.LIMITER.minThrottle
	if mix.limiter and tune and state.random:NextNumber() < tune.limiterShots * dt then
		shoot(state, if state.random:NextNumber() < 0.3 then "bang" else "pop")
	end
	return mix
end

--[[
	A remote car's rpm and gear from its speed (studs/s): gears share the
	speed range geometrically; within a gear rpm runs from 45 % to 95 % of the
	redline span. `topSpeed` studs/s. Pure.
]]
function EngineModel.estimateRpm(
	idle: number,
	redline: number,
	topSpeed: number,
	speed: number,
	gears: number
): (number, number)
	local fraction = math.clamp(math.abs(speed) / math.max(topSpeed, 1), 0, 1)
	if fraction < 0.02 then
		return idle, 0
	end
	-- gear g ends at fraction ratio^(gears - g); first gear ends at about 30 %
	local count = math.max(gears, 1)
	local ratio = 0.3 ^ (1 / math.max(count - 1, 1))
	for g = 1, count do
		local top = ratio ^ (count - g)
		if fraction <= top then
			local lower = if g == 1 then 0 else ratio ^ (count - g + 1)
			local within = (fraction - lower) / math.max(top - lower, 1e-6)
			local low = if g == 1 then 0.25 else 0.45
			return idle + (redline - idle) * (low + (0.95 - low) * within), g
		end
	end
	return idle + (redline - idle) * 0.95, count
end

return EngineModel
