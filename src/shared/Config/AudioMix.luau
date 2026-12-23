--!strict
--[[
	AudioMix — the mixer's settings (owner: audio). AudioController builds
	this graph under SoundService on every client:

	  engine ─> cabin ─────────────────────┐            ┌─> reverb send ─> AudioReverb ─┐
	  effects  siren  3D listener ─> cabin ┴─> world ───┴───────────────────────────────┴─> master
	  radio  ui  music  ambient ──────────────────────────────────────────────────────> master
	  master ─> glue compressor ─> limiter ─> AudioDeviceOutput

	A bus's gain = user volume setting x LEVEL_DB x every active duck.
	3D sounds (other cars, sirens) play on AudioEmitters heard by our own
	AudioListener on the camera (AudioInteractionGroup INTERACTION_GROUP), so
	they pass the same world bus, reverb and limiter as everything else.

	Every number is for the local session to tune by ear in Studio: the
	comment names the symptom and which way to move the value.
]]

local AudioMix = {}

AudioMix.BUSES = { "master", "engine", "effects", "siren", "radio", "ambient", "music", "ui" }
-- Buses that pass through the world bus (reverb zones apply to them).
AudioMix.WORLD_BUSES = { engine = true, effects = true, siren = true } :: { [string]: boolean }

-- Mix level of each bus in dB (on top of the user's volume setting).
--   master   overall loudness against other games; the glue compressor and
--            limiter keep peaks safe. "Whole game quieter than other games"
--            -> raise; "pumping / squashed at full throttle" -> lower.
--   engine   the player's own engine is the loudest sound while driving.
--            "Engine buried" -> lower the others before raising this.
--   effects  wind, tyre roar, squeal, thumps, impacts. "Wind drowns the
--            engine at top speed" -> lower; "speed feels slow" -> raise.
--   siren    own siren (2D) and other cars' sirens (3D). "Own siren masks
--            the engine" -> lower.
--   radio    dispatcher voice and radio cues. "Voice hard to follow" -> raise.
--   ambient  road, rain, start lot beds. "Hub too empty" -> raise.
--   music    menu / loading music. "Music too loud in the menu" -> lower.
--   ui       clicks and cues. "Clicks too sharp" -> lower.
AudioMix.LEVEL_DB = {
	master = 3,
	engine = 0,
	effects = -3,
	siren = -6,
	radio = -2,
	ambient = -7,
	music = -3, -- with the default 0.8 musicVolume
	ui = -6,
} :: { [string]: number }

-- Which profile setting holds the user's volume for each bus. A missing
-- setting uses DEFAULT_USER_VOLUME.
AudioMix.SETTING_FOR_BUS = {
	master = "masterVolume",
	engine = "engineVolume",
	effects = "engineVolume",
	siren = "sirenVolume",
	radio = "radioVolume",
	ambient = "ambientVolume",
	music = "musicVolume",
	ui = "uiVolume",
} :: { [string]: string }
AudioMix.DEFAULT_USER_VOLUME = 1

-- Ducking: while a source is active, each listed bus is scaled by the factor
-- (several sources multiply). Attack/release in 1/s.
--   radio   the dispatcher talks. "Voice lost under the engine" -> lower
--           radio.engine / radio.effects; "engine pumps annoyingly" -> raise.
--   siren   the player's own siren is on: music and beds step back.
--   horn    the air horn over the player's own siren.
--   menu    a full-screen menu is open while driving: the world steps back.
AudioMix.DUCK = {
	radio = { engine = 0.7, effects = 0.7, siren = 0.6, music = 0.35, ambient = 0.6 },
	siren = { music = 0.4, ambient = 0.6 },
	horn = { siren = 0.25 },
	menu = { engine = 0.5, effects = 0.5, siren = 0.6, ambient = 0.7 },
} :: { [string]: { [string]: number } }
AudioMix.DUCK_ATTACK = 14
AudioMix.DUCK_RELEASE = 3.5

-- A hit is heard through the engine: for a moment the engine steps back, the
-- harder the hit the further and the longer. `from` / `full` studs/s of the
-- hit; the engine's factor and the seconds it is held at `full`.
-- "Crashes sound weak" -> lower engine; "engine cuts out on every scrape"
-- -> raise from.
AudioMix.HIT = { from = 14, full = 90, engine = 0.35, hold = 0.35 }

-- Inside the car (cockpit view) the highs stay outside: a high shelf at `hz`,
-- in dB, eased at `rate` 1/s. The own engine loses less, it should still
-- bark. "Cockpit sounds like the chase view" -> further down; "dull" -> up.
AudioMix.CABIN = { hz = 1800, engine = -5, outside = -12, rate = 9 }

-- Master chain. The glue compressor evens out peaks (several cars, impacts);
-- the limiter keeps the output under MAX_LEVEL dBFS so nothing clips (the
-- reference game's mix clips). "Mix pumps / breathes" -> raise THRESHOLD or
-- lower RATIO; "still too dynamic" -> lower THRESHOLD.
AudioMix.COMPRESSOR = { threshold = -14, ratio = 2.5, attack = 0.012, release = 0.25, makeupGain = 0 }
AudioMix.LIMITER = { maxLevel = -1, release = 0.08 }

-- 3D: our own listener on the camera hears our emitters only (shared
-- interaction group), so 3D sound passes the world bus and limiter. If 3D
-- sounds are silent in Studio, set OWN_LISTENER = false (emitters then go to
-- the engine's default camera listener, without reverb or limiter).
AudioMix.OWN_LISTENER = true
AudioMix.INTERACTION_GROUP = "PatrolriderWorld"

-- Distance attenuation (InverseTapered) per kind: full volume inside the
-- first number of studs, silent beyond the second. "Other cars' engines
-- carry too far" -> lower engine[2]; "sirens heard too late" -> raise siren[2].
AudioMix.EMITTER_BOUNDS = {
	engine = { 12, 520 },
	siren = { 25, 1400 },
	horn = { 18, 800 },
	effects = { 8, 260 },
} :: { [string]: { number } }

-- Air absorption on other cars' sirens: low-pass from NEAR_HZ at NEAR studs
-- to FAR_HZ at FAR studs. "Far sirens too bright / close" -> lower FAR_HZ.
AudioMix.AIR = { near = 60, far = 1200, nearHz = 16000, farHz = 2200 }

-- Doppler on other cars (pitch x factor). SCALE 1 = physical; "passes feel
-- flat" -> raise to 1.5. Speed of sound 343 m/s = 1225 studs/s.
AudioMix.DOPPLER = { scale = 1.2, speedOfSound = 1225, min = 0.7, max = 1.4, smoothing = 0.12 }

-- Reverb zones. The listener probes up / left / right every 1 / PROBE_HZ s.
-- Covered within UP studs and walled within SIDE studs = tunnel; covered only
-- = underpass. The world can force a preset: tag a part ZONE_TAG (a ceiling
-- slab, or an invisible non-collidable box around a tunnel, garage or bay)
-- with the string attribute ZONE_ATTRIBUTE = "tunnel" | "underpass" |
-- "garage" | "open". "Reverb under every bridge" -> lower PROBE.up.
AudioMix.ZONE_TAG = "AudioReverbZone"
AudioMix.ZONE_ATTRIBUTE = "ReverbPreset"
AudioMix.PROBE = { hz = 5, up = 70, side = 45 }

export type ReverbPreset = {
	send: number, -- 0..1 share of the world bus sent to the reverb
	decay: number, -- seconds
	early: number, -- early-reflection delay, s
	late: number, -- late-reverb delay, s
	density: number,
	diffusion: number,
	highCut: number, -- Hz
	lowShelfGain: number, -- dB
	muffle: number, -- 0..1: wind / tyre roar change inside (tunnel: roar up, wind down)
}

-- "Tunnel too washy" -> lower tunnel.send or tunnel.decay; "tunnel sounds
-- like outside" -> raise send.
AudioMix.REVERB = {
	open = {
		send = 0,
		decay = 0.5,
		early = 0.01,
		late = 0.02,
		density = 1,
		diffusion = 1,
		highCut = 8000,
		lowShelfGain = 0,
		muffle = 0,
	},
	underpass = {
		send = 0.3,
		decay = 0.9,
		early = 0.006,
		late = 0.018,
		density = 0.7,
		diffusion = 0.7,
		highCut = 7000,
		lowShelfGain = 2,
		muffle = 0.3,
	},
	tunnel = {
		send = 0.6,
		decay = 2.1,
		early = 0.012,
		late = 0.03,
		density = 1,
		diffusion = 0.9,
		highCut = 6000,
		lowShelfGain = 3,
		muffle = 1,
	},
	garage = {
		send = 0.45,
		decay = 1.3,
		early = 0.008,
		late = 0.022,
		density = 0.9,
		diffusion = 0.8,
		highCut = 9000,
		lowShelfGain = 1,
		muffle = 0.5,
	},
} :: { [string]: ReverbPreset }
-- How fast the send follows a zone change (1/s). "Reverb snaps on" -> lower.
AudioMix.REVERB_FADE = 3

-- Speed sounds of the player's own car (effects bus). Speeds in studs/s.
--   wind    level = (speed / refSpeed)^exponent; 320 studs/s = 200 mph. "Wind too early / too
--           loud at cruise" -> raise exponent; "no sense of speed" -> lower
--           refSpeed. In a tunnel it drops by `tunnel` (share, 0..1).
--   roar    tyre roar on dry road: floor + curve, louder in tunnels by
--           tunnelBoost, quieter on a wet road by wetCut (spray takes over).
--   wet     spray from workspace Wetness x speed curve.
--   squeal  slip between slipStart and slipFull fades the squeal in;
--           wet tyres squeal less (wetCut). "Squeals in every corner" ->
--           raise slipStart.
--   skid    low scrub with the handbrake or heavy slip.
--   thump   a sudden upward change of vertical speed (bump, kerb, landing)
--           above minJolt plays a suspension thump, full volume at fullJolt.
--   impact  VehicleController.Impact speed picks light / medium / heavy.
AudioMix.ROAD = {
	wind = { sound = "wind", refSpeed = 300, exponent = 1.7, pitchLow = 0.7, pitchHigh = 1.4, tunnel = 0.5 },
	roar = {
		sound = "road_rumble",
		refSpeed = 200,
		exponent = 1.1,
		floor = 0.1,
		pitchLow = 0.7,
		pitchHigh = 1.3,
		wetCut = 0.4,
		tunnelBoost = 0.5,
	},
	wet = { sound = "road_wet", refSpeed = 150, exponent = 1, pitchLow = 0.85, pitchHigh = 1.2 },
	squeal = {
		sound = "tire_squeal",
		slipStart = 0.25,
		slipFull = 0.75,
		wetCut = 0.6,
		pitchLow = 0.9,
		pitchHigh = 1.15,
	},
	skid = { sound = "tire_skid", slipStart = 0.5, slipFull = 0.9, handbrake = 0.7, maxSpeed = 120 },
	thump = { sounds = { "susp_thump_1", "susp_thump_2" }, minJolt = 9, fullJolt = 40, cooldown = 0.18 },
	impact = { light = "impact_light", medium = "impact_medium", heavy = "impact_heavy", mediumAt = 35, heavyAt = 70 },
}

-- Music slots. `creatorStoreId`: a Roblox Creator Store track licensed for
-- use in experiences, chosen by the local session (0 = none yet); otherwise
-- the original fallback loop from assets/audio plays (silent until uploaded).
AudioMix.MUSIC = {
	menu = { creatorStoreId = 0, fallback = "music_menu", volume = 1 },
	loading = { creatorStoreId = 0, fallback = "music_loading", volume = 0.8 },
} :: { [string]: { creatorStoreId: number, fallback: string, volume: number } }

-- Scenes: what plays where. The UI sets "menu" / "loading" (and clears them);
-- the world scene ("hub" on foot, "drive" in a car) follows the vehicle.
-- `ambience` is a manifest loop on the ambient bus.
AudioMix.SCENES = {
	menu = { music = "menu" },
	loading = { music = "loading" },
	hub = { ambience = "amb_hq" },
	drive = { ambience = "amb_city" },
} :: { [string]: { music: string?, ambience: string? } }
-- Cross-fade time between scenes, seconds. "Music cuts in abruptly" -> raise.
AudioMix.SCENE_FADE = 1.5
-- Rain bed: amb_rain fades in with workspace attribute Wetness (0..1).
AudioMix.RAIN = { sound = "amb_rain", gain = 1 }

return AudioMix
