--!strict
--[[
	AudioController — the runtime mixer on the Audio API (ARCHITECTURE §6.6).
	The graph, bus levels, ducking, limiter and reverb zones live in
	Audio/Mixer (numbers in Config/AudioMix); scenes and music in this file.

	Sound ids come from Config/AudioManifest ({ [id]: { asset, bus, loop,
	baseVolume, refRpm? } }) with uploaded ids overridden by
	Config/AssetRegistry.Sounds. An id whose asset is 0 / "" / missing has not
	been uploaded: every call for it is a silent no-op that creates nothing.

		AudioController.playUi(cue)                            -- UI cue (UI_CUES), ui bus
		AudioController.playOneShot(id, bus?, volume?, pitch?) -- pooled 2D one-shot
		AudioController.play2D(id, bus?, target?) -> LoopHandle
		AudioController.attachLoop(part, id, bus, options?) -> LoopHandle      -- 3D
		AudioController.newEmitterGroup(part, bus, kind, lowpass?) -> EmitterGroup
		AudioController.playAt(part, id, bus, volume?, pitch?)                 -- 3D one-shot
		AudioController.setBusVolume(bus, volume) / getBusVolume(bus)
		AudioController.setDuck(source, active) / duck(bus, factor) / duckFor(source, bus, factor)
		AudioController.setScene(name) / setUiScene(name?)   -- "hub" | "drive" / "menu" | "loading"
		AudioController.getZone() / zoneAmount()             -- reverb zone under the camera
		AudioController.busInput(bus) -> AudioFader?         -- wire custom chains (radio TTS)
		AudioController.resolve(id) -> (asset?, entry?)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared.Config.AssetRegistry)
local AudioMix = require(Shared.Config.AudioMix)
local Log = require(Shared.Core.Log)

local Mixer = require(script.Parent.Audio.Mixer)
local Players = require(script.Parent.Audio.Players)
local Scenes = require(script.Parent.Audio.Scenes)
local Zones = require(script.Parent.Audio.Zones)
local ProfileController = require(script.Parent.ProfileController)

local log = Log.scope("Audio")

local AudioController = { Priority = 15 }

export type Entry = {
	asset: any,
	bus: string?,
	loop: boolean?,
	baseVolume: number?,
	refRpm: number?,
}

export type LoopHandle = Players.LoopHandle

export type EmitterGroup = {
	addLoop: (soundId: string) -> LoopHandle,
	setVolume: (volume: number) -> (),
	setLowpass: (hz: number) -> (),
	setTone: (low: number, mid: number, high: number) -> (), -- decibels
	destroy: () -> (),
	isNull: boolean,
}

AudioController.BUSES = AudioMix.BUSES
AudioController.ONESHOT_VOICES = 3 -- pooled players per one-shot id

local manifest: { [string]: Entry } = {}
local uiPlayers: { [string]: AudioPlayer } = {}
local oneShots: { [string]: { players: { AudioPlayer }, nextIndex: number } } = {}
local stats = Players.stats
local contentFor = Players.contentFor
local wire = Players.wire
local handleFor = Players.handleFor
local NULL_HANDLE = Players.NULL_HANDLE

local function newPlayer(content: string, entry: Entry?, looping: boolean): AudioPlayer
	return Players.newPlayer(content, if entry then entry.baseVolume else nil, looping)
end

--------------------------------------------------------------------------
-- Manifest
--------------------------------------------------------------------------

-- Accepts the manifest as a map, or a module with a `sounds` table.
local function normalize(raw: any): { [string]: Entry }
	local out: { [string]: Entry } = {}
	if type(raw) ~= "table" then
		return out
	end
	local source = if type(raw.sounds) == "table" then raw.sounds else raw
	for id, entry in source do
		if type(id) == "string" and type(entry) == "table" and entry.asset ~= nil then
			out[id] = entry
		end
	end
	return out
end

local function loadManifest()
	local module = Shared.Config:FindFirstChild("AudioManifest")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(require, module)
		if ok then
			manifest = normalize(result)
		else
			log.warn("AudioManifest failed to load: %s", tostring(result))
		end
	end
end

-- Replaces the manifest (tests, or a manifest delivered later).
function AudioController.setManifest(raw: any)
	manifest = normalize(raw)
	table.clear(uiPlayers)
	table.clear(oneShots)
	Scenes.reset()
end

-- Every manifest entry (read-only).
function AudioController.getManifest(): { [string]: Entry }
	return manifest
end

-- Content id for a sound id (AssetRegistry first, then the manifest), or nil
-- when it has not been uploaded; plus the manifest entry.
function AudioController.resolve(soundId: string): (string?, Entry?)
	local entry = manifest[soundId]
	local registered = AssetRegistry.get("Sounds", soundId)
	if registered then
		return contentFor(registered), entry
	end
	if entry then
		return contentFor(entry.asset), entry
	end
	return nil, nil
end

-- True when the sound can actually play.
function AudioController.isAvailable(soundId: string): boolean
	return (AudioController.resolve(soundId)) ~= nil
end

local function busOf(entry: Entry?, fallback: string?): string
	local bus = fallback or (entry and entry.bus) or "ui"
	return if Mixer.hasBus(bus) then bus else "ui"
end

-- A 2D sound of `content` into `target` (a bus fader or a custom chain input).
local function play2DContent(
	content: string,
	entry: Entry?,
	name: string,
	target: Instance,
	looping: boolean
): LoopHandle
	local container = Mixer.root()
	local player = newPlayer(content, entry, looping)
	player.Name = "Sfx_" .. name
	player.Parent = container
	local w = wire(player, target, container)
	return handleFor(player, looping, { player, w })
end

--------------------------------------------------------------------------
-- Public API: 2D
--------------------------------------------------------------------------

-- UI cue names -> manifest ids to try in order (the first uploaded one plays).
-- The Roblox-owned UI sounds are always available, so menus are audible
-- before our own files are uploaded. UI_CUES lists the names for the UI.
AudioController.UI_ALIASES = {
	click = { "click", "ui_roblox_click" },
	hover = { "hover" },
	tab = { "tab", "hover", "click", "ui_roblox_click" },
	confirm = { "confirm", "ui_roblox_click" },
	cancel = { "cancel", "click", "ui_roblox_click" },
	back = { "cancel", "click", "ui_roblox_click" },
	open = { "open", "ui_roblox_whoosh" },
	close = { "close", "cancel", "ui_roblox_whoosh" },
	error = { "error", "ui_roblox_click" },
	warning = { "warning", "error", "ui_roblox_stinger" },
	toast = { "toast", "ui_roblox_notify" },
	notify = { "toast", "ui_roblox_notify" },
	offer = { "offer", "radio_alert", "ui_roblox_notify" },
	reward = { "reward", "ui_roblox_stinger" },
	coins = { "coins", "reward", "ui_roblox_stinger" },
	purchase = { "purchase", "reward", "ui_roblox_stinger" },
	rank = { "rankup", "ui_roblox_stinger" },
	levelup = { "rankup", "ui_roblox_stinger" },
	achievement = { "achievement", "rankup", "ui_roblox_stinger" },
	combo = { "combo", "reward", "ui_roblox_notify" },
	countdown = { "countdown", "click", "ui_roblox_click" },
	go = { "go", "confirm", "ui_roblox_click" },
	radar_lock = { "radar_beep", "ui_roblox_click" },
	radar_bolo = { "radar_alert", "ui_roblox_notify" },
} :: { [string]: { string } }

-- Every UI cue name the UI may pass to playUi.
AudioController.UI_CUES = {} :: { string }
for name in AudioController.UI_ALIASES do
	table.insert(AudioController.UI_CUES, name)
end
table.sort(AudioController.UI_CUES)

-- The manifest id a UI cue resolves to (first available alias), or nil.
function AudioController.uiSound(name: string): string?
	local candidates = AudioController.UI_ALIASES[name]
	if candidates then
		for _, id in candidates do
			if AudioController.isAvailable(id) then
				return id
			end
		end
		return nil
	end
	return if AudioController.isAvailable(name) then name else nil
end

-- Plays a UI cue ("click", "confirm", "error", "reward", "levelup", "notify",
-- ...; see UI_CUES) on the ui bus. Silent when nothing for it is uploaded.
function AudioController.playUi(name: string)
	local found = AudioController.uiSound(name)
	if not found then
		stats.skipped += 1
		return
	end
	local soundId: string = found
	local content, entry = AudioController.resolve(soundId)
	if not content then
		stats.skipped += 1
		return
	end
	local player = uiPlayers[soundId]
	if not player or player.Parent == nil then
		local container = Mixer.root()
		player = newPlayer(content, entry, false)
		player.Name = "Ui_" .. soundId
		player.Parent = container
		wire(player, Mixer.busInput(busOf(entry, nil)) :: AudioFader, container)
		uiPlayers[soundId] = player
	end
	local p = player :: AudioPlayer
	p.TimePosition = 0
	p:Play()
	stats.plays += 1
end

-- A pooled 2D one-shot (pops, impacts, blow-off) on `bus` (default: the
-- manifest's) at `volume` x base volume and `pitch`. Overlapping plays of the
-- same id round-robin over ONESHOT_VOICES players. Silent when not uploaded.
function AudioController.playOneShot(soundId: string, bus: string?, volume: number?, pitch: number?)
	local content, entry = AudioController.resolve(soundId)
	if not content then
		stats.skipped += 1
		return
	end
	local busName = busOf(entry, bus)
	local key = soundId .. "@" .. busName
	local pool = oneShots[key]
	if not pool then
		pool = { players = {}, nextIndex = 1 }
		oneShots[key] = pool
	end
	local index = pool.nextIndex
	pool.nextIndex = index % AudioController.ONESHOT_VOICES + 1
	local player = pool.players[index]
	if not player or player.Parent == nil then
		local container = Mixer.root()
		local created = newPlayer(content, entry, false)
		created.Name = "Shot_" .. soundId
		created.Parent = container
		wire(created, Mixer.busInput(busName) :: AudioFader, container)
		pool.players[index] = created
		player = created
	end
	local p = player :: AudioPlayer
	local base = if entry and entry.baseVolume then entry.baseVolume else 1
	p.Volume = math.clamp((volume or 1) * base, 0, 10)
	p.PlaybackSpeed = math.clamp(pitch or 1, 0.05, 20)
	p.TimePosition = 0
	p:Play()
	stats.plays += 1
end

-- A 2D sound routed through `bus` (default: the manifest's bus) or into
-- `target` (a custom chain input, e.g. the local engine's filters). Looping
-- follows the manifest. Returns a handle; a null handle when not uploaded.
function AudioController.play2D(soundId: string, bus: string?, target: Instance?): LoopHandle
	local content, entry = AudioController.resolve(soundId)
	if not content then
		stats.skipped += 1
		return NULL_HANDLE
	end
	local looping = entry ~= nil and entry.loop == true
	local into = target or Mixer.busInput(busOf(entry, bus)) :: AudioFader
	return play2DContent(content, entry, soundId, into, looping)
end

--------------------------------------------------------------------------
-- Public API: 3D
--------------------------------------------------------------------------

-- A 3D emitter on `part` that several loops share (one car's engine layers,
-- or its siren and horn). `kind` picks the distance bounds
-- (AudioMix.EMITTER_BOUNDS: "engine", "siren", "horn", "effects"); `lowpass`
-- adds air absorption (setLowpass). Loops added later are null handles when
-- their sound is not uploaded.
function AudioController.newEmitterGroup(part: BasePart, bus: string, kind: string, lowpass: boolean?): EmitterGroup
	local group = Mixer.newGroup(part, bus, kind, lowpass)
	local handles: { LoopHandle } = {}
	local destroyed = false
	return {
		addLoop = function(soundId: string): LoopHandle
			local content, entry = AudioController.resolve(soundId)
			if not content or destroyed then
				stats.skipped += 1
				return NULL_HANDLE
			end
			local player = newPlayer(content, entry, entry == nil or entry.loop ~= false)
			player.Name = "Loop_" .. soundId
			player.Parent = part
			local w = wire(player, group.gain, part)
			local handle = handleFor(player, player.Looping, { player, w })
			table.insert(handles, handle)
			return handle
		end,
		setVolume = function(volume: number)
			Mixer.setGroupVolume(group, volume)
		end,
		setLowpass = function(hz: number)
			local filter = group.filter
			if filter and not destroyed then
				filter.Frequency = math.clamp(hz, 200, 20000)
			end
		end,
		setTone = function(low: number, mid: number, high: number)
			Mixer.setGroupTone(group, low, mid, high)
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			for _, handle in handles do
				handle.destroy()
			end
			Mixer.destroyGroup(group)
		end,
		isNull = false,
	}
end

-- A 3D loop (one sound) on `part`. `options.kind` picks distance bounds
-- (default: the bus name), `options.lowpass` adds air absorption. Returns a
-- LoopHandle; a null handle that creates nothing when the sound is not uploaded.
function AudioController.attachLoop(
	part: BasePart,
	soundId: string,
	bus: string,
	options: { kind: string?, lowpass: boolean? }?
): LoopHandle
	if not AudioController.isAvailable(soundId) then
		stats.skipped += 1
		return NULL_HANDLE
	end
	local _, entry = AudioController.resolve(soundId)
	local busName = busOf(entry, bus)
	local group = AudioController.newEmitterGroup(
		part,
		busName,
		(options and options.kind) or busName,
		options and options.lowpass
	)
	local inner = group.addLoop(soundId)
	local handle = table.clone(inner)
	handle.destroy = group.destroy
	return handle
end

-- A 3D one-shot at `part` (impacts, beeps); cleans itself up.
function AudioController.playAt(part: BasePart, soundId: string, bus: string, volume: number?, pitch: number?)
	local handle = AudioController.attachLoop(part, soundId, bus)
	if handle.isNull then
		return
	end
	local player = handle.player :: AudioPlayer
	player.Looping = false
	handle.setVolume(volume or 1)
	handle.setPitch(pitch or 1)
	handle.play()
	player.Ended:Once(function()
		handle.destroy()
	end)
	task.delay(10, handle.destroy) -- in case Ended never fires
end

--------------------------------------------------------------------------
-- Public API: buses and ducking
--------------------------------------------------------------------------

-- User volume of one bus, 0..1 (master, engine, effects, siren, radio, ambient, music, ui).
function AudioController.setBusVolume(bus: string, volume: number)
	if not Mixer.hasBus(bus) or volume ~= volume then
		return
	end
	Mixer.root()
	Mixer.setUserVolume(bus, volume)
end

function AudioController.getBusVolume(bus: string): number
	return Mixer.getUserVolume(bus)
end

-- Temporarily scales a bus (1 = no duck); eased by the mixer. Kept for older
-- callers; prefer duckFor / setDuck.
function AudioController.duck(bus: string, factor: number)
	Mixer.duck("legacy", bus, factor)
end

-- `source` scales `bus` by `factor` until called again with 1.
function AudioController.duckFor(source: string, bus: string, factor: number)
	Mixer.duck(source, bus, factor)
end

-- Turns a ducking source of AudioMix.DUCK on or off ("radio", "siren", "horn", "menu").
function AudioController.setDuck(source: string, active: boolean)
	Mixer.setDuckSource(source, active)
end

-- Heard from inside the car (cockpit view): the highs stay outside.
function AudioController.setCabin(inside: boolean)
	Mixer.setCabin(inside)
end

-- The AudioFader a custom 2D chain should end in (e.g. radio TTS effects).
function AudioController.busInput(bus: string): AudioFader?
	return Mixer.busInput(bus)
end

-- The folder under SoundService that holds the graph (parent custom 2D chains here).
function AudioController.root(): Folder
	return Mixer.root()
end

-- Reverb zone under the camera ("open", "underpass", "tunnel", "garage").
function AudioController.getZone(): string
	return Mixer.getZone()
end

-- 0..1: how far the current zone's reverb has faded in.
function AudioController.zoneAmount(): number
	return Mixer.zoneAmount()
end

-- Forces a zone (tests, scripted scenes); the probe takes over when its reading changes.
function AudioController.setZone(name: string)
	Mixer.setZone(name)
end

-- Counters for tests and the report: instances created, skipped ids, plays.
function AudioController.stats(): { created: number, skipped: number, plays: number }
	return table.clone(stats)
end

--------------------------------------------------------------------------
-- Scenes: music and ambience beds (Audio/Scenes)
--------------------------------------------------------------------------

-- The world scene: "hub" (on foot) or "drive" (in a car). VehicleAudioController sets it.
function AudioController.setScene(name: string)
	Scenes.setWorld(name)
end

-- A UI scene over the world ("menu", "loading"), or nil to return to the world.
-- The UI calls this when the main menu / loading screen opens and closes.
function AudioController.setUiScene(name: string?)
	Scenes.setUi(name)
end

-- The scene playing now (UI scene first).
function AudioController.getScene(): string
	return Scenes.current()
end

-- Music / ambience beds playing now (tests): { key, gain, target }.
function AudioController.beds(): { { key: string, gain: number, target: number } }
	return Scenes.beds()
end

--------------------------------------------------------------------------
-- Lifecycle
--------------------------------------------------------------------------

local probeTimer = 0
local lastProbe = "open"

-- Eases ducks, reverb and scene beds; probes the reverb zone. `dt` seconds;
-- does not yield.
function AudioController.step(dt: number)
	Mixer.step(dt)
	Scenes.step(dt)
	probeTimer += dt
	if probeTimer >= 1 / AudioMix.PROBE.hz then
		probeTimer = 0
		Scenes.pollRain()
		local camera = Workspace.CurrentCamera
		if camera then
			local reading = Zones.classify(camera.CFrame)
			if reading ~= lastProbe then
				lastProbe = reading
				Mixer.setZone(reading)
			end
		end
	end
end

local function readVolumes()
	for bus, key in AudioMix.SETTING_FOR_BUS do
		local value = ProfileController.getSetting(key)
		if type(value) == "number" then
			AudioController.setBusVolume(bus, value)
		end
	end
end

function AudioController.Init(_self: any)
	loadManifest()
	Scenes.bind({
		play2D = function(soundId: string, bus: string): Scenes.Loop
			return AudioController.play2D(soundId, bus)
		end,
		playAsset = function(assetId: number, name: string, bus: string): Scenes.Loop
			local entry: Entry = { asset = assetId, bus = bus, loop = true, baseVolume = 1 }
			local content = contentFor(assetId)
			if not content then
				return NULL_HANDLE
			end
			return play2DContent(content, entry, name, Mixer.busInput(busOf(entry, bus)) :: AudioFader, true)
		end,
	})
end

function AudioController.Start(_self: any)
	Mixer.root()
	readVolumes()
	ProfileController.SettingChanged:Connect(function(key: string, value: any)
		for bus, settingKey in AudioMix.SETTING_FOR_BUS do
			if settingKey == key and type(value) == "number" then
				AudioController.setBusVolume(bus, value)
			end
		end
	end)
	ProfileController.Changed:Connect(readVolumes)
	Scenes.apply()
	RunService.Heartbeat:Connect(AudioController.step)
end

return AudioController
