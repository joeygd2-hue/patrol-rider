--!strict
--[[
	VehicleAudioController — engines, sirens, horns, tyres and wind.

		engine   three RPM-band loops per vehicle (engine_<profile>_<low|mid|high>
		         from Config/AudioManifest, `refRpm` each), equal-power
		         cross-faded and pitched by rpm / refRpm. The local car plays
		         2D (it is always right behind the camera) driven by DriveState
		         rpm and throttle; other players' cars play 3D on an
		         AudioEmitter at their chassis, rpm estimated from their
		         replicated speed with a six-gear sawtooth
		siren    from the SirenTone / LightStage attributes and the car's SirenSet
		         (Config/Sirens: sound + playback speed + optional layer)
		horn     the Horn attribute: the air horn at Code 3 (ducks that car's
		         siren), the car's HornSound otherwise
		tyres    local car: squeal from DriveState.slip while grounded
		wind     local car: wind and road rumble from speed

	Remote cars get sound only within CREATE_RADIUS of the camera and lose it
	beyond DROP_RADIUS, so instances are created on approach, not per frame.
	Ids whose asset is still 0 create nothing (AudioController null handles).
	Updates run at UPDATE_HZ; attribute changes are polled there.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Sirens = require(Shared.Config.Sirens)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local AudioController = require(script.Parent.AudioController)
local VehicleController = require(script.Parent.VehicleController)

local VehicleAudioController = { Priority = 82 }

VehicleAudioController.UPDATE_HZ = 30
VehicleAudioController.CREATE_RADIUS = 450
VehicleAudioController.DROP_RADIUS = 600
VehicleAudioController.BANDS = { "low", "mid", "high" }
VehicleAudioController.SIREN_DUCK = 0.2

local Attr = GameConfig.VehicleAttributes

type Handle = AudioController.LoopHandle
type Band = { handle: Handle, ref: number }
type Voice = {
	model: Model,
	root: BasePart,
	isLocal: boolean,
	def: VehicleCatalog.VehicleDef?,
	bands: { Band },
	siren: Handle?,
	sirenKey: string,
	layer: Handle?,
	layerKey: string,
	horn: Handle?,
	hornKey: string,
	extras: { [string]: Handle },
}

local voices: { [Model]: Voice } = {}
local accumulator = 0

-- Equal-power cross-fade weights and pitches of the bands for an rpm.
-- `refs` ascending. Pure.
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

-- RPM estimate for a car seen only through its speed (studs/s). Pure.
function VehicleAudioController.estimateRpm(def: VehicleCatalog.VehicleDef?, speed: number): number
	local idle, redline, top = 850, 6500, 160
	if def then
		local engine = (def.chassis :: any).engine
		idle = engine and engine.idle or idle
		redline = engine and engine.redline or redline
		top = math.max(def.topSpeed, 1)
	end
	local fraction = math.clamp(math.abs(speed) / top, 0, 1)
	if fraction < 0.02 then
		return idle
	end
	local gears = 6
	local within = (fraction * gears) % 1
	return idle + (redline - idle) * (0.35 + 0.6 * within)
end

local function localUserId(): number
	local player = Players.LocalPlayer
	return if player then player.UserId else -1
end

local function newHandle(voice: Voice, soundId: string, bus: string): Handle
	if voice.isLocal then
		return AudioController.play2D(soundId, bus)
	end
	return AudioController.attachLoop(voice.root, soundId, bus)
end

local function destroyVoice(voice: Voice)
	for _, band in voice.bands do
		band.handle.destroy()
	end
	for _, handle in { voice.siren, voice.layer, voice.horn } :: { Handle? } do
		if handle then
			handle.destroy()
		end
	end
	for _, handle in voice.extras do
		handle.destroy()
	end
	voices[voice.model] = nil
end

local function createVoice(model: Model, isLocal: boolean): Voice?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local vehicleId = model:GetAttribute(Attr.VehicleId)
	local def = if type(vehicleId) == "string" then VehicleCatalog.get(vehicleId) else nil
	local voice: Voice = {
		model = model,
		root = root,
		isLocal = isLocal,
		def = def,
		bands = {},
		siren = nil,
		sirenKey = "",
		layer = nil,
		layerKey = "",
		horn = nil,
		hornKey = "",
		extras = {},
	}
	if def then
		for _, band in VehicleAudioController.BANDS do
			local id = string.format("engine_%s_%s", def.audio, band)
			local _, entry = AudioController.resolve(id)
			local handle = newHandle(voice, id, "engine")
			if not handle.isNull then
				table.insert(
					voice.bands,
					{ handle = handle, ref = if entry and entry.refRpm then entry.refRpm else 3000 }
				)
				handle.setVolume(0)
				handle.play()
			end
		end
		table.sort(voice.bands, function(a: Band, b: Band): boolean
			return a.ref < b.ref
		end)
	end
	if isLocal then
		for _, id in { "tire_squeal", "wind", "road_rumble" } do
			local handle = AudioController.play2D(id, if id == "tire_squeal" then "engine" else "ambient")
			if not handle.isNull then
				handle.setVolume(0)
				handle.play()
				voice.extras[id] = handle
			end
		end
	end
	voices[model] = voice
	return voice
end

-- Replaces `current` with a loop of `soundId` (nil = silence) unless it is
-- already that sound. Returns the handle and its key.
local function swap(
	voice: Voice,
	current: Handle?,
	currentKey: string,
	soundId: string?,
	bus: string
): (Handle?, string)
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
	local handle = newHandle(voice, soundId, bus)
	if handle.isNull then
		return nil, key -- remember the key so a missing upload is not retried every frame
	end
	handle.play()
	return handle, key
end

local function updateSiren(voice: Voice)
	local model = voice.model
	local stage = model:GetAttribute(Attr.LightStage)
	local tone = model:GetAttribute(Attr.SirenTone)
	local set = model:GetAttribute("SirenSet")
	local setId = if type(set) == "string" then set else nil
	local sounding = type(stage) == "number"
		and stage >= GameConfig.LightStage.Code3
		and type(tone) == "string"
		and tone ~= "off"
	local soundId, speed, layerId = nil, 1, nil
	if sounding then
		soundId, speed, layerId = Sirens.soundFor(setId, tone :: string)
	end
	voice.siren, voice.sirenKey = swap(voice, voice.siren, voice.sirenKey, soundId, "siren")
	voice.layer, voice.layerKey = swap(voice, voice.layer, voice.layerKey, layerId, "siren")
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
	voice.horn, voice.hornKey = swap(voice, voice.horn, voice.hornKey, hornId, "siren")
	local siren = voice.siren
	if siren then
		siren.setPitch(speed)
		-- the air horn interrupts the siren
		siren.setVolume(if hornOn and sounding then VehicleAudioController.SIREN_DUCK else 1)
	end
end

local function updateEngine(voice: Voice)
	if #voice.bands == 0 then
		return
	end
	local rpm, throttle
	if voice.isLocal then
		local state = VehicleController.getState()
		rpm = if state then state.rpm else 900
		throttle = if state then state.throttle else 0
	else
		local ok, velocity = pcall(function(): Vector3
			return voice.root.AssemblyLinearVelocity
		end)
		local speed = if ok then velocity.Magnitude else 0
		rpm = VehicleAudioController.estimateRpm(voice.def, speed)
		throttle = 0.6
	end
	local refs: { number } = {}
	for index, band in voice.bands do
		refs[index] = band.ref
	end
	local weights, pitches = VehicleAudioController.bandMix(refs, rpm)
	local loudness = 0.55 + 0.45 * throttle
	for index, band in voice.bands do
		band.handle.setVolume(weights[index] * loudness)
		band.handle.setPitch(pitches[index])
	end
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

local function listenerPosition(): Vector3?
	local camera = workspace.CurrentCamera
	if camera then
		return camera.CFrame.Position
	end
	return nil
end

-- Creates / drops remote voices by distance and makes sure the local car has
-- one. Does not yield.
function VehicleAudioController.refresh()
	local me = localUserId()
	local localModel = VehicleController.getModel()
	if localModel and not voices[localModel] then
		createVoice(localModel, true)
	end
	local here = listenerPosition()
	for _, instance in CollectionService:GetTagged(GameConfig.Tags.PlayerVehicle) do
		if instance:IsA("Model") and instance ~= localModel and instance:GetAttribute(Attr.OwnerUserId) ~= me then
			local root = instance.PrimaryPart
			if root and here and instance.Parent then
				local distance = (root.CFrame.Position - here).Magnitude
				local voice = voices[instance]
				if not voice and distance <= VehicleAudioController.CREATE_RADIUS then
					createVoice(instance, false)
				elseif voice and distance > VehicleAudioController.DROP_RADIUS then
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

-- Per-frame driver (throttled to UPDATE_HZ). `dt` seconds; does not yield.
function VehicleAudioController.step(dt: number)
	accumulator += dt
	if accumulator < 1 / VehicleAudioController.UPDATE_HZ then
		return
	end
	accumulator = 0
	VehicleAudioController.refresh()
	for _, voice in voices do
		updateEngine(voice)
		updateSiren(voice)
		if voice.isLocal then
			updateLocalExtras(voice)
		end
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
	end)
	VehicleController.Exited:Connect(function()
		VehicleAudioController.refresh()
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
