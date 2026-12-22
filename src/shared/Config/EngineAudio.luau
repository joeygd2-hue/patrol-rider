--!strict
--[[
	EngineAudio — how each car's engine is played at runtime (owner: audio).

	bank      seven loops made from recordings of real engines, not always
	          the engine they stand for (assets/audio/SOURCES.md):
	          engine_<bank>_<layer>, each at one
	          rpm (Config/AudioManifest `refRpm`): idle, low / mid / high / top
	          (pulling) and off_low / off_high (overrun)
	profile   a bank plus the character of one kind of car: how open its stock
	          exhaust is, shifts, limiter, pops, turbo or supercharger
	vehicles  which profile each car uses, with small differences
	tune      what the garage's exhaust / turbo / engine stages (0..4) do to
	          it: a stock car is civil; every stage is louder and brighter with
	          more overdrive, overrun crackle, launch bangs and limiter shots

	Audio/EngineModel cross-fades the loops by rpm and load and pitches each by
	rpm / refRpm. Every number is something the local session may tune by ear in
	Studio: the comment says which symptom calls for which change.
]]

local EngineAudio = {}

export type Induction = "turbo" | "supercharger"

export type Profile = {
	id: string,
	bank: string, -- engine_<bank>_<layer> in Config/AudioManifest
	tone: number, -- pitch of the bank for this car (1 = as recorded; below = bigger, deeper engine)
	open: number, -- how open the stock exhaust is, 0 (muffled patrol car) .. 1 (straight pipe)
	-- level of each layer group relative to the pulling loops (dB)
	idleDb: number,
	offDb: number,
	-- engine level over the rev range (dB at idle and at the redline)
	loudIdleDb: number,
	loudRedlineDb: number,
	limiterHz: number, -- fuel-cut bounce rate on the limiter
	shiftDrop: number, -- rpm after an upshift / rpm before (gear-ratio step)
	bark: number, -- volume of the exhaust bark when an upshift re-engages (0 = none)
	crackle: number, -- overrun pops per second after a lift at high rpm, stock (0 = none)
	induction: Induction?,
	inductionLevel: number, -- turbo whistle / supercharger whine level (0..1)
}

local function profile(id: string, fields: { [string]: any }): Profile
	local p: Profile = {
		id = id,
		bank = "v6",
		tone = 1,
		open = 0.3,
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

-- Character per profile. "Too polite when stock" -> raise `open`; "no drama
-- on shifts" -> raise `bark`; "pops all the time" -> lower `crackle`; "limiter
-- sounds like a buzz" -> lower `limiterHz`; "idle drowns everything at a
-- standstill" -> lower `idleDb`; "coasting is too loud" -> lower `offDb`;
-- "two cars sound the same" -> change `tone` by a few percent.
EngineAudio.profiles = {
	v6_sedan = profile("v6_sedan", { bank = "v6", open = 0.1, limiterHz = 16, shiftDrop = 0.68 }),
	v6_turbo = profile("v6_turbo", {
		bank = "v6",
		open = 0.35,
		limiterHz = 16,
		shiftDrop = 0.72,
		bark = 0.3,
		crackle = 0.8,
		induction = "turbo",
		inductionLevel = 0.8,
	}),
	i4_compact = profile("i4_compact", {
		bank = "f4",
		tone = 1.06,
		open = 0.15,
		limiterHz = 18,
		shiftDrop = 0.66,
		crackle = 0.3,
	}),
	f4_turbo = profile("f4_turbo", {
		bank = "f4",
		open = 0.5,
		limiterHz = 17,
		shiftDrop = 0.68,
		bark = 0.45,
		crackle = 2,
		induction = "turbo",
		inductionLevel = 1,
	}),
	v8_suv = profile("v8_suv", { bank = "v8", tone = 0.93, open = 0.2, limiterHz = 11, shiftDrop = 0.72, bark = 0.15 }),
	v8_sedan = profile("v8_sedan", {
		bank = "v8",
		open = 0.3,
		limiterHz = 12,
		shiftDrop = 0.7,
		bark = 0.3,
		crackle = 0.6,
	}),
	v8_muscle = profile("v8_muscle", {
		bank = "v8",
		open = 0.55,
		idleDb = -3.5,
		limiterHz = 10,
		bark = 0.55,
		crackle = 3,
		loudRedlineDb = 2,
	}),
	v8_super = profile("v8_super", {
		bank = "v8_blown",
		open = 0.7,
		idleDb = -3,
		limiterHz = 10,
		bark = 0.7,
		crackle = 4,
		induction = "supercharger",
		inductionLevel = 0.9,
		loudRedlineDb = 2.5,
	}),
	v8_turbo = profile("v8_turbo", {
		bank = "v8_turbo",
		open = 0.5,
		limiterHz = 13,
		shiftDrop = 0.75,
		bark = 0.6,
		crackle = 3.5,
		induction = "turbo",
		inductionLevel = 0.6,
		loudRedlineDb = 2,
	}),
	v8_hyper = profile("v8_hyper", {
		bank = "v8_turbo",
		tone = 1.08,
		open = 0.65,
		limiterHz = 18,
		shiftDrop = 0.77,
		bark = 0.6,
		crackle = 4,
		induction = "turbo",
		inductionLevel = 1,
		loudRedlineDb = 2.5,
	}),
	i6_turbo = profile("i6_turbo", {
		bank = "i6",
		open = 0.5,
		limiterHz = 15,
		shiftDrop = 0.74,
		bark = 0.6,
		crackle = 3.5,
		induction = "turbo",
		inductionLevel = 0.7,
		loudRedlineDb = 2,
	}),
	f6_turbo = profile("f6_turbo", {
		bank = "f6",
		open = 0.5,
		limiterHz = 17,
		shiftDrop = 0.76,
		bark = 0.5,
		crackle = 3,
		induction = "turbo",
		inductionLevel = 0.9,
		loudRedlineDb = 2,
	}),
	v10_super = profile("v10_super", {
		bank = "v10",
		open = 0.75,
		limiterHz = 22,
		shiftDrop = 0.76,
		bark = 0.7,
		crackle = 5,
		loudRedlineDb = 2.5,
	}),
	v12_exotic = profile("v12_exotic", {
		bank = "v12",
		open = 0.75,
		limiterHz = 20,
		shiftDrop = 0.75,
		bark = 0.65,
		crackle = 5,
		loudRedlineDb = 2.5,
	}),
	w16_hyper = profile("w16_hyper", {
		bank = "w16",
		open = 0.65,
		limiterHz = 13,
		shiftDrop = 0.78,
		bark = 0.6,
		crackle = 3,
		induction = "turbo",
		inductionLevel = 1,
		loudRedlineDb = 3,
	}),
} :: { [string]: Profile }

EngineAudio.DEFAULT_PROFILE = "v6_sedan"

-- The engine of every car. This table wins over VehicleCatalog `audio` (owned
-- by the vehicle stream) because it also carries the per-car differences; a
-- car missing here uses its catalog value.
EngineAudio.vehicles = {
	-- tier 1, 2
	sentinel = { profile = "v8_sedan", open = 0.2 },
	dart = { profile = "v6_sedan" },
	sentinel_pi = { profile = "v6_sedan", tone = 0.97, open = 0.15 },
	outrider = { profile = "v6_turbo", tone = 0.94, open = 0.15, inductionLevel = 0.5 },
	patrolman = { profile = "v6_sedan", tone = 1.03, open = 0.2 },
	bastion = { profile = "v8_suv" },
	vantage = { profile = "i4_compact", induction = "turbo", inductionLevel = 0.6 },
	-- tier 3
	warden = { profile = "v8_muscle", tone = 0.96 },
	mustero = { profile = "v8_muscle", tone = 1.03 },
	rally_rs = { profile = "f4_turbo" },
	bruiser = { profile = "v6_turbo", tone = 0.9, open = 0.45 },
	outrider_hp = { profile = "v8_muscle", tone = 0.93, open = 0.5 },
	-- tier 4
	stratos = { profile = "i6_turbo" },
	regent = { profile = "v8_turbo" },
	avanti_rs = { profile = "v8_turbo", tone = 0.97, open = 0.55 },
	fury = { profile = "v8_super" },
	ronin = { profile = "v6_turbo", tone = 1.04, open = 0.6, inductionLevel = 1 },
	stingray = { profile = "v8_muscle", tone = 1.06, open = 0.65 },
	-- tier 5
	warden_srx = { profile = "v8_super", tone = 0.97 },
	kestrel = { profile = "f6_turbo" },
	apex = { profile = "v10_super" },
	fury_interceptor = { profile = "v8_super", tone = 1.05, open = 0.75 },
	argent = { profile = "v8_turbo", tone = 1.03, open = 0.65 },
	-- tier 6, 7
	vantor = { profile = "v10_super", tone = 1.03, open = 0.85 },
	colossus = { profile = "v8_turbo", tone = 0.94, open = 0.6 },
	papilio = { profile = "v8_hyper" },
	tempest = { profile = "v12_exotic", open = 0.85 },
	monarch = { profile = "w16_hyper" },
} :: { [string]: { [string]: any } }

-- Layer names in tools/audio/engineloops.py order, with their group.
EngineAudio.LAYERS = { "idle", "low", "mid", "high", "top", "off_low", "off_high" }
EngineAudio.LAYER_KIND = {
	idle = "idle",
	low = "on",
	mid = "on",
	high = "on",
	top = "on",
	off_low = "off",
	off_high = "off",
} :: { [string]: string }

-- Banks to try when a bank is not uploaded yet, nearest engine first.
EngineAudio.FALLBACK = {
	v8 = { "v8_turbo", "v6" },
	v8_blown = { "v8", "v8_turbo", "v6" },
	v8_turbo = { "v8", "v6" },
	w16 = { "v8_turbo", "v8", "v6" },
	i6 = { "v6", "v8" },
	f6 = { "i6", "v6", "v8" },
	f4 = { "v6", "v8" },
	v6 = { "i6", "v8" },
	v10 = { "v12", "i6", "v8" },
	v12 = { "v10", "i6", "v8" },
} :: { [string]: { string } }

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

-- Backfires (recorded, tools/audio/recorded.py). After a lift above
-- CRACKLE_RPM_SHARE of the redline, pops at Tune.crackle per second for
-- Tune.crackleTime seconds; bangs are volleys for launches and the limiter.
EngineAudio.CRACKLE_RPM_SHARE = 0.45
EngineAudio.POP_SOUNDS = { "exhaust_pop_1", "exhaust_pop_2", "exhaust_pop_3" }
EngineAudio.BANG_SOUNDS = { "exhaust_bang_1", "exhaust_bang_2" }
EngineAudio.POP_VOLUME = 0.8 -- "pops too loud" -> lower
EngineAudio.BANG_VOLUME = 1
EngineAudio.BARK_SOUND = "exhaust_pop_2"
EngineAudio.POP_GAP = 0.05 -- seconds between shots at least

-- Launch: throttle floored in first gear from below RPM_SHARE of the rev range
-- plays Tune.launch volleys, FIRST seconds after the pedal, then every GAP.
-- "Bangs at every traffic light" -> raise minThrottle or lower rpmShare.
EngineAudio.LAUNCH = { minThrottle = 0.9, fromThrottle = 0.3, rpmShare = 0.4, first = 0.1, gap = 0.28 }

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

-- What the exhaust does to the recorded loops, from a muffled patrol car
-- (`shut`) to straight pipes (`open`): the low-pass while pulling and coasting,
-- tone (dB; bands split at EQ_SPLIT Hz) and overdrive (AudioDistortion.Level:
-- the rasp). A stock car sits at its profile's `open` share between the two,
-- every exhaust stage moves it on. "Stock cars too loud / bright" -> lower
-- shut.*; "stage 4 harsh or fizzy" -> lower open.drive, then open.highDb.
EngineAudio.EXHAUST = {
	shut = { onHz = 3200, offHz = 1300, lowDb = 0, midDb = -1, highDb = -6, drive = 0.02 },
	open = { onHz = 18000, offHz = 7500, lowDb = 1.5, midDb = 1, highDb = 5, drive = 0.45 },
}
EngineAudio.EQ_SPLIT = { 260, 2200 }

-- Garage stages (model attributes Tune_exhaust / Tune_turbo / Tune_engine,
-- 0..4, written by the server). Per stage: see `tune` below. "Tuning is not
-- worth the money" -> raise levelDb / crackle; "tuned cars drown the radio"
-- -> lower levelDb.
EngineAudio.STAGES = 4
EngineAudio.TUNING = {
	exhaust = { levelDb = 1.3, crackle = 2, popVolume = 0.14, bark = 0.2, crackleTime = 0.2 },
	turbo = { whistle = 0.3, blowoff = 0.2, tauUp = -0.05, fitted = 0.2 }, -- fitted: level per stage on an engine that had none
	engine = { levelDb = 0.4, drive = 0.02, limiterDepth = 0.05, limiterShots = 1.2 },
	stockLevelDb = { shut = -3, open = 1 },
}

-- The muffler and the three tone sliders of the garage (VehicleStyle options
-- muffler, exhaustPop, exhaustThroat, exhaustBass). `open` moves the exhaust
-- that share of the way to straight pipes. "Delete sounds like sport" ->
-- raise delete.open / levelDb; "too much" -> lower crackle first.
EngineAudio.MUFFLER = {
	stock = { open = 0, levelDb = 0, crackle = 0, pop = 0, bark = 0 },
	sport = { open = 0.35, levelDb = 1.5, crackle = 1.5, pop = 0.08, bark = 0.15 },
	delete = { open = 0.8, levelDb = 3.5, crackle = 4, pop = 0.22, bark = 0.35 },
} :: { [string]: { open: number, levelDb: number, crackle: number, pop: number, bark: number } }

-- Remote cars (rpm guessed from replicated speed): throttle guess from the
-- acceleration (studs/s^2).
EngineAudio.REMOTE = { accelOn = 6, decelOff = -6, cruiseThrottle = 0.35, gears = 6 }

export type Stages = { exhaust: number, turbo: number, engine: number }
-- The garage's exhaust voicing: decibels of the three bands.
export type Voicing = { muffler: string, pop: number, throat: number, bass: number }

-- The effect of one car's exhaust and garage stages on its sound.
export type Tune = {
	levelDb: number, -- added to the engine level
	onHz: number, -- low-pass pulling / coasting
	offHz: number,
	lowDb: number, -- tone after the overdrive (drive's own gain taken out)
	midDb: number,
	highDb: number,
	drive: number, -- AudioDistortion.Level, 0..1
	crackle: number, -- pops per second on the overrun
	crackleTime: number, -- seconds of overrun crackle
	popVolume: number,
	bark: number,
	launch: number, -- volleys at a launch
	limiterDepth: number,
	limiterShots: number, -- pops per second on the limiter
	induction: Induction?,
	inductionLevel: number,
	blowoff: number,
	spoolTau: number,
}

local function stageOf(stages: any, name: string): number
	local value = if stages then stages[name] else 0
	return if type(value) == "number" and value == value
		then math.clamp(math.floor(value), 0, EngineAudio.STAGES)
		else 0
end

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

-- Loudness an overdrive adds to a loop at its usual level (dB, estimate for
-- y = (1 + k) x / (1 + k |x|), k = 2 d / (1 - d), at the loops' RMS of 0.16).
function EngineAudio.driveGainDb(drive: number): number
	local k = 2 * drive / math.max(1 - drive, 0.05)
	return 20 * math.log10((1 + k) / (1 + k * 0.16))
end

-- The profile id and profile of a vehicle (VehicleCatalog id and its `audio`
-- field) with the car's own differences applied, its induction and level.
-- Unknown profiles fall back to DEFAULT_PROFILE. Pure.
function EngineAudio.resolve(vehicleId: string?, catalogAudio: string?): (string, Profile, Induction?, number)
	local car = if vehicleId then EngineAudio.vehicles[vehicleId] else nil
	local id = (car and car.profile) or catalogAudio or EngineAudio.DEFAULT_PROFILE
	local p = EngineAudio.profiles[id]
	if not p then
		id = EngineAudio.DEFAULT_PROFILE
		p = EngineAudio.profiles[id]
	end
	if car then
		p = table.clone(p)
		for key, value in car do
			if key ~= "profile" then
				(p :: any)[key] = value
			end
		end
	end
	return id, p, p.induction, p.inductionLevel
end

-- What the garage stages make of a profile. Every stage of the exhaust is
-- louder, brighter and more overdriven than the one before. A turbo stage on an engine
-- without forced induction fits one. The voicing (muffler, tone sliders) comes
-- on top. Pure.
function EngineAudio.tune(p: Profile, stages: { [string]: any }?, voicing: Voicing?): Tune
	local exhaust = stageOf(stages, "exhaust")
	local turbo = stageOf(stages, "turbo")
	local engine = stageOf(stages, "engine")
	local T = EngineAudio.TUNING
	local open = math.clamp(p.open, 0, 1)
	local openness = open + (1 - open) * exhaust / EngineAudio.STAGES
	local muffler = EngineAudio.MUFFLER[if voicing then voicing.muffler else "stock"] or EngineAudio.MUFFLER.stock
	openness += (1 - openness) * muffler.open
	local pop = if voicing then voicing.pop else 0
	local shut, wide = EngineAudio.EXHAUST.shut, EngineAudio.EXHAUST.open
	local drive = math.clamp(lerp(shut.drive, wide.drive, openness ^ 1.4) + T.engine.drive * engine, 0, 0.7)
	-- half of what the overdrive adds in loudness is taken out again, the rest is the point
	local makeup = -0.5 * EngineAudio.driveGainDb(drive)
	local induction = p.induction
	local level = p.inductionLevel
	if induction then
		level *= 1 + T.turbo.whistle * turbo
	elseif turbo > 0 then
		induction = "turbo"
		level = T.turbo.fitted * turbo
	end
	return {
		levelDb = lerp(T.stockLevelDb.shut, T.stockLevelDb.open, open)
			+ T.exhaust.levelDb * exhaust
			+ T.engine.levelDb * engine
			+ muffler.levelDb,
		onHz = shut.onHz * (wide.onHz / shut.onHz) ^ openness,
		offHz = shut.offHz * (wide.offHz / shut.offHz) ^ openness,
		lowDb = lerp(shut.lowDb, wide.lowDb, openness) + makeup + (if voicing then voicing.bass else 0),
		midDb = lerp(shut.midDb, wide.midDb, openness) + makeup + (if voicing then voicing.throat else 0),
		highDb = lerp(shut.highDb, wide.highDb, openness) + makeup + pop,
		drive = drive,
		-- more or fewer pops with the pop slider, never pops on a car that has none
		crackle = (p.crackle + T.exhaust.crackle * exhaust + muffler.crackle) * (1 + pop / 12),
		crackleTime = 0.9 + T.exhaust.crackleTime * exhaust,
		popVolume = (0.55 + T.exhaust.popVolume * exhaust + muffler.pop) * 10 ^ (pop / 20),
		bark = if p.bark > 0
				or exhaust > 0
				or muffler.bark > 0
			then p.bark + T.exhaust.bark * exhaust + muffler.bark
			else 0,
		launch = if exhaust >= 2 then exhaust - 1 else 0,
		limiterDepth = math.clamp(EngineAudio.LIMITER.depth + T.engine.limiterDepth * engine, 0, 1),
		limiterShots = T.engine.limiterShots * math.max(exhaust, engine) * (if exhaust > 0 then 1 else 0),
		induction = induction,
		inductionLevel = level,
		blowoff = 0.5 + T.turbo.blowoff * turbo,
		spoolTau = math.max(EngineAudio.TURBO.tauUp + T.turbo.tauUp * turbo, 0.1),
	}
end

-- The banks to try for a profile, its own first. Pure.
function EngineAudio.banks(p: Profile): { string }
	local list = { p.bank }
	for _, bank in EngineAudio.FALLBACK[p.bank] or {} do
		table.insert(list, bank)
	end
	return list
end

-- Manifest id of a bank's loop.
function EngineAudio.soundId(bank: string, layer: string): string
	return string.format("engine_%s_%s", bank, layer)
end

return EngineAudio
