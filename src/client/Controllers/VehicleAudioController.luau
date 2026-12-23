--!strict
--[[
	VehicleAudioController — engines, sirens, horns, tyres and wind.

		engine   Audio/EngineVoice: seven loops per engine bank, cut from
		         recordings (idle, low, mid, high, top, off_low, off_high),
		         cross-faded by rpm and load and pitched by rpm / refRpm
		         (Audio/EngineModel, Config/EngineAudio), with shift cuts,
		         bark, rev limiter, overrun pops, launch bangs and turbo /
		         supercharger layers. The garage stages in the model
		         attributes Tune_exhaust / Tune_turbo / Tune_engine (0..4,
		         written by the server) make it louder and raspier. The local car plays 2D from DriveState
		         every frame; other players' cars play 3D on one emitter at
		         their chassis, rpm and throttle guessed from replicated speed
		siren    from the SirenTone / LightStage attributes and the car's SirenSet
		         (Config/Sirens: sound + playback speed + optional layer); other
		         cars' sirens get Doppler and air absorption (Config/AudioMix)
		horn     the Horn attribute: the air horn at Code 3 (ducks that car's
		         siren), the car's HornSound otherwise
		speed    local car (Audio/CarEffects): wind, tyre roar, wet-road spray,
		         squeal and skid from slip, suspension thumps, impacts

	scenes   "hub" on foot / "drive" in a car (AudioController.setScene); while
	         MenuController shows a page: menu music on foot, the world ducked
	         ("menu" duck) in a car

	Remote cars get sound within CREATE_RADIUS of the camera (SIREN_RADIUS
	while their siren sounds) and lose it beyond the drop radius, so instances
	are created on approach, not per frame. Ids whose asset is still 0 create
	nothing. Remote cars and sirens update at UPDATE_HZ.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMath = require(Shared.Audio.AudioMath)
local AudioMix = require(Shared.Config.AudioMix)
local EngineModel = require(Shared.Audio.EngineModel)
local EngineAudio = require(Shared.Config.EngineAudio)
local GameConfig = require(Shared.Config.GameConfig)
local Sirens = require(Shared.Config.Sirens)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Voicing = require(Shared.Audio.Voicing)

local AudioController = require(script.Parent.AudioController)
local CameraController = require(script.Parent.CameraController)
local CarEffects = require(script.Parent.Audio.CarEffects)
local EngineVoice = require(script.Parent.Audio.EngineVoice)
local VehicleController = require(script.Parent.VehicleController)

local VehicleAudioController = { Priority = 82 }

VehicleAudioController.UPDATE_HZ = 30
VehicleAudioController.CREATE_RADIUS = 500
VehicleAudioController.DROP_RADIUS = 650
VehicleAudioController.SIREN_RADIUS = 1300
VehicleAudioController.SIREN_DROP_RADIUS = 1500
VehicleAudioController.SIREN_DUCK = 0.2

local Attr = GameConfig.VehicleAttributes

type Handle = AudioController.LoopHandle
type Voice = {
	model: Model,
	root: BasePart,
	isLocal: boolean,
	def: VehicleCatalog.VehicleDef?,
	engine: EngineVoice.Voice?,
	stages: { exhaust: number, turbo: number, engine: number },
	style: string, -- the car's Style attribute the voicing was read from
	exhaust: EngineAudio.Voicing,
	sirenTone: Voicing.Siren,
	sirenInput: AudioEqualizer?, -- local car: every siren sound passes it
	sirenGroup: AudioController.EmitterGroup?,
	siren: Handle?,
	sirenKey: string,
	sirenSpeed: number,
	layer: Handle?,
	layerKey: string,
	horn: Handle?,
	hornKey: string,
	sounding: boolean,
	effects: CarEffects.Effects?,
	doppler: number,
	distance: number,
}

local voices: { [Model]: Voice } = {}
local menuState: (() -> string)? = nil
local lastMenuKey = ""
local accumulator = 0
local listenerPos: Vector3? = nil
local listenerVel = Vector3.zero

-- Equal-power cross-fade weights and pitches of bands for an rpm (kept for
-- older callers; the engine now uses Audio/EngineModel). `refs` ascending. Pure.
function VehicleAudioController.bandMix(refs: { number }, rpm: number): ({ number }, { number })
	local weights: { number } = {}
	local pitches: { number } = {}
	local count = #refs
	for index = 1, count do
		weights[index] = 0
		pitches[index] = math.clamp(rpm / math.max(refs[index], 1), 0.5, 2)
	end
	if count == 0 then
		return weights, pitches
	end
	if rpm <= refs[1] then
		weights[1] = 1
	elseif rpm >= refs[count] then
		weights[count] = 1
	else
		for index = 1, count - 1 do
			local a, b = refs[index], refs[index + 1]
			if rpm >= a and rpm <= b then
				local t = (rpm - a) / math.max(b - a, 1)
				weights[index] = math.cos(t * math.pi / 2)
				weights[index + 1] = math.sin(t * math.pi / 2)
				break
			end
		end
	end
	return weights, pitches
end

local function engineOf(def: VehicleCatalog.VehicleDef?): (number, number, number)
	local idle, redline, top = 850, 6500, 160
	if def then
		local engine = (def.chassis :: any).engine
		idle = engine and engine.idle or 800
		redline = engine and engine.redline or redline
		top = math.max(def.topSpeed, 1)
	end
	return idle, redline, top
end

-- RPM estimate for a car seen only through its speed (studs/s). Pure.
function VehicleAudioController.estimateRpm(def: VehicleCatalog.VehicleDef?, speed: number): number
	local idle, redline, top = engineOf(def)
	local rpm = EngineModel.estimateRpm(idle, redline, top, speed, 6)
	return rpm
end

local function localUserId(): number
	local player = Players.LocalPlayer
	return if player then player.UserId else -1
end

local function sirenSounding(model: Model): boolean
	local stage = model:GetAttribute(Attr.LightStage)
	local tone = model:GetAttribute(Attr.SirenTone)
	return type(stage) == "number" and stage >= GameConfig.LightStage.Code3 and type(tone) == "string" and tone ~= "off"
end

local function newSirenHandle(voice: Voice, soundId: string): Handle
	if voice.isLocal then
		local input = voice.sirenInput
		if not input and AudioController.isAvailable(soundId) then
			local made = Instance.new("AudioEqualizer")
			made.Name = "SirenTone"
			made.LowGain, made.HighGain = voice.sirenTone.low, voice.sirenTone.high
			made.Parent = AudioController.root()
			local w = Instance.new("Wire")
			w.SourceInstance = made
			w.TargetInstance = AudioController.busInput("siren") :: AudioFader
			w.Parent = made
			voice.sirenInput = made
			input = made
		end
		return AudioController.play2D(soundId, "siren", input)
	end
	if not AudioController.isAvailable(soundId) then
		return AudioController.play2D(soundId, "siren") -- null handle, creates nothing
	end
	local group = voice.sirenGroup
	if not group then
		group = AudioController.newEmitterGroup(voice.root, "siren", "siren", true)
		group.setTone(voice.sirenTone.low, 0, voice.sirenTone.high)
		voice.sirenGroup = group
	end
	return (group :: AudioController.EmitterGroup).addLoop(soundId)
end

local function destroyVoice(voice: Voice)
	if voice.engine then
		EngineVoice.destroy(voice.engine)
		voice.engine = nil
	end
	for _, handle in { voice.siren, voice.layer, voice.horn } :: { Handle? } do
		if handle then
			handle.destroy()
		end
	end
	if voice.sirenGroup then
		voice.sirenGroup.destroy()
	end
	if voice.sirenInput then
		voice.sirenInput:Destroy()
	end
	if voice.effects then
		CarEffects.destroy(voice.effects)
		voice.effects = nil
	end
	if voice.isLocal then
		AudioController.setDuck("siren", false)
	end
	voices[voice.model] = nil
end

-- Reads the garage stages of a car into `stages`; true when one changed.
local function readStages(model: Model, stages: { [string]: number }): boolean
	local changed = false
	for name, old in stages do
		local value = model:GetAttribute("Tune_" .. name)
		local stage = if type(value) == "number" then value else 0
		if stage ~= old then
			stages[name] = stage
			changed = true
		end
	end
	return changed
end

-- Reads the garage's sound options of a car; true when they changed.
local function readVoicing(voice: Voice): boolean
	local value = voice.model:GetAttribute("Style")
	local text = if type(value) == "string" then value else ""
	if text == voice.style then
		return false
	end
	voice.style = text
	local style = VehicleStyle.decode(text)
	voice.exhaust = Voicing.exhaust(style)
	local tone = Voicing.siren(style)
	voice.sirenTone = tone
	if voice.sirenInput then
		voice.sirenInput.LowGain, voice.sirenInput.HighGain = tone.low, tone.high
	end
	if voice.sirenGroup then
		voice.sirenGroup.setTone(tone.low, 0, tone.high)
	end
	return true
end

local function createVoice(model: Model, isLocal: boolean): Voice?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local vehicleId = model:GetAttribute(Attr.VehicleId)
	local id = if type(vehicleId) == "string" then vehicleId else nil
	local def = if id then VehicleCatalog.get(id) else nil
	local voice: Voice = {
		model = model,
		root = root,
		isLocal = isLocal,
		def = def,
		engine = nil,
		stages = { exhaust = 0, turbo = 0, engine = 0 },
		style = "",
		exhaust = Voicing.exhaust(nil),
		sirenTone = Voicing.siren(nil),
		sirenInput = nil,
		sirenGroup = nil,
		siren = nil,
		sirenKey = "",
		sirenSpeed = 1,
		layer = nil,
		layerKey = "",
		horn = nil,
		hornKey = "",
		sounding = false,
		effects = nil,
		doppler = 1,
		distance = 0,
	}
	readVoicing(voice)
	if def then
		local idle, redline, top = engineOf(def)
		readStages(model, voice.stages :: any)
		voice.engine = EngineVoice.new(
			id,
			def.audio,
			idle,
			redline,
			top,
			if isLocal then nil else root,
			voice.stages :: any,
			voice.exhaust
		)
	end
	if isLocal then
		voice.effects = CarEffects.new()
	end
	voices[model] = voice
	return voice
end

-- Replaces `current` with a loop of `soundId` (nil = silence) unless it is
-- already that sound. Returns the handle and its key.
local function swap(voice: Voice, current: Handle?, currentKey: string, soundId: string?): (Handle?, string)
	local key = soundId or ""
	if key == currentKey then
		return current, currentKey
	end
	if current then
		current.destroy()
	end
	if not soundId then
		return nil, ""
	end
	local handle = newSirenHandle(voice, soundId)
	if handle.isNull then
		return nil, key -- remember the key so a missing upload is not retried every frame
	end
	handle.play()
	return handle, key
end

local function updateSiren(voice: Voice)
	local model = voice.model
	local tone = model:GetAttribute(Attr.SirenTone)
	local set = model:GetAttribute("SirenSet")
	local setId = if type(set) == "string" then set else nil
	local sounding = sirenSounding(model)
	local soundId, speed, layerId = nil, 1, nil
	if sounding then
		soundId, speed, layerId = Sirens.soundFor(setId, tone :: string)
		speed *= voice.sirenTone.speed
	end
	voice.sounding = sounding
	voice.sirenSpeed = speed
	voice.siren, voice.sirenKey = swap(voice, voice.siren, voice.sirenKey, soundId)
	voice.layer, voice.layerKey = swap(voice, voice.layer, voice.layerKey, layerId)
	local hornOn = model:GetAttribute(Attr.Horn) == true
	local hornId: string? = nil
	if hornOn then
		if sounding then
			hornId = Sirens.airHornFor(setId)
		else
			local hornAttr = model:GetAttribute("HornSound")
			hornId = Sirens.hornSound(if type(hornAttr) == "string" then hornAttr else nil)
		end
	end
	voice.horn, voice.hornKey = swap(voice, voice.horn, voice.hornKey, hornId)
	local pitch = voice.doppler
	local siren = voice.siren
	if siren then
		siren.setPitch(speed * pitch)
		-- the air horn interrupts the siren
		siren.setVolume(if hornOn and sounding then VehicleAudioController.SIREN_DUCK else 1)
	end
	if voice.layer then
		voice.layer.setPitch(pitch)
	end
	if voice.horn then
		voice.horn.setPitch(pitch)
	end
	if voice.isLocal then
		AudioController.setDuck("siren", sounding)
	elseif voice.sirenGroup then
		local air = AudioMix.AIR
		voice.sirenGroup.setLowpass(AudioMath.distanceLowpass(voice.distance, air.near, air.far, air.nearHz, air.farHz))
	end
end

local function velocityOf(part: BasePart): Vector3
	local ok, velocity = pcall(function(): Vector3
		return part.AssemblyLinearVelocity
	end)
	return if ok then velocity else Vector3.zero
end

local function updateRemote(voice: Voice, dt: number)
	local here = listenerPos
	local position = voice.root.CFrame.Position
	local velocity = velocityOf(voice.root)
	if here then
		voice.distance = (position - here).Magnitude
		local d = AudioMix.DOPPLER
		local target = AudioMath.doppler(here, listenerVel, position, velocity, d.speedOfSound, d.scale, d.min, d.max)
		voice.doppler += (target - voice.doppler) * AudioMath.approach(d.smoothing, dt)
	end
	local engine = voice.engine
	if engine then
		EngineVoice.setAudible(engine, voice.distance <= AudioMix.EMITTER_BOUNDS.engine[2])
		EngineVoice.setSpeed(engine, velocity.Magnitude, dt)
		local air = AudioMix.AIR
		EngineVoice.step(
			engine,
			dt,
			voice.doppler,
			AudioMath.distanceLowpass(voice.distance, air.near, air.far, air.nearHz, air.farHz)
		)
	end
end

local function updateLocalEngine(voice: Voice, dt: number)
	local engine = voice.engine
	if not engine then
		return
	end
	local state = VehicleController.getState()
	if state then
		EngineVoice.setDrive(engine, state.rpm, state.throttle, state.gear, state.shifting, state.redline)
	else
		EngineVoice.setDrive(engine, engine.input.idle, 0, 0, false, engine.input.redline)
	end
	EngineVoice.step(engine, dt, 1)
end

local function updateLocalEffects(voice: Voice, dt: number)
	local effects = voice.effects
	local state = VehicleController.getState()
	if not effects or not state then
		return
	end
	CarEffects.step(effects, state, velocityOf(voice.root).Y, dt)
end

local function updateListener(dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local position = camera.CFrame.Position
	local last = listenerPos
	if last and dt > 0 then
		local velocity = (position - last) / dt
		if velocity.Magnitude > 600 then
			velocity = Vector3.zero -- a teleport or camera cut, not motion
		end
		listenerVel += (velocity - listenerVel) * AudioMath.approach(0.1, dt)
	end
	listenerPos = position
end

-- Creates / drops remote voices by distance and makes sure the local car has
-- one. Does not yield.
function VehicleAudioController.refresh()
	local me = localUserId()
	local localModel = VehicleController.getModel()
	if localModel and not voices[localModel] then
		createVoice(localModel, true)
	end
	local here = listenerPos
	for _, instance in CollectionService:GetTagged(GameConfig.Tags.PlayerVehicle) do
		if instance:IsA("Model") and instance ~= localModel and instance:GetAttribute(Attr.OwnerUserId) ~= me then
			local root = instance.PrimaryPart
			if root and here and instance.Parent then
				local distance = (root.CFrame.Position - here).Magnitude
				local siren = sirenSounding(instance)
				local create = if siren
					then VehicleAudioController.SIREN_RADIUS
					else VehicleAudioController.CREATE_RADIUS
				local drop = if siren
					then VehicleAudioController.SIREN_DROP_RADIUS
					else VehicleAudioController.DROP_RADIUS
				local voice = voices[instance]
				if not voice and distance <= create then
					local created = createVoice(instance, false)
					if created then
						created.distance = distance
					end
				elseif voice and distance > drop then
					destroyVoice(voice)
				end
			end
		end
	end
	for model, voice in voices do
		local gone = model.Parent == nil
		if voice.isLocal and model ~= localModel then
			gone = true
		end
		if gone then
			destroyVoice(voice)
		end
	end
end

-- Menu music on foot, a ducked world in a car, while a menu page is open.
local function updateScene()
	local state = if menuState then menuState() else "hidden"
	local open = state ~= "hidden"
	local driving = VehicleController.getModel() ~= nil
	local key = (if open then "open" else "closed") .. (if driving then "/drive" else "/foot")
	if key == lastMenuKey then
		return
	end
	lastMenuKey = key
	AudioController.setUiScene(if open and not driving then "menu" else nil)
	AudioController.setDuck("menu", open and driving)
end

-- The engine steps back for a moment, so the hit is heard (AudioMix.HIT).
local hitLeft = 0

local function hit(speed: number)
	local config = AudioMix.HIT
	local share = math.clamp((speed - config.from) / (config.full - config.from), 0, 1)
	if share <= 0 or hitLeft > share * config.hold then
		return -- a scrape, or a harder hit is still ringing
	end
	hitLeft = share * config.hold
	AudioController.duckFor("hit", "engine", 1 - (1 - config.engine) * share)
end

local function stepHit(dt: number)
	if hitLeft > 0 then
		hitLeft -= dt
		if hitLeft <= 0 then
			AudioController.duckFor("hit", "engine", 1)
		end
	end
end

-- Per-frame driver: the local engine every frame, the rest at UPDATE_HZ.
-- `dt` seconds; does not yield.
function VehicleAudioController.step(dt: number)
	for _, voice in voices do
		if voice.isLocal then
			updateLocalEngine(voice, dt)
			updateLocalEffects(voice, dt)
		end
	end
	stepHit(dt)
	accumulator += dt
	if accumulator < 1 / VehicleAudioController.UPDATE_HZ then
		return
	end
	local elapsed = accumulator
	accumulator = 0
	updateListener(elapsed)
	updateScene()
	AudioController.setCabin(VehicleController.getModel() ~= nil and CameraController.getMode() == "cockpit")
	VehicleAudioController.refresh()
	for _, voice in voices do
		local staged = readStages(voice.model, voice.stages :: any)
		local voiced = readVoicing(voice)
		if voice.engine and (staged or voiced) then
			-- bought or changed in the garage
			EngineVoice.setStages(voice.engine, voice.stages :: any, voice.exhaust)
		end
		if not voice.isLocal then
			updateRemote(voice, elapsed)
		end
		updateSiren(voice)
	end
end

-- The voice record of a vehicle model (tests).
function VehicleAudioController.voiceOf(model: Model): Voice?
	return voices[model]
end

function VehicleAudioController.Init(_self: any) end

function VehicleAudioController.Start(_self: any)
	-- MenuController requires AudioController, so it is looked up late, not at require time
	local menuModule = script.Parent:FindFirstChild("MenuController")
	if menuModule and menuModule:IsA("ModuleScript") then
		local ok, menu = pcall(require, menuModule)
		if ok and type(menu) == "table" and type((menu :: any).getState) == "function" then
			menuState = (menu :: any).getState
		end
	end
	AudioController.setScene(if VehicleController.getModel() then "drive" else "hub")
	VehicleController.Entered:Connect(function()
		VehicleAudioController.refresh()
		AudioController.setScene("drive")
	end)
	VehicleController.Exited:Connect(function()
		VehicleAudioController.refresh()
		AudioController.setScene("hub")
	end)
	VehicleController.Impact:Connect(function(speed: number)
		local model = VehicleController.getModel()
		if model and voices[model] then
			CarEffects.impact(speed)
			hit(speed)
		end
	end)
	CollectionService:GetInstanceRemovedSignal(GameConfig.Tags.PlayerVehicle):Connect(function(instance: Instance)
		local voice = voices[instance :: Model]
		if voice then
			destroyVoice(voice)
		end
	end)
	RunService.Heartbeat:Connect(VehicleAudioController.step)
end

return VehicleAudioController
