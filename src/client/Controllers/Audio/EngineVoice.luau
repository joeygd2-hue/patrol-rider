--!strict
--[[
	EngineVoice — one car's engine sound: its loops, its EngineModel state and
	its one-shots (Config/EngineAudio has the numbers).

	  local car    2D: every layer -> "EngineIn" fader -> "EngineLoad" low-pass
	               (opens with load) -> "EngineLimiter" tremolo (rev limiter)
	               -> engine bus; drivetrain rpm / throttle / gear / shifting
	  remote car   3D: every layer on one emitter group on the chassis; rpm,
	               gear and throttle guessed from the replicated speed

	Layers whose sound is not uploaded are skipped; with none uploaded the
	voice creates nothing. If the profile chosen for a vehicle has no uploaded
	loops, the catalog's profile, then the default profile, is tried.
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
	layers: { EngineModel.Layer },
	ids: { string },
	handles: { Handle },
	state: EngineModel.State,
	input: EngineModel.Input,
	induction: EngineAudio.Induction?,
	inductionLevel: number,
	inductionHandle: Handle?,
	topSpeed: number,
	volume: number, -- extra gain (distance culling)
	audible: boolean,
	part: BasePart?,
	group: AudioController.EmitterGroup?,
	chain: { Instance },
	filter: AudioFilter?,
	tremolo: AudioTremolo?,
	lastSpeed: number,
	accel: number,
	lastMix: EngineModel.Mix?,
}

local function layerIds(profileId: string): ({ string }, { EngineModel.Layer })
	local ids, layers = {}, {}
	local profile = EngineAudio.profiles[profileId]
	for _, layer in EngineAudio.LAYERS do
		local id = string.format("engine_%s_%s", profileId, layer)
		local content, entry = AudioController.resolve(id)
		if content then
			local fallbackRef = if layer == "idle" then profile.idleRpm else 3000
			table.insert(ids, id)
			table.insert(layers, {
				kind = EngineAudio.LAYER_KIND[layer],
				ref = if entry and entry.refRpm then entry.refRpm else fallbackRef,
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
	local filter = Instance.new("AudioFilter")
	filter.Name = "EngineLoad"
	filter.FilterType = Enum.AudioFilterType.Lowpass12dB
	filter.Frequency = EngineAudio.LOAD_FILTER.onHz
	filter.Parent = root
	local tremolo = Instance.new("AudioTremolo")
	tremolo.Name = "EngineLimiter"
	tremolo.Bypass = true
	tremolo.Depth = EngineAudio.LIMITER.depth
	tremolo.Duty = EngineAudio.LIMITER.duty
	tremolo.Square = EngineAudio.LIMITER.square -- 0 sine .. 1 square: a fuel-cut chop
	tremolo.Frequency = voice.profile.limiterHz
	tremolo.Parent = root
	local bus = AudioController.busInput("engine") :: AudioFader
	local chain: { Instance } = { input, filter, tremolo }
	local links = { { input, filter }, { filter, tremolo }, { tremolo, bus } }
	for _, link in links do
		local w = Instance.new("Wire")
		w.SourceInstance = link[1]
		w.TargetInstance = link[2]
		w.Parent = root
		table.insert(chain, w)
	end
	voice.chain = chain
	voice.filter = filter
	voice.tremolo = tremolo
	return input
end

--[[
	A new engine voice for a vehicle (`vehicleId` and catalog `audio` field,
	engine idle / redline, top speed in studs/s). `part` is the chassis for a
	remote car (3D), nil for the local car (2D). Returns nil when no loop of
	any candidate profile is uploaded.
]]
function EngineVoice.new(
	vehicleId: string?,
	catalogAudio: string?,
	idle: number,
	redline: number,
	topSpeed: number,
	part: BasePart?
): Voice?
	local profileId, profile, induction, inductionLevel = EngineAudio.resolve(vehicleId, catalogAudio)
	local ids, layers = layerIds(profileId)
	if #ids == 0 then
		for _, candidate in { catalogAudio, EngineAudio.DEFAULT_PROFILE } :: { string? } do
			if candidate and candidate ~= profileId and EngineAudio.profiles[candidate] then
				ids, layers = layerIds(candidate)
				if #ids > 0 then
					profileId = candidate
					profile = EngineAudio.profiles[candidate]
					break
				end
			end
		end
	end
	if #ids == 0 then
		return nil
	end
	local voice: Voice = {
		isLocal = part == nil,
		profileId = profileId,
		profile = profile,
		layers = layers,
		ids = ids,
		handles = {},
		state = EngineModel.new(idle),
		input = { rpm = idle, throttle = 0, gear = 0, shifting = nil, idle = idle, redline = redline },
		induction = induction,
		inductionLevel = inductionLevel,
		inductionHandle = nil,
		topSpeed = topSpeed,
		volume = 1,
		audible = true,
		part = part,
		group = nil,
		chain = {},
		filter = nil,
		tremolo = nil,
		lastSpeed = 0,
		accel = 0,
		lastMix = nil,
	}
	local function add(id: string): Handle
		if part then
			return (voice.group :: AudioController.EmitterGroup).addLoop(id)
		end
		return AudioController.play2D(id, "engine", voice.chain[1])
	end
	if part then
		voice.group = AudioController.newEmitterGroup(part, "engine", "engine")
	else
		newLocalChain(voice)
	end
	for _, id in ids do
		local handle = add(id)
		handle.setVolume(0)
		handle.play()
		table.insert(voice.handles, handle)
	end
	if induction then
		local soundId = if induction == "turbo" then EngineAudio.TURBO.sound else EngineAudio.SUPERCHARGER.sound
		if AudioController.isAvailable(soundId) then
			local handle = add(soundId)
			handle.setVolume(0)
			handle.play()
			voice.inductionHandle = handle
		end
	end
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
	local profile = voice.profile
	local soundId, volume, pitch = nil, 1, 1
	local random = voice.state.random
	if event == "pop" then
		soundId = EngineAudio.POP_SOUNDS[random:NextInteger(1, #EngineAudio.POP_SOUNDS)]
		volume = EngineAudio.POP_VOLUME * (0.6 + 0.4 * random:NextNumber())
		pitch = 0.85 + 0.3 * random:NextNumber()
	elseif event == "bark" then
		soundId = EngineAudio.BARK_SOUND
		volume = profile.bark
		pitch = 0.8
	elseif event == "blowoff" then
		soundId = EngineAudio.TURBO.blowoff
		volume = EngineAudio.TURBO.blowoffVolume * voice.inductionLevel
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
	`pitchScale` multiplies every pitch (Doppler on remote cars). Does not
	yield; allocates nothing per call apart from one-shot events.
]]
function EngineVoice.step(voice: Voice, dt: number, pitchScale: number?)
	local scale = pitchScale or 1
	local mix = EngineModel.step(
		voice.state,
		voice.profile,
		voice.layers,
		voice.input,
		dt,
		voice.induction,
		voice.inductionLevel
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
	local filter = voice.filter
	if filter then
		local band = EngineAudio.LOAD_FILTER
		local t = math.clamp(mix.load, 0, 1)
		filter.Frequency = math.exp(math.log(band.offHz) + (math.log(band.onHz) - math.log(band.offHz)) * t)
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
