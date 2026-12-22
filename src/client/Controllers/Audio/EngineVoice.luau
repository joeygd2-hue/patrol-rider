--!strict
--[[
	EngineVoice — one car's engine sound: its loops, its EngineModel state and
	its one-shots (Config/EngineAudio has the numbers).

	  local car    2D: every layer -> "EngineIn" fader -> "EngineDrive"
	               overdrive (rasp) -> "EngineTone" equaliser -> "EngineLoad"
	               low-pass (opens with load) -> "EngineLimiter" tremolo (rev
	               limiter) -> engine bus; drivetrain rpm / throttle / gear /
	               shifting
	  remote car   3D: every layer on one emitter group with a low-pass on the
	               chassis; rpm, gear and throttle guessed from the replicated
	               speed; no overdrive (one per car would cost too much)

	The garage stages (setStages) set overdrive, tone, low-pass, level,
	crackle, launch and turbo (EngineAudio.tune). Layers whose sound is not
	uploaded are skipped; if no loop of a car's bank is uploaded the nearest
	bank is used (EngineAudio.FALLBACK), and with none at all the voice creates
	nothing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMath = require(Shared.Audio.AudioMath)
local EngineAudio = require(Shared.Config.EngineAudio)
local EngineModel = require(Shared.Audio.EngineModel)

local AudioController = require(script.Parent.Parent.AudioController)

local EngineVoice = {}

type Handle = AudioController.LoopHandle

export type Voice = {
	isLocal: boolean,
	profileId: string,
	profile: EngineAudio.Profile,
	bank: string, -- the bank that plays (the profile's own or a fallback)
	tune: EngineAudio.Tune,
	layers: { EngineModel.Layer },
	ids: { string },
	handles: { Handle },
	state: EngineModel.State,
	input: EngineModel.Input,
	inductionId: string, -- sound of inductionHandle, "" = none
	inductionHandle: Handle?,
	topSpeed: number,
	volume: number, -- extra gain (distance culling)
	audible: boolean,
	part: BasePart?,
	group: AudioController.EmitterGroup?,
	chain: { Instance },
	drive: AudioDistortion?,
	tone: AudioEqualizer?,
	filter: AudioFilter?,
	tremolo: AudioTremolo?,
	lastSpeed: number,
	accel: number,
	lastMix: EngineModel.Mix?,
}

local function layersOf(bank: string): ({ string }, { EngineModel.Layer })
	local ids, layers = {}, {}
	for _, layer in EngineAudio.LAYERS do
		local id = EngineAudio.soundId(bank, layer)
		local content, entry = AudioController.resolve(id)
		if content then
			table.insert(ids, id)
			table.insert(layers, {
				kind = EngineAudio.LAYER_KIND[layer],
				ref = if entry and entry.refRpm then entry.refRpm elseif layer == "idle" then 800 else 3000,
			})
		end
	end
	return ids, layers
end

local function newLocalChain(voice: Voice): Instance
	local root = AudioController.root()
	local input = Instance.new("AudioFader")
	input.Name = "EngineIn"
	input.Parent = root
	local drive = Instance.new("AudioDistortion")
	drive.Name = "EngineDrive"
	drive.Parent = root
	local tone = Instance.new("AudioEqualizer")
	tone.Name = "EngineTone"
	tone.MidRange = NumberRange.new(EngineAudio.EQ_SPLIT[1], EngineAudio.EQ_SPLIT[2])
	tone.Parent = root
	local filter = Instance.new("AudioFilter")
	filter.Name = "EngineLoad"
	filter.FilterType = Enum.AudioFilterType.Lowpass12dB
	filter.Frequency = voice.tune.onHz
	filter.Parent = root
	local tremolo = Instance.new("AudioTremolo")
	tremolo.Name = "EngineLimiter"
	tremolo.Bypass = true
	tremolo.Depth = voice.tune.limiterDepth
	tremolo.Duty = EngineAudio.LIMITER.duty
	tremolo.Square = EngineAudio.LIMITER.square -- 0 sine .. 1 square: a fuel-cut chop
	tremolo.Frequency = voice.profile.limiterHz
	tremolo.Parent = root
	local bus = AudioController.busInput("engine") :: AudioFader
	local nodes: { Instance } = { input, drive, tone, filter, tremolo, bus }
	local chain: { Instance } = { input, drive, tone, filter, tremolo }
	for index = 1, #nodes - 1 do
		local w = Instance.new("Wire")
		w.SourceInstance = nodes[index]
		w.TargetInstance = nodes[index + 1]
		w.Parent = root
		table.insert(chain, w)
	end
	voice.chain = chain
	voice.drive = drive
	voice.tone = tone
	voice.filter = filter
	voice.tremolo = tremolo
	return input
end

local function addLoop(voice: Voice, id: string): Handle
	local group = voice.group
	local handle = if group then group.addLoop(id) else AudioController.play2D(id, "engine", voice.chain[1])
	handle.setVolume(0)
	if voice.audible then
		handle.play()
	end
	return handle
end

--[[
	Applies the garage stages (`exhaust`, `turbo`, `engine`, each 0..4; missing
	= stock) and the exhaust voicing to the voice. Cheap; call it when a Tune_*
	attribute or the style changes.
]]
function EngineVoice.setStages(voice: Voice, stages: { [string]: any }?, voicing: EngineAudio.Voicing?)
	local tune = EngineAudio.tune(voice.profile, stages, voicing)
	voice.tune = tune
	if voice.drive then
		voice.drive.Level = tune.drive
		voice.drive.Bypass = tune.drive < 0.01
	end
	if voice.tone then
		-- AudioEqualizer takes at most +10 dB
		voice.tone.LowGain = math.min(tune.lowDb, 10)
		voice.tone.MidGain = math.min(tune.midDb, 10)
		voice.tone.HighGain = math.min(tune.highDb, 10)
	elseif voice.group and voicing then
		voice.group.setTone(voicing.bass, voicing.throat, voicing.pop)
	end
	if voice.tremolo then
		voice.tremolo.Depth = tune.limiterDepth
	end
	local wanted = ""
	if tune.induction == "turbo" then
		wanted = EngineAudio.TURBO.sound
	elseif tune.induction == "supercharger" then
		wanted = EngineAudio.SUPERCHARGER.sound
	end
	if wanted ~= voice.inductionId then
		if voice.inductionHandle then
			voice.inductionHandle.destroy()
			voice.inductionHandle = nil
		end
		voice.inductionId = wanted
		if wanted ~= "" and AudioController.isAvailable(wanted) then
			voice.inductionHandle = addLoop(voice, wanted)
		end
	end
end

--[[
	A new engine voice for a vehicle (`vehicleId` and catalog `audio` field,
	engine idle / redline, top speed in studs/s). `part` is the chassis for a
	remote car (3D), nil for the local car (2D); `stages` see setStages.
	Returns nil when no loop of the car's bank or its fallbacks is uploaded.
]]
function EngineVoice.new(
	vehicleId: string?,
	catalogAudio: string?,
	idle: number,
	redline: number,
	topSpeed: number,
	part: BasePart?,
	stages: { [string]: any }?,
	voicing: EngineAudio.Voicing?
): Voice?
	local profileId, profile = EngineAudio.resolve(vehicleId, catalogAudio)
	local ids: { string }, layers: { EngineModel.Layer } = {}, {}
	local bank = profile.bank
	for _, candidate in EngineAudio.banks(profile) do
		ids, layers = layersOf(candidate)
		if #ids > 0 then
			bank = candidate
			break
		end
	end
	if #ids == 0 then
		return nil
	end
	local voice: Voice = {
		isLocal = part == nil,
		profileId = profileId,
		profile = profile,
		bank = bank,
		tune = EngineAudio.tune(profile, stages, voicing),
		layers = layers,
		ids = ids,
		handles = {},
		state = EngineModel.new(idle),
		input = { rpm = idle, throttle = 0, gear = 0, shifting = nil, idle = idle, redline = redline },
		inductionId = "",
		inductionHandle = nil,
		topSpeed = topSpeed,
		volume = 1,
		audible = true,
		part = part,
		group = nil,
		chain = {},
		drive = nil,
		tone = nil,
		filter = nil,
		tremolo = nil,
		lastSpeed = 0,
		accel = 0,
		lastMix = nil,
	}
	if part then
		voice.group = AudioController.newEmitterGroup(part, "engine", "engine", true)
	else
		newLocalChain(voice)
	end
	for _, id in ids do
		table.insert(voice.handles, addLoop(voice, id))
	end
	EngineVoice.setStages(voice, stages, voicing)
	return voice
end

-- Feeds the local car's drivetrain state.
function EngineVoice.setDrive(
	voice: Voice,
	rpm: number,
	throttle: number,
	gear: number,
	shifting: boolean,
	redline: number
)
	local input = voice.input
	input.rpm = rpm
	input.throttle = throttle
	input.gear = gear
	input.shifting = shifting
	input.redline = redline
end

-- Feeds a remote car's speed (studs/s); rpm, gear and throttle are guessed.
function EngineVoice.setSpeed(voice: Voice, speed: number, dt: number)
	local remote = EngineAudio.REMOTE
	local magnitude = math.abs(speed)
	local accel = (magnitude - voice.lastSpeed) / math.max(dt, 1e-3)
	voice.lastSpeed = magnitude
	voice.accel += (accel - voice.accel) * AudioMath.approach(0.25, dt)
	local input = voice.input
	local rpm, gear = EngineModel.estimateRpm(input.idle, input.redline, voice.topSpeed, magnitude, remote.gears)
	input.rpm = rpm
	input.gear = gear
	input.shifting = nil
	if voice.accel > remote.accelOn then
		input.throttle = 1
	elseif voice.accel < remote.decelOff or magnitude < 2 then
		input.throttle = 0
	else
		input.throttle = remote.cruiseThrottle
	end
end

-- Starts or stops a remote voice's players (beyond earshot they stop).
function EngineVoice.setAudible(voice: Voice, audible: boolean)
	if voice.audible == audible then
		return
	end
	voice.audible = audible
	local all = table.clone(voice.handles)
	if voice.inductionHandle then
		table.insert(all, voice.inductionHandle)
	end
	for _, handle in all do
		if audible then
			handle.play()
		else
			handle.stop()
		end
	end
end

local function playEvent(voice: Voice, event: string)
	local tune = voice.tune
	local soundId, volume, pitch = nil, 1, 1
	local random = voice.state.random
	if event == "pop" then
		soundId = EngineAudio.POP_SOUNDS[random:NextInteger(1, #EngineAudio.POP_SOUNDS)]
		volume = EngineAudio.POP_VOLUME * tune.popVolume * (0.6 + 0.4 * random:NextNumber())
		pitch = 0.8 + 0.35 * random:NextNumber()
	elseif event == "bang" then
		soundId = EngineAudio.BANG_SOUNDS[random:NextInteger(1, #EngineAudio.BANG_SOUNDS)]
		volume = EngineAudio.BANG_VOLUME * tune.popVolume
		pitch = 0.75 + 0.25 * random:NextNumber()
	elseif event == "bark" then
		soundId = EngineAudio.BARK_SOUND
		volume = tune.bark
		pitch = 0.8
	elseif event == "blowoff" then
		soundId = EngineAudio.TURBO.blowoff
		volume = EngineAudio.TURBO.blowoffVolume * tune.blowoff * math.min(tune.inductionLevel, 1.5)
	end
	if not soundId then
		return
	end
	local part = voice.part
	if part then
		AudioController.playAt(part, soundId, "engine", volume * voice.volume, pitch)
	else
		AudioController.playOneShot(soundId, "engine", volume, pitch)
	end
end

--[[
	Advances the voice by `dt` seconds and applies gains and pitches.
	`pitchScale` multiplies every pitch (Doppler on remote cars); `airHz` caps
	a remote car's low-pass (distance). Does not yield; allocates nothing per
	call apart from one-shot events.
]]
function EngineVoice.step(voice: Voice, dt: number, pitchScale: number?, airHz: number?)
	local scale = pitchScale or 1
	local tune = voice.tune
	local mix = EngineModel.step(
		voice.state,
		voice.profile,
		voice.layers,
		voice.input,
		dt,
		tune.induction,
		tune.inductionLevel,
		tune
	)
	voice.lastMix = mix
	if not voice.audible then
		return
	end
	local level = mix.level * voice.volume
	for index, handle in voice.handles do
		handle.setVolume(mix.gains[index] * level)
		handle.setPitch(mix.pitches[index] * scale)
	end
	local induction = voice.inductionHandle
	if induction then
		induction.setVolume(mix.inductionGain * voice.volume)
		induction.setPitch(mix.inductionPitch * scale)
	end
	local cutoff = tune.offHz * (tune.onHz / tune.offHz) ^ math.clamp(mix.load, 0, 1)
	if voice.filter then
		voice.filter.Frequency = cutoff
	elseif voice.group then
		voice.group.setLowpass(math.min(cutoff, airHz or math.huge))
	end
	local tremolo = voice.tremolo
	if tremolo then
		tremolo.Bypass = not mix.limiter
		tremolo.Frequency = mix.limiterHz
	end
	for _, event in mix.events do
		if event ~= "blip" then
			playEvent(voice, event)
		end
	end
end

-- Destroys every instance the voice created.
function EngineVoice.destroy(voice: Voice)
	for _, handle in voice.handles do
		handle.destroy()
	end
	table.clear(voice.handles)
	if voice.inductionHandle then
		voice.inductionHandle.destroy()
		voice.inductionHandle = nil
	end
	if voice.group then
		voice.group.destroy()
		voice.group = nil
	end
	for index = #voice.chain, 1, -1 do
		voice.chain[index]:Destroy()
	end
	table.clear(voice.chain)
end

return EngineVoice
