--!strict
--[[
	Scenes — music and ambience beds (Config/AudioMix.SCENES / MUSIC / RAIN).

	A world scene ("hub" on foot, "drive" in a car) and an optional UI scene
	over it ("menu", "loading"). Each scene names a music slot and / or an
	ambience loop; switching cross-fades over SCENE_FADE seconds. A music slot
	plays its Creator Store track when `creatorStoreId` is set, else the
	original fallback loop. The rain bed follows workspace attribute Wetness.

	AudioController owns this module and binds its 2D players at Init, so
	there is no require cycle. Does not yield.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMix = require(Shared.Config.AudioMix)

local Mixer = require(script.Parent.Mixer)

local Scenes = {}

export type Loop = {
	setVolume: (volume: number) -> (),
	play: () -> (),
	destroy: () -> (),
	isNull: boolean,
}

export type Api = {
	play2D: (soundId: string, bus: string) -> Loop, -- a manifest sound (null handle when not uploaded)
	playAsset: (assetId: number, name: string, bus: string) -> Loop, -- a looping Roblox asset id
}

type Bed = { handle: Loop, gain: number, target: number, key: string, volume: number }

local api: Api? = nil
local worldScene = "hub"
local uiScene: string? = nil
local musicBeds: { Bed } = {}
local ambienceBeds: { Bed } = {}
local rainBed: Bed? = nil

-- Gives the module its players (AudioController at Init).
function Scenes.bind(players: Api)
	api = players
end

-- A music slot's loop: the Creator Store track when configured, else the fallback.
local function musicLoop(key: string): (Loop?, number)
	local players = api
	local slot = AudioMix.MUSIC[key]
	if not players or not slot then
		return nil, 1
	end
	if slot.creatorStoreId > 0 then
		return players.playAsset(slot.creatorStoreId, "music_" .. key, "music"), slot.volume
	end
	return players.play2D(slot.fallback, "music"), slot.volume
end

local function ambienceLoop(id: string): (Loop?, number)
	local players = api
	if not players then
		return nil, 1
	end
	return players.play2D(id, "ambient"), 1
end

local function switchBed(beds: { Bed }, key: string?, make: (string) -> (Loop?, number))
	for _, bed in beds do
		bed.target = if bed.key == key then 1 else 0
	end
	if not key then
		return
	end
	for _, bed in beds do
		if bed.key == key then
			return
		end
	end
	local handle, volume = make(key)
	if not handle or handle.isNull then
		return
	end
	handle.setVolume(0)
	handle.play()
	table.insert(beds, { handle = handle, gain = 0, target = 1, key = key, volume = volume })
end

-- Re-applies the current scene (after a scene change or a new manifest).
function Scenes.apply()
	local scene = AudioMix.SCENES[uiScene or worldScene]
	switchBed(musicBeds, if scene then scene.music else nil, musicLoop)
	switchBed(ambienceBeds, if scene then scene.ambience else nil, ambienceLoop)
end

-- The world scene: "hub" (on foot) or "drive" (in a car).
function Scenes.setWorld(name: string)
	if AudioMix.SCENES[name] == nil then
		return
	end
	worldScene = name
	Mixer.setDuckSource("menu", uiScene == "menu" and worldScene == "drive")
	Scenes.apply()
end

-- A UI scene over the world ("menu", "loading"), or nil for the world scene.
function Scenes.setUi(name: string?)
	if name ~= nil and AudioMix.SCENES[name] == nil then
		return
	end
	uiScene = name
	Mixer.setDuckSource("menu", name == "menu" and worldScene == "drive")
	Scenes.apply()
end

-- The scene playing now (UI scene first).
function Scenes.current(): string
	return uiScene or worldScene
end

local function stepBeds(beds: { Bed }, dt: number)
	local rate = dt / math.max(AudioMix.SCENE_FADE, 1e-3)
	for index = #beds, 1, -1 do
		local bed = beds[index]
		if bed.gain < bed.target then
			bed.gain = math.min(bed.target, bed.gain + rate)
		elseif bed.gain > bed.target then
			bed.gain = math.max(bed.target, bed.gain - rate)
		end
		bed.handle.setVolume(bed.gain * bed.volume)
		if bed.gain <= 0 and bed.target <= 0 then
			bed.handle.destroy()
			table.remove(beds, index)
		end
	end
end

-- Reads workspace Wetness and starts the rain bed when it is first needed.
function Scenes.pollRain()
	local wetness = Workspace:GetAttribute("Wetness")
	local amount = if type(wetness) == "number" then math.clamp(wetness, 0, 1) else 0
	local bed = rainBed
	local players = api
	if amount > 0.02 and not bed and players then
		local handle = players.play2D(AudioMix.RAIN.sound, "ambient")
		if handle.isNull then
			return
		end
		handle.setVolume(0)
		handle.play()
		local created: Bed =
			{ handle = handle, gain = 0, target = amount, key = AudioMix.RAIN.sound, volume = AudioMix.RAIN.gain }
		rainBed = created
		bed = created
	end
	if bed then
		bed.target = amount
	end
end

-- Eases every bed. `dt` seconds.
function Scenes.step(dt: number)
	stepBeds(musicBeds, dt)
	stepBeds(ambienceBeds, dt)
	local bed = rainBed
	if bed then
		bed.gain += (bed.target - bed.gain) * math.min(1, dt)
		bed.handle.setVolume(bed.gain * bed.volume)
	end
end

-- Beds playing now (tests): { key, gain, target }.
function Scenes.beds(): { { key: string, gain: number, target: number } }
	local out = {}
	for _, list in { musicBeds, ambienceBeds } do
		for _, bed in list do
			table.insert(out, { key = bed.key, gain = bed.gain, target = bed.target })
		end
	end
	return out
end

-- Stops every bed (a new manifest replaces the sounds).
function Scenes.reset()
	for _, list in { musicBeds, ambienceBeds } do
		for _, bed in list do
			bed.handle.destroy()
		end
		table.clear(list)
	end
	if rainBed then
		rainBed.handle.destroy()
		rainBed = nil
	end
end

return Scenes
