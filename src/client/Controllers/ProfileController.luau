--!strict
--[[
	ProfileController — the local player's latest Types.PublicProfile, and
	settings with optimistic updates.

	ProfileSync replaces the whole snapshot (the server sends full snapshots,
	≤ 4 Hz). setSetting validates the value with the same SettingsSchema the
	server uses, applies it locally at once, and queues it; queued changes are
	sent as one UpdateSettings patch at most every SEND_INTERVAL seconds (a
	dragged slider costs one remote call, not sixty). Until the server has
	answered, a change stays laid over incoming snapshots so a slider does not
	jump back; once a snapshot agrees, or ACK_TIMEOUT passes, the server's
	value wins (it may have clamped or refused the change).

	Low graphics starts on for phones and tablets (touch, no mouse): until the
	player has set it (`graphicsChosen`), getSetting("graphicsLow") answers for
	the device. The player's own choice always wins and is saved.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local SettingsSchema = require(Shared.Progression.SettingsSchema)
local Types = require(Shared.Types)

local ProfileController = {
	Priority = 10,
	-- (profile) after every snapshot and every local settings change.
	Changed = Signal.new() :: Signal.Signal<Types.PublicProfile>,
	-- (key, value) when the effective value of one setting changes.
	SettingChanged = Signal.new() :: Signal.Signal<string, any>,
}

local SEND_INTERVAL = 0.5
local ACK_TIMEOUT = 2

local current: Types.PublicProfile? = nil
local pending: { [string]: any } = {} -- changed locally, not sent yet
local inflight: { [string]: { value: any, sentAt: number } } = {} -- sent, not confirmed
local sendScheduled = false

local function effectiveSettings(): { [string]: any }?
	local profile = current
	return if profile then profile.settings :: any else nil
end

-- A phone or a tablet: touch and no mouse (a laptop with a touch screen has one).
local function isHandheld(): boolean
	local ok, handheld = pcall(function(): boolean
		return UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	end)
	return ok and handheld == true
end

local function flushPending()
	sendScheduled = false
	if next(pending) == nil then
		return
	end
	local patch = pending
	pending = {}
	local now = os.clock()
	for key, value in patch do
		inflight[key] = { value = value, sentAt = now }
	end
	Net.fire("UpdateSettings", patch)
end

-- The latest profile snapshot, or nil before the first ProfileSync. Read-only.
function ProfileController.get(): Types.PublicProfile?
	return current
end

-- The effective value of one setting (local changes included); the schema
-- default before the first snapshot.
function ProfileController.getSetting(key: string): any
	local settings = effectiveSettings()
	if key == "graphicsLow" and not (settings and settings.graphicsChosen) and isHandheld() then
		return true
	end
	if settings and settings[key] ~= nil then
		return settings[key]
	end
	local spec = SettingsSchema.specs[key]
	return if spec then spec.default else nil
end

-- Optimistic update: validates (numbers are clamped like on the server),
-- applies locally, fires Changed / SettingChanged and queues the change for
-- the server. Returns false (and does nothing) for an unknown key or an
-- unusable value. Does not yield.
function ProfileController.setSetting(key: string, value: any): boolean
	local ok, normalized = SettingsSchema.validate(key, value)
	if not ok then
		return false
	end
	local settings = effectiveSettings()
	if settings then
		local before = ProfileController.getSetting(key)
		settings[key] = normalized
		if key == "graphicsLow" then
			settings.graphicsChosen = true
		end
		if before ~= normalized then
			ProfileController.SettingChanged:Fire(key, normalized)
		end
		ProfileController.Changed:Fire(current :: Types.PublicProfile)
	end
	pending[key] = normalized
	if key == "graphicsLow" then
		pending.graphicsChosen = true
	end
	if not sendScheduled then
		sendScheduled = true
		task.delay(SEND_INTERVAL, flushPending)
	end
	return true
end

-- Applies a server snapshot (the ProfileSync handler).
function ProfileController.apply(profile: Types.PublicProfile)
	local previous = effectiveSettings()
	local settings = profile.settings :: any
	local now = os.clock()
	for key, entry in inflight do
		if settings[key] == entry.value or now - entry.sentAt > ACK_TIMEOUT then
			inflight[key] = nil
		else
			settings[key] = entry.value
		end
	end
	for key, value in pending do
		settings[key] = value
	end
	current = profile
	if previous then
		for key, value in settings do
			if previous[key] ~= value then
				ProfileController.SettingChanged:Fire(key, value)
			end
		end
	end
	ProfileController.Changed:Fire(profile)
end

function ProfileController.Init(_self: any)
	Net.on("ProfileSync", function(profile: Types.PublicProfile)
		ProfileController.apply(profile)
	end)
end

return ProfileController
