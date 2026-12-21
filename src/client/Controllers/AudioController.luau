--!strict
--[[
	AudioController — the runtime mixer on the Audio API (ARCHITECTURE §6.6).

	Buses: master, engine, siren, radio, ambient, ui. User volumes come from
	the *Volume settings; `duck(bus, factor)` lowers a bus temporarily (radio
	over engine, air horn over siren).

	  2D   AudioPlayer -> Wire -> AudioFader "Bus_<bus>" -> Wire -> AudioFader
	       "Bus_master" -> Wire -> AudioDeviceOutput        (all under SoundService)
	  3D   AudioPlayer -> Wire -> AudioFader (gain = bus x master x handle)
	       -> Wire -> AudioEmitter on the part; heard through the listener the
	       engine creates for SoundService.DefaultListenerLocation = Camera

	Sound ids come from Config/AudioManifest
	({ [id]: { asset, bus, loop, baseVolume, refRpm? } }) with uploaded ids
	overridden by Config/AssetRegistry.Sounds. An id whose asset is 0 / "" /
	missing has not been uploaded: every call for it is a silent no-op that
	creates no instance.

		AudioController.playUi(id)                       -- one-shot, ui bus
		AudioController.play2D(id, bus?) -> LoopHandle   -- 2D (radio, local car)
		AudioController.attachLoop(part, id, bus) -> LoopHandle
		AudioController.playAt(part, id, bus)            -- one-shot 3D
		AudioController.setBusVolume(bus, volume)
		AudioController.busInput(bus) -> AudioFader?     -- wire custom chains (radio TTS)
		AudioController.resolve(id) -> (asset?, entry?)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared.Config.AssetRegistry)
local Log = require(Shared.Core.Log)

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

export type LoopHandle = {
	setVolume: (volume: number) -> (),
	setPitch: (pitch: number) -> (),
	play: () -> (),
	stop: () -> (),
	destroy: () -> (),
	isNull: boolean,
	player: AudioPlayer?,
}

AudioController.BUSES = { "master", "engine", "siren", "radio", "ambient", "ui" }
local SETTING_FOR_BUS: { [string]: string } = {
	master = "masterVolume",
	engine = "engineVolume",
	siren = "sirenVolume",
	radio = "radioVolume",
	ambient = "ambientVolume",
	ui = "uiVolume",
}
local DUCK_RATE = 8 -- 1/s

local manifest: { [string]: Entry } = {}
local folder: Folder? = nil
local busFaders: { [string]: AudioFader } = {}
local busVolume: { [string]: number } = {}
local duckTarget: { [string]: number } = {}
local duckValue: { [string]: number } = {}
local gains3D: { [string]: { [AudioFader]: number } } = {} -- bus -> fader -> handle volume
local uiPlayers: { [string]: AudioPlayer } = {}
local stats = { created = 0, skipped = 0, plays = 0 }

for _, bus in AudioController.BUSES do
	busVolume[bus] = 1
	duckTarget[bus] = 1
	duckValue[bus] = 1
	gains3D[bus] = {}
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
end

-- Every manifest entry (read-only).
function AudioController.getManifest(): { [string]: Entry }
	return manifest
end

local function contentFor(asset: any): string?
	if type(asset) == "number" then
		if asset <= 0 or asset ~= asset then
			return nil
		end
		return "rbxassetid://" .. tostring(math.floor(asset))
	elseif type(asset) == "string" then
		if asset == "" or asset == "0" or asset == "rbxassetid://0" then
			return nil
		end
		if string.match(asset, "^%d+$") then
			return "rbxassetid://" .. asset
		end
		return asset
	end
	return nil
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

--------------------------------------------------------------------------
-- Graph helpers
--------------------------------------------------------------------------

local function wire(source: Instance, target: Instance, parent: Instance): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	w.Parent = parent
	return w
end

local function root(): Folder
	local existing = folder
	if existing and existing.Parent then
		return existing
	end
	local container = Instance.new("Folder")
	container.Name = "PatrolriderAudio"
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "Output"
	output.Parent = container
	local master = Instance.new("AudioFader")
	master.Name = "Bus_master"
	master.Parent = container
	wire(master, output, container)
	busFaders.master = master
	for _, bus in AudioController.BUSES do
		if bus ~= "master" then
			local fader = Instance.new("AudioFader")
			fader.Name = "Bus_" .. bus
			fader.Parent = container
			wire(fader, master, container)
			busFaders[bus] = fader
		end
	end
	container.Parent = SoundService
	folder = container
	return container
end

local function effective(bus: string): number
	return (busVolume[bus] or 1) * (duckValue[bus] or 1)
end

local function applyBus(bus: string)
	local fader = busFaders[bus]
	if fader then
		fader.Volume = effective(bus)
	end
	local master = effective("master")
	for gain, handleVolume in gains3D[bus] or {} do
		gain.Volume = handleVolume * effective(bus) * master
	end
	if bus == "master" then
		for other in gains3D do
			if other ~= "master" then
				for gain, handleVolume in gains3D[other] do
					gain.Volume = handleVolume * effective(other) * master
				end
			end
		end
	end
end

local NULL_HANDLE: LoopHandle = {
	setVolume = function() end,
	setPitch = function() end,
	play = function() end,
	stop = function() end,
	destroy = function() end,
	isNull = true,
	player = nil,
}

local function newPlayer(content: string, entry: Entry?, looping: boolean): AudioPlayer
	local player = Instance.new("AudioPlayer")
	player.Asset = content
	player.Looping = looping
	player.Volume = if entry and entry.baseVolume then entry.baseVolume else 1
	player.AutoLoad = true
	stats.created += 1
	return player
end

local function busOf(entry: Entry?, fallback: string?): string
	local bus = fallback or (entry and entry.bus) or "ui"
	return if busFaders[bus] or table.find(AudioController.BUSES, bus) then bus else "ui"
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Screen cue names -> manifest ids to try in order (the first uploaded one
-- plays). The Roblox-owned UI sounds in the manifest are always available,
-- so menus are audible before our own files are uploaded.
AudioController.UI_ALIASES = {
	click = { "click", "ui_roblox_click" },
	hover = { "hover" },
	confirm = { "confirm", "ui_roblox_click" },
	cancel = { "cancel", "click", "ui_roblox_click" },
	open = { "open", "ui_roblox_whoosh" },
	error = { "error", "ui_roblox_click" },
	warning = { "warning", "error", "ui_roblox_stinger" },
	toast = { "toast", "ui_roblox_notify" },
	offer = { "offer", "radio_alert", "ui_roblox_notify" },
	reward = { "reward", "ui_roblox_stinger" },
	purchase = { "purchase", "reward", "ui_roblox_stinger" },
	rank = { "rankup", "ui_roblox_stinger" },
	achievement = { "achievement", "rankup", "ui_roblox_stinger" },
	combo = { "combo", "reward", "ui_roblox_notify" },
	radar_lock = { "radar_beep", "ui_roblox_click" },
	radar_bolo = { "radar_alert", "ui_roblox_notify" },
} :: { [string]: { string } }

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

-- Plays a 2D one-shot on the ui bus ("click", "confirm", "error", "toast",
-- ...; see UI_ALIASES). Silent when nothing for the cue is uploaded.
function AudioController.playUi(name: string)
	local found = AudioController.uiSound(name)
	if not found then
		stats.skipped += 1
		return
	end
	local soundId: string = found
	local resolved, entry = AudioController.resolve(soundId)
	if not resolved then
		stats.skipped += 1
		return
	end
	local content: string = resolved
	local player = uiPlayers[soundId]
	if not player or player.Parent == nil then
		local container = root()
		player = newPlayer(content, entry, false)
		player.Name = "Ui_" .. soundId
		player.Parent = container
		wire(player, busFaders[busOf(entry, nil)] :: AudioFader, container)
		uiPlayers[soundId] = player
	end
	local p = player :: AudioPlayer
	p.TimePosition = 0
	p:Play()
	stats.plays += 1
end

-- A 2D sound routed through `bus` (default: the manifest's bus). Looping
-- follows the manifest. Returns a handle; a null handle when not uploaded.
function AudioController.play2D(soundId: string, bus: string?): LoopHandle
	local content, entry = AudioController.resolve(soundId)
	if not content then
		stats.skipped += 1
		return NULL_HANDLE
	end
	local container = root()
	local looping = entry ~= nil and entry.loop == true
	local player = newPlayer(content, entry, looping)
	player.Name = "Sfx_" .. soundId
	player.Parent = container
	local base = player.Volume
	local w = wire(player, busFaders[busOf(entry, bus)] :: AudioFader, container)
	local playing = false
	return {
		setVolume = function(volume: number)
			player.Volume = math.clamp(volume, 0, 10) * base
		end,
		setPitch = function(pitch: number)
			player.PlaybackSpeed = math.clamp(pitch, 0.05, 20)
		end,
		play = function()
			if not playing or not looping then
				playing = true
				if not looping then
					player.TimePosition = 0
				end
				player:Play()
				stats.plays += 1
			end
		end,
		stop = function()
			if playing then
				playing = false
				player:Stop()
			end
		end,
		destroy = function()
			playing = false
			w:Destroy()
			player:Destroy()
		end,
		isNull = false,
		player = player,
	}
end

-- A 3D loop (engine, siren, tyres) on `part`. Returns a LoopHandle; a null
-- handle that creates nothing when the sound is not uploaded.
function AudioController.attachLoop(part: BasePart, soundId: string, bus: string): LoopHandle
	local content, entry = AudioController.resolve(soundId)
	if not content then
		stats.skipped += 1
		return NULL_HANDLE
	end
	root()
	local busName = busOf(entry, bus)
	local player = newPlayer(content, entry, entry == nil or entry.loop ~= false)
	player.Name = "Loop_" .. soundId
	local base = player.Volume
	player.Volume = 1
	local gain = Instance.new("AudioFader")
	gain.Name = "Gain_" .. soundId
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "Emitter_" .. soundId
	emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode.InverseTapered
	emitter.DistanceAttenuationBounds = NumberRange.new(12, 600)
	player.Parent = part
	gain.Parent = part
	emitter.Parent = part
	local w1 = wire(player, gain, part)
	local w2 = wire(gain, emitter, part)
	local handleVolume = base
	gains3D[busName][gain] = handleVolume
	gain.Volume = handleVolume * effective(busName) * effective("master")
	local playing = false
	local destroyed = false
	return {
		setVolume = function(volume: number)
			if destroyed then
				return
			end
			handleVolume = math.clamp(volume, 0, 10) * base
			gains3D[busName][gain] = handleVolume
			gain.Volume = handleVolume * effective(busName) * effective("master")
		end,
		setPitch = function(pitch: number)
			if not destroyed then
				player.PlaybackSpeed = math.clamp(pitch, 0.05, 20)
			end
		end,
		play = function()
			if not playing and not destroyed then
				playing = true
				player:Play()
				stats.plays += 1
			end
		end,
		stop = function()
			if playing and not destroyed then
				playing = false
				player:Stop()
			end
		end,
		destroy = function()
			if destroyed then
				return
			end
			destroyed = true
			playing = false
			gains3D[busName][gain] = nil
			for _, item in { w2, w1, emitter, gain, player } :: { Instance } do
				item:Destroy()
			end
		end,
		isNull = false,
		player = player,
	}
end

-- A 3D one-shot at `part` (impacts, beeps); cleans itself up.
function AudioController.playAt(part: BasePart, soundId: string, bus: string)
	local handle = AudioController.attachLoop(part, soundId, bus)
	if handle.isNull then
		return
	end
	local player = handle.player :: AudioPlayer
	player.Looping = false
	handle.play()
	player.Ended:Once(function()
		handle.destroy()
	end)
	task.delay(10, handle.destroy) -- in case Ended never fires
end

-- User volume of one bus, 0..1.
function AudioController.setBusVolume(bus: string, volume: number)
	if busVolume[bus] == nil or volume ~= volume then
		return
	end
	local clamped = math.clamp(volume, 0, 1)
	local existing = folder
	if busVolume[bus] == clamped and existing and existing.Parent then
		return
	end
	busVolume[bus] = clamped
	root()
	applyBus(bus)
end

function AudioController.getBusVolume(bus: string): number
	return busVolume[bus] or 0
end

-- Temporarily scales a bus (1 = no duck); eased at DUCK_RATE.
function AudioController.duck(bus: string, factor: number)
	if duckTarget[bus] ~= nil then
		duckTarget[bus] = math.clamp(factor, 0, 1)
	end
end

-- The AudioFader a custom 2D chain should end in (e.g. radio TTS effects).
function AudioController.busInput(bus: string): AudioFader?
	root()
	return busFaders[bus]
end

-- Counters for tests and the report: instances created, skipped ids, plays.
function AudioController.stats(): { created: number, skipped: number, plays: number }
	return table.clone(stats)
end

-- Eases ducking. `dt` seconds; does not yield.
function AudioController.step(dt: number)
	local alpha = 1 - math.exp(-DUCK_RATE * dt)
	for bus, target in duckTarget do
		local current = duckValue[bus]
		if math.abs(current - target) > 1e-3 then
			duckValue[bus] = current + (target - current) * alpha
			applyBus(bus)
		elseif current ~= target then
			duckValue[bus] = target
			applyBus(bus)
		end
	end
end

local function readVolumes()
	for bus, key in SETTING_FOR_BUS do
		local value = ProfileController.getSetting(key)
		if type(value) == "number" then
			AudioController.setBusVolume(bus, value)
		end
	end
end

function AudioController.Init(_self: any)
	loadManifest()
end

function AudioController.Start(_self: any)
	readVolumes()
	ProfileController.SettingChanged:Connect(function(key: string, value: any)
		for bus, settingKey in SETTING_FOR_BUS do
			if settingKey == key and type(value) == "number" then
				AudioController.setBusVolume(bus, value)
			end
		end
	end)
	ProfileController.Changed:Connect(readVolumes)
	RunService.Heartbeat:Connect(AudioController.step)
end

return AudioController
