--!strict
--[[
	DataService — the only door to persistent player data.

	Storage is the vendored ProfileStore (Server/Vendor/ProfileStore, see its
	NOTICE): one DataStore key per player, session-locked so two servers can
	never both hold a profile, auto-saved every 5 minutes, saved and released
	when the player leaves and when the server shuts down (game:BindToClose),
	with final saves retried until they succeed. Nothing outside this file
	knows ProfileStore exists.

	Backends
	  "datastore"  live servers — always. Never falls back to memory.
	  "memory"     Studio / tests when GameConfig.Debug.MockDataInStudio is true
	               (the default): ProfileStore's in-memory twin, same code path,
	               nothing written to real DataStores (Studio shares production
	               stores, research/05 §6.4). With the flag off, Studio uses the
	               real stores when API access is enabled.

	Loading a profile (yields, per player)
	  1. datastore only: read the raw key; if something that is not a profile
	     envelope sits there, copy it to the quarantine store first (ProfileStore
	     would overwrite it).
	  2. start the session (retries with back-off; another server's lock is
	     requested, then taken over after ~40 s; gives up after LOAD_TIMEOUT).
	  3. ProfileSchema.load validates, clamps and migrates the data. Repaired or
	     corrupt data is copied to the quarantine store before the repaired /
	     fresh profile replaces it; data from a NEWER build is never loaded.
	  4. if any step fails the player is kicked with a clear message and
	     nothing is written — the game never runs on a profile it could not load.

	Clients only ever receive Types.PublicProfile snapshots (ProfileSync), sent
	at most 4 times a second per player after a change.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local Monetization = require(Shared.Config.Monetization)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local ProfileSchema = require(Shared.Progression.ProfileSchema)
local ProfileTemplate = require(Shared.Progression.ProfileTemplate)
local Types = require(Shared.Types)

-- Vendored, untyped (--!nocheck) module.
local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore.ProfileStore) :: any

export type Profile = ProfileTemplate.Profile
export type Backend = "memory" | "datastore"
export type FailReason = "load_failed" | "newer_version" | "quarantine_failed" | "session_lost" | "duplicate"

local log = Log.scope("Data")

local DataService = {
	Priority = 10,
	ProfileLoaded = Signal.new() :: Signal.Signal<Player, Profile>,
	-- Fired once, right before the final save of a session (leave, shutdown or
	-- another server taking over). Handlers must not yield; synchronous changes
	-- to the profile are still saved.
	ProfileReleasing = Signal.new() :: Signal.Signal<Player, Profile>,
	-- A player could not get (or keep) a profile and is being kicked.
	LoadFailed = Signal.new() :: Signal.Signal<Player, FailReason>,
}

-- DataStore names (max 50 characters). Bump the suffix only for a deliberate wipe.
DataService.STORE_NAME = "PlayerProfiles_v1"
DataService.QUARANTINE_STORE_NAME = "PlayerQuarantine_v1"
DataService.KEY_PREFIX = "u_"

local LOAD_TIMEOUT = 90 -- seconds before a player whose profile will not load is kicked
local SYNC_INTERVAL = 0.25 -- ProfileSync at most 4 Hz
local QUARANTINE_ATTEMPTS = 3

local KICK_MESSAGES: { [FailReason]: string } = {
	load_failed = "PATROLRIDER could not load your saved data, so you were removed to keep it safe. "
		.. "Nothing has been lost - please rejoin in a minute.",
	newer_version = "Your data was saved by a newer version of PATROLRIDER than this server runs. Please rejoin to get an up-to-date server.",
	quarantine_failed = "Your saved data could not be read safely and has been left untouched. Please rejoin; if this keeps happening, contact support.",
	session_lost = "Your data is now open on another server (did you join from a second device?). Please rejoin.",
	duplicate = "This account is already connected to this server.",
}

type Session = {
	player: Player,
	userId: number,
	state: "loading" | "active" | "released",
	handle: any?, -- ProfileStore profile object
	data: Profile?,
	info: ProfileSchema.SessionInfo,
	stampedAt: number, -- os.clock() of the last playtime stamp
	dirty: boolean,
	finalized: boolean,
	ending: boolean, -- this server asked for the session to end
}

local sessions: { [Player]: Session } = {}
local byUserId: { [number]: Session } = {}

local backend: Backend = "memory"
local store: any = nil -- ProfileStore store
local rawStore: DataStore? = nil -- same key space, for the envelope check
local quarantineStore: DataStore? = nil
local started = false

-- Quarantined copies when the backend is "memory" (Studio / tests): key -> record.
DataService.memoryQuarantine = {} :: { [string]: any }

--------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------

local function keyFor(userId: number): string
	return DataService.KEY_PREFIX .. tostring(userId)
end

local function usesDataStore(): boolean
	return backend == "datastore" and ProfileStore.DataStoreState == "Access"
end

-- Same test ProfileStore applies before it silently overwrites a key.
local function isEnvelope(value: any): boolean
	if type(value) ~= "table" then
		return false
	end
	if type(value.Data) == "table" and type(value.MetaData) == "table" and type(value.GlobalUpdates) == "table" then
		return true
	end
	return value.Data == nil and value.MetaData == nil and type(value.GlobalUpdates) == "table"
end

-- Keeps a copy of data that is about to be replaced. Yields. True when the copy is stored.
local function quarantine(userId: number, raw: any, reason: string, issues: { string }): boolean
	local record = {
		reason = reason,
		issues = issues,
		at = os.time(),
		gameVersion = GameConfig.Version,
		data = raw,
	}
	local key = tostring(userId) .. "_" .. tostring(os.time())
	local target = quarantineStore
	if not usesDataStore() or not target then
		DataService.memoryQuarantine[key] = ProfileSchema.deepCopy(record)
		return true
	end
	for attempt = 1, QUARANTINE_ATTEMPTS do
		local ok, err = pcall(function()
			target:SetAsync(key, record, { userId })
		end)
		if ok then
			return true
		end
		log.warn(
			"quarantine write %d/%d for %d did not go through: %s",
			attempt,
			QUARANTINE_ATTEMPTS,
			userId,
			tostring(err)
		)
		if attempt < QUARANTINE_ATTEMPTS then
			task.wait(2 ^ (attempt - 1))
		end
	end
	return false
end

-- Looks at the raw key before ProfileStore does. Returns false only when a
-- non-profile value was found and could NOT be copied away (loading must stop).
local function guardEnvelope(userId: number): boolean
	local source = rawStore
	if not usesDataStore() or not source then
		return true
	end
	local key = keyFor(userId)
	for attempt = 1, 2 do
		local ok, value = pcall(function()
			return (source:GetAsync(key))
		end)
		if ok then
			if value == nil or isEnvelope(value) then
				return true
			end
			log.error("key %s holds data that is not a profile; quarantining it", key)
			return quarantine(userId, value, "envelope", { "DataStore value is not a ProfileStore profile" })
		end
		if attempt < 2 then
			task.wait(1)
		end
	end
	-- The read keeps failing. Starting the session will fail the same way and
	-- retry on its own schedule, so there is nothing to guard yet.
	return true
end

-- Adds the time since the last stamp to the profile's playtime.
local function stamp(session: Session)
	local data = session.data
	if not data then
		return
	end
	local now = os.clock()
	data.playtime += math.max(0, now - session.stampedAt)
	data.lastSeenAt = os.time()
	session.stampedAt = now
end

-- Last chance to write to the profile: runs once, before the final save.
local function finalize(session: Session)
	if session.finalized then
		return
	end
	session.finalized = true
	local data = session.data
	if data then
		stamp(session)
		DataService.ProfileReleasing:Fire(session.player, data)
	end
end

local function forget(session: Session)
	if sessions[session.player] == session then
		sessions[session.player] = nil
	end
	if byUserId[session.userId] == session then
		byUserId[session.userId] = nil
	end
end

local function fail(session: Session, reason: FailReason)
	local player = session.player
	session.state = "released"
	forget(session)
	log.warn("profile of %s (%d) unavailable: %s", player.Name, session.userId, reason)
	DataService.LoadFailed:Fire(player, reason)
	if player.Parent ~= nil then
		player:Kick(KICK_MESSAGES[reason])
	end
end

-- ProfileStore ended the session (our own EndSession, shutdown, or another
-- server took the profile over).
local function onSessionEnd(session: Session)
	if session.state ~= "active" then
		return
	end
	finalize(session)
	session.state = "released"
	if session.ending or ProfileStore.IsClosing then
		forget(session)
		return
	end
	fail(session, "session_lost")
end

--------------------------------------------------------------------------
-- Load / release
--------------------------------------------------------------------------

local function load(session: Session)
	local player = session.player
	local userId = session.userId
	local began = os.clock()

	local function stillWanted(): boolean
		return session.state == "loading" and sessions[player] == session
	end

	-- In Studio ProfileStore first probes whether DataStores are reachable.
	while ProfileStore.DataStoreState == "NotReady" and stillWanted() do
		task.wait()
	end

	if not guardEnvelope(userId) then
		if stillWanted() then
			fail(session, "quarantine_failed")
		end
		return
	end
	if not stillWanted() then
		return
	end

	local handle: any = nil
	local ok, err = pcall(function()
		if backend == "memory" then
			handle = store.Mock:StartSessionAsync(keyFor(userId))
		else
			handle = store:StartSessionAsync(keyFor(userId), {
				-- Giving a Cancel function turns ProfileStore's own timeout off,
				-- so the deadline is enforced here.
				Cancel = function(): boolean
					return not stillWanted() or os.clock() - began > LOAD_TIMEOUT
				end,
			})
		end
	end)
	if not ok then
		log.error("StartSessionAsync for %d threw: %s", userId, tostring(err))
		handle = nil
	end

	if not stillWanted() then
		-- The player left while the profile was loading: hand it straight back.
		if handle then
			handle:EndSession()
		end
		return
	end
	if not handle then
		fail(session, "load_failed")
		return
	end

	handle:AddUserId(userId) -- GDPR: associate the key with the user

	local now = os.time()
	local result = ProfileSchema.load(handle.Data, now)
	if result.status == "newer" or not result.profile then
		log.error("profile of %d: %s", userId, result.issues[1] or "newer schema")
		handle:EndSession() -- Data untouched: saved back exactly as it was
		fail(session, "newer_version")
		return
	end
	if result.status == "corrupt" or result.status == "repaired" then
		log.warn("profile of %d is %s: %s", userId, result.status, table.concat(result.issues, "; "))
		local kept = quarantine(userId, handle.Data, result.status, result.issues)
		if not stillWanted() then
			handle:EndSession()
			return
		end
		if not kept and result.status == "corrupt" then
			handle:EndSession() -- nothing replaced, nothing lost
			fail(session, "quarantine_failed")
			return
		end
	elseif result.status == "migrated" then
		log.info("profile of %d migrated from version %d", userId, result.fromVersion or 0)
	end
	if not handle:IsActive() then
		fail(session, "session_lost")
		return
	end

	local data = result.profile
	data.sessions += 1
	data.lastSeenAt = now
	handle.Data = data

	session.handle = handle
	session.data = data
	session.stampedAt = os.clock()
	session.state = "active"
	session.dirty = true

	handle.OnSave:Connect(function()
		stamp(session)
	end)
	handle.OnLastSave:Connect(function()
		finalize(session)
	end)
	handle.OnSessionEnd:Connect(function()
		onSessionEnd(session)
	end)

	DataService.ProfileLoaded:Fire(player, data)
end

local function onPlayerAdded(player: Player)
	if sessions[player] then
		return
	end
	local userId = player.UserId
	local session: Session = {
		player = player,
		userId = userId,
		state = "loading",
		handle = nil,
		data = nil,
		info = { passes = {}, garageSlots = Monetization.GarageSlots.base },
		stampedAt = os.clock(),
		dirty = false,
		finalized = false,
		ending = false,
	}
	if byUserId[userId] then
		-- Cannot happen on Roblox (one connection per account per server), but a
		-- second session on the same key would be refused by ProfileStore anyway.
		sessions[player] = session
		fail(session, "duplicate")
		return
	end
	sessions[player] = session
	byUserId[userId] = session
	task.spawn(load, session)
end

local function onPlayerRemoving(player: Player)
	local session = sessions[player]
	if not session then
		return
	end
	if session.state == "active" and session.handle then
		session.ending = true
		-- Runs finalize() through OnLastSave, saves (retrying until it succeeds)
		-- and releases the session lock.
		session.handle:EndSession()
	end
	session.state = "released"
	forget(session)
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- The loaded profile, or nil while loading / after release. Treat as
-- read-only; change it through update().
function DataService.getProfile(player: Player): Profile?
	local session = sessions[player]
	if session and session.state == "active" then
		return session.data
	end
	return nil
end

-- Yields until the profile is loaded, the player is gone or the timeout
-- (default 20 s) passes. Returns the profile or nil.
function DataService.waitForProfile(player: Player, timeout: number?): Profile?
	local deadline = os.clock() + (timeout or 20)
	while true do
		local session = sessions[player]
		if not session then
			return nil
		end
		if session.state == "active" then
			return session.data
		end
		if os.clock() >= deadline then
			return nil
		end
		task.wait(0.1)
	end
end

-- Applies a mutation to the loaded profile, marks it for saving and schedules
-- a ProfileSync. Returns false (without calling `mutate`) when no profile is
-- loaded. `mutate` must not yield.
function DataService.update(player: Player, mutate: (profile: Profile) -> ()): boolean
	local session = sessions[player]
	if not session or session.state ~= "active" or not session.data then
		return false
	end
	session.dirty = true
	mutate(session.data)
	return true
end

-- Session-only facts shown in the public profile but never saved (game-pass
-- ownership can lapse, so it is looked up live by MonetizationService).
function DataService.setSessionInfo(player: Player, info: ProfileSchema.SessionInfo)
	local session = sessions[player]
	if session then
		session.info = { passes = table.clone(info.passes), garageSlots = info.garageSlots }
		session.dirty = true
	end
end

-- The snapshot the player's client is allowed to see, or nil while loading.
function DataService.getPublic(player: Player): Types.PublicProfile?
	local session = sessions[player]
	if session and session.state == "active" and session.data then
		return ProfileSchema.toPublic(session.data, session.info)
	end
	return nil
end

-- Forces saves until the last SUCCESSFULLY SAVED copy of the profile satisfies
-- `predicate` (e.g. "contains this purchase id"). Yields up to `timeout`
-- seconds (default 20). False when the data could not be made durable.
function DataService.persist(player: Player, predicate: (saved: Profile) -> boolean, timeout: number?): boolean
	local session = sessions[player]
	if not session or session.state ~= "active" or not session.handle then
		return false
	end
	local handle = session.handle
	local function durable(): boolean
		local saved = handle.LastSavedData
		if type(saved) ~= "table" then
			return false
		end
		local ok, result = pcall(predicate, saved)
		return ok and result == true
	end
	local deadline = os.clock() + (timeout or 20)
	local attempt = 0
	while session.state == "active" and handle:IsActive() do
		if durable() then
			return true
		end
		if os.clock() >= deadline then
			return false
		end
		attempt += 1
		handle:Save()
		local retryAt = math.min(deadline, os.clock() + math.min(2 ^ attempt, 8))
		while os.clock() < retryAt and session.state == "active" and not durable() do
			task.wait(0.1)
		end
	end
	return durable()
end

-- Which storage the service is using.
function DataService.getBackend(): Backend
	return backend
end

-- True while DataStores are failing repeatedly (ProfileStore's critical
-- state). Systems that start something expensive to undo — a purchase prompt —
-- can hold off.
function DataService.isDegraded(): boolean
	return ProfileStore.IsCriticalState == true
end

-- Sends ProfileSync to every player whose profile changed since the last
-- call. Driven from Heartbeat at 4 Hz.
function DataService.flush()
	for player, session in sessions do
		if session.dirty and session.state == "active" and session.data then
			session.dirty = false
			Net.send(player, "ProfileSync", ProfileSchema.toPublic(session.data, session.info))
		end
	end
end

function DataService.Init(_self: any)
	local inStudio = RunService:IsStudio()
	backend = if inStudio and GameConfig.Debug.MockDataInStudio then "memory" else "datastore"

	-- Empty template: defaults come from ProfileSchema.load, in one place.
	store = ProfileStore.New(DataService.STORE_NAME, {})
	if backend == "datastore" then
		local ok, err = pcall(function()
			rawStore = DataStoreService:GetDataStore(DataService.STORE_NAME)
			quarantineStore = DataStoreService:GetDataStore(DataService.QUARANTINE_STORE_NAME)
		end)
		if not ok then
			log.warn("DataStores are not reachable (%s)", tostring(err))
		end
	end
	log.info("backend: %s", backend)

	ProfileStore.OnOverwrite:Connect(function(storeName: string, key: string)
		log.error("ProfileStore replaced a non-profile value at %s/%s", storeName, key)
	end)
	ProfileStore.OnCriticalToggle:Connect(function(critical: boolean)
		if critical then
			log.error("DataStores are failing repeatedly; saves are being retried")
		else
			log.info("DataStores recovered")
		end
	end)

	Players.PlayerAdded:Connect(onPlayerAdded)
	Players.PlayerRemoving:Connect(onPlayerRemoving)
	Net.on("ClientReady", function(player: Player)
		local session = sessions[player]
		if session then
			session.dirty = true
		end
	end)
end

function DataService.Start(_self: any)
	if started then
		return
	end
	started = true
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator >= SYNC_INTERVAL then
			accumulator = 0
			DataService.flush()
		end
	end)
end

return DataService
