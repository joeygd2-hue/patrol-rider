--!strict
--[[
	VehicleAudioController — engines, sirens, horns, tyres and wind.

		engine   Audio/EngineVoice: six loops per profile (idle, low, mid,
		         high, off_low, off_high), cross-faded by rpm and load and
		         pitched by rpm / refRpm (Audio/EngineModel, Config/EngineAudio),
		         with shift cuts, bark, rev limiter, overrun pops and turbo /
		         supercharger layers. The local car plays 2D from DriveState
		         every frame; other players' cars play 3D on one emitter at
		         their chassis, rpm and throttle guessed from replicated speed
		siren    from the SirenTone / LightStage attributes and the car's SirenSet
		         (Config/Sirens: sound + playback speed + optional layer); other
		         cars' sirens get Doppler and air absorption (Config/AudioMix)
		horn     the Horn attribute: the air horn at Code 3 (ducks that car's
		         siren), the car's HornSound otherwise
		tyres    local car: squeal from DriveState.slip while grounded
		wind     local car: wind and road rumble from speed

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
local GameConfig = require(Shared.Config.GameConfig)
local Sirens = require(Shared.Config.Sirens)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local AudioController = require(script.Parent.AudioController)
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
	sirenGroup: AudioController.EmitterGroup?,
	siren: Handle?,
	sirenKey: string,
	sirenSpeed: number,
	layer: Handle?,
	layerKey: string,
	horn: Handle?,
	hornKey: string,
	sounding: boolean,
	extras: { [string]: Handle },
	doppler: number,
	distance: number,
}

local voices: { [Model]: Voice } = {}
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
		return AudioController.play2D(soundId, "siren")
	end
	if not AudioController.isAvailable(soundId) then
		return AudioController.play2D(soundId, "siren") -- null handle, creates nothing
	end
	local group = voice.sirenGroup
	if not group then
		group = AudioController.newEmitterGroup(voice.root, "siren", "siren", true)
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
	for _, handle in voice.extras do
		handle.destroy()
	end
	if voice.isLocal then
		AudioController.setDuck("siren", false)
	end
	voices[voice.model] = nil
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
		sirenGroup = nil,
		siren = nil,
		sirenKey = "",
		sirenSpeed = 1,
		layer = nil,
		layerKey = "",
		horn = nil,
		hornKey = "",
		sounding = false,
		extras = {},
		doppler = 1,
		distance = 0,
	}
	if def then
		local idle, redline, top = engineOf(def)
		voice.engine = EngineVoice.new(id, def.audio, idle, redline, top, if isLocal then nil else root)
	end
	if isLocal then
		for _, extra in { "tire_squeal", "wind", "road_rumble" } do
			local handle = AudioController.play2D(extra, "effects")
			if not handle.isNull then
				handle.setVolume(0)
				handle.play()
				voice.extras[extra] = handle
			end
		end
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
		EngineVoice.step(engine, dt, voice.doppler)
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

local function updateLocalExtras(voice: Voice)
	local state = VehicleController.getState()
	if not state then
		return
	end
	local speed = math.abs(state.speed)
	local squeal = voice.extras.tire_squeal
	if squeal then
		local amount = if state.grounded then math.clamp((state.slip - 0.25) / 0.5, 0, 1) else 0
		squeal.setVolume(amount)
		squeal.setPitch(0.9 + 0.25 * state.slip)
	end
	local wind = voice.extras.wind
	if wind then
		local fraction = math.clamp(speed / 260, 0, 1)
		wind.setVolume(fraction ^ 1.5)
		wind.setPitch(0.8 + 0.45 * fraction)
	end
	local rumble = voice.extras.road_rumble
	if rumble then
		local fraction = math.clamp(speed / 200, 0, 1)
		rumble.setVolume(if state.grounded then 0.25 + 0.6 * fraction else 0)
		rumble.setPitch(0.85 + 0.3 * fraction)
	end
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

-- Per-frame driver: the local engine every frame, the rest at UPDATE_HZ.
-- `dt` seconds; does not yield.
function VehicleAudioController.step(dt: number)
	for _, voice in voices do
		if voice.isLocal then
			updateLocalEngine(voice, dt)
		end
	end
	accumulator += dt
	if accumulator < 1 / VehicleAudioController.UPDATE_HZ then
		return
	end
	local elapsed = accumulator
	accumulator = 0
	updateListener(elapsed)
	VehicleAudioController.refresh()
	for _, voice in voices do
		if voice.isLocal then
			updateLocalExtras(voice)
		else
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
	VehicleController.Entered:Connect(function()
		VehicleAudioController.refresh()
		AudioController.setScene("drive")
	end)
	VehicleController.Exited:Connect(function()
		VehicleAudioController.refresh()
		AudioController.setScene("hub")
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
