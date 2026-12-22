--!strict
--[[
	EngineAudio — how each engine profile is played at runtime (owner: audio).

	The loops are made by tools/audio/engines.py: per profile six loops,
	engine_<profile>_<layer>, each recorded at one rpm (Config/AudioManifest
	`refRpm`): idle (no load, with the cam lope), low / mid / high (on
	throttle) and off_low / off_high (overrun). Audio/EngineModel cross-fades
	them by rpm and load, pitches each by rpm / refRpm, and adds shifts, the
	rev limiter, overrun pops and turbo / supercharger layers.

	Every number is something the local session may tune by ear in Studio:
	the comment says which symptom calls for which change.
]]

local EngineAudio = {}

export type Induction = "turbo" | "supercharger"

export type Profile = {
	id: string,
	idleRpm: number, -- the profile's idle (fallback for the idle loop's refRpm)
	-- level of each layer group relative to the on-throttle loops (dB)
	idleDb: number,
	offDb: number,
	-- engine level over the rev range (dB at idle and at the redline)
	loudIdleDb: number,
	loudRedlineDb: number,
	limiterHz: number, -- fuel-cut bounce rate on the limiter
	shiftDrop: number, -- rpm after an upshift / rpm before (gear-ratio step)
	bark: number, -- volume of the exhaust bark when an upshift re-engages (0 = none)
	crackle: number, -- overrun pops per second after a lift at high rpm (0 = none)
	induction: Induction?,
	inductionLevel: number, -- turbo whistle / supercharger whine level (0..1)
}

local function profile(id: string, fields: { [string]: any }): Profile
	local p: Profile = {
		id = id,
		idleRpm = 800,
		idleDb = -5,
		offDb = -6,
		loudIdleDb = -5,
		loudRedlineDb = 1.5,
		limiterHz = 14,
		shiftDrop = 0.7,
		bark = 0,
		crackle = 0,
		induction = nil,
		inductionLevel = 0,
	}
	for key, value in fields do
		(p :: any)[key] = value
	end
	return p
end

-- Character per profile. "Too polite / no drama on shifts" -> raise `bark`;
-- "pops all the time" -> lower `crackle`; "limiter sounds like a buzz" ->
-- lower `limiterHz`; "idle drowns everything at a standstill" -> lower
-- `idleDb`; "coasting is too loud" -> lower `offDb`.
EngineAudio.profiles = {
	i4_compact = profile("i4_compact", { idleRpm = 850, limiterHz = 18, shiftDrop = 0.66, crackle = 0.3 }),
	v6_sedan = profile("v6_sedan", { idleRpm = 800, limiterHz = 16, shiftDrop = 0.68, loudIdleDb = -6 }),
	v6_turbo = profile("v6_turbo", {
		idleRpm = 800,
		limiterHz = 16,
		shiftDrop = 0.72,
		bark = 0.2,
		crackle = 1,
		induction = "turbo",
		inductionLevel = 0.8,
	}),
	v8_suv = profile("v8_suv", { idleRpm = 750, limiterHz = 11, shiftDrop = 0.72, offDb = -7, bark = 0.1 }),
	v8_sedan = profile("v8_sedan", { idleRpm = 800, limiterHz = 12, shiftDrop = 0.7, bark = 0.3, crackle = 1.5 }),
	v8_muscle = profile("v8_muscle", {
		idleRpm = 780,
		idleDb = -3.5,
		limiterHz = 10,
		shiftDrop = 0.7,
		bark = 0.55,
		crackle = 5,
		loudRedlineDb = 2,
	}),
	v10_super = profile("v10_super", {
		idleRpm = 1000,
		limiterHz = 22,
		shiftDrop = 0.76,
		bark = 0.6,
		crackle = 6,
		loudRedlineDb = 2.5,
	}),
	v12_exotic = profile("v12_exotic", { idleRpm = 900, limiterHz = 20, shiftDrop = 0.75, bark = 0.4, crackle = 2.5 }),
	v8_hyper = profile("v8_hyper", {
		idleRpm = 900,
		limiterHz = 18,
		shiftDrop = 0.77,
		bark = 0.5,
		crackle = 4,
		induction = "turbo",
		inductionLevel = 1,
		loudRedlineDb = 2.5,
	}),
} :: { [string]: Profile }

EngineAudio.DEFAULT_PROFILE = "v6_sedan"

-- Per-vehicle choices that differ from VehicleCatalog `audio` (that field is
-- owned by the vehicle stream; these give the SUV, supercar and hypercar their
-- own engines and add forced induction). Suggested follow-up for the lead:
-- move these into VehicleCatalog `audio` and drop the override.
EngineAudio.vehicles = {
	outrider = { profile = "v8_suv" },
	outrider_hp = { profile = "v8_suv", induction = "turbo", inductionLevel = 0.7 },
	warden_srx = { induction = "supercharger", inductionLevel = 0.9 },
	vantor = { profile = "v10_super" },
	apex = { profile = "v8_hyper" },
} :: { [string]: { profile: string?, induction: Induction?, inductionLevel: number? } }

-- Layer names in tools/audio/engines.py order, with their group.
EngineAudio.LAYERS = { "idle", "low", "mid", "high", "off_low", "off_high" }
EngineAudio.LAYER_KIND = {
	idle = "idle",
	low = "on",
	mid = "on",
	high = "on",
	off_low = "off",
	off_high = "off",
} :: { [string]: string }

-- Cross-fades. "Hear two engines at once between bands" -> lower
-- XFADE_OCTAVES; "a step in tone while revving" -> raise it.
EngineAudio.XFADE_OCTAVES = 0.45
-- The idle loop hands over to the low band around idle x CENTER (no load
-- / full load) over IDLE_FADE_OCTAVES. "Idle burble disappears as soon as
-- the car rolls" -> raise IDLE_CENTER_NO_LOAD.
EngineAudio.IDLE_CENTER_NO_LOAD = 1.55
EngineAudio.IDLE_CENTER_FULL_LOAD = 1.2
EngineAudio.IDLE_FADE_OCTAVES = 0.5
-- On/off balance follows load^ON_CURVE: below 1 a part throttle already
-- sounds "on". "Cruising sounds like coasting" -> lower ON_CURVE.
EngineAudio.ON_CURVE = 0.7
-- Pitch limits of a single loop (beyond them it sounds sped-up / slowed-down).
EngineAudio.PITCH_MIN = 0.3
EngineAudio.PITCH_MAX = 3

-- Smoothing (seconds). "Engine lags the rev counter" -> lower RPM_TAU;
-- "pitch jitters" -> raise it.
EngineAudio.RPM_TAU = 0.035
EngineAudio.LOAD_TAU_UP = 0.06
EngineAudio.LOAD_TAU_DOWN = 0.1

-- Gear shifts. During an upshift the sound drops to the overrun loops, dips
-- by CUT_DB and glides to rpm x shiftDrop; when the clutch bites the bark
-- plays and the level bumps by BUMP_DB. Downshifts blip up to rpm / shiftDrop.
-- "Shifts inaudible" -> lower CUT_DB (more negative) or raise BUMP_DB.
EngineAudio.SHIFT = {
	cutDb = -6,
	glideTau = 0.07,
	blipTau = 0.045,
	blipLoad = 0.55,
	blipTime = 0.12,
	bumpDb = 2.5,
	bumpTau = 0.12,
	barkMinThrottle = 0.45,
	minTime = 0.12, -- a shift lasts at least this long in the sound
	maxTime = 0.6, -- and never longer (the drivetrain's shiftTime is ~0.28 s)
	remoteTime = 0.22, -- remote cars (no shift flag): fixed shift length
}

-- Rev limiter: active when rpm >= redline x RPM_SHARE with the throttle down.
-- The local car chops the engine with an AudioTremolo (square, DEPTH).
-- "Limiter not noticeable" -> raise DEPTH; "too harsh" -> lower it.
EngineAudio.LIMITER = { rpmShare = 0.985, minThrottle = 0.6, depth = 0.75, duty = 0.55, square = 0.8 }

-- Overrun crackle: after a lift above CRACKLE_RPM_SHARE of the redline,
-- pops for CRACKLE_TIME seconds at the profile's rate.
EngineAudio.CRACKLE_RPM_SHARE = 0.45
EngineAudio.CRACKLE_TIME = 0.9
EngineAudio.POP_SOUNDS = { "exhaust_pop_1", "exhaust_pop_2", "exhaust_pop_3" }
EngineAudio.POP_VOLUME = 0.8 -- "pops too loud" -> lower
EngineAudio.BARK_SOUND = "exhaust_pop_2"

-- Turbo: boost builds above SPOOL_SHARE of the redline with load, lags by
-- TAU_UP, falls by TAU_DOWN. Whistle pitch PITCH_LOW..PITCH_HIGH with boost.
-- A lift at boost >= BLOWOFF_MIN_BOOST plays the blow-off valve.
-- "No turbo heard" -> raise the profile's inductionLevel.
EngineAudio.TURBO = {
	sound = "turbo_whistle",
	blowoff = "turbo_blowoff",
	spoolShare = 0.3,
	tauUp = 0.55,
	tauDown = 0.18,
	pitchLow = 0.55,
	pitchHigh = 1.2,
	blowoffMinBoost = 0.45,
	blowoffVolume = 0.7,
}
-- Supercharger: whine pitched by rpm / REF_RPM, level grows with rpm and load.
EngineAudio.SUPERCHARGER = { sound = "supercharger_whine", refRpm = 4000 }

-- Local car only: a low-pass on the engine that opens with load (on-throttle
-- bright, overrun muffled). "Coasting too bright" -> lower OFF_HZ.
EngineAudio.LOAD_FILTER = { offHz = 3200, onHz = 16000 }

-- Remote cars (rpm guessed from replicated speed): throttle guess from the
-- acceleration (studs/s^2).
EngineAudio.REMOTE = { accelOn = 6, decelOff = -6, cruiseThrottle = 0.35, gears = 6 }

-- The profile id, profile and induction for a vehicle (VehicleCatalog id and
-- its `audio` field). Unknown profiles fall back to DEFAULT_PROFILE. Pure.
function EngineAudio.resolve(vehicleId: string?, catalogAudio: string?): (string, Profile, Induction?, number)
	local override = if vehicleId then EngineAudio.vehicles[vehicleId] else nil
	local id = (override and override.profile) or catalogAudio or EngineAudio.DEFAULT_PROFILE
	local p = EngineAudio.profiles[id]
	if not p then
		id = EngineAudio.DEFAULT_PROFILE
		p = EngineAudio.profiles[id]
	end
	local induction = p.induction
	local level = p.inductionLevel
	if override and override.induction then
		induction = override.induction
		level = override.inductionLevel or 0.8
	end
	return id, p, induction, level
end

return EngineAudio
