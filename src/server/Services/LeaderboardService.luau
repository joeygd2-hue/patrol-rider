--!strict
--[[
	LeaderboardService — weekly and all-time boards on OrderedDataStores.

	Board ids and the key scheme are in Progression/Leaderboards: the week
	index (Monday 00:00 UTC) is part of the weekly store name, so a new week
	starts with an empty store and nothing has to be wiped.

	Writes
	  The player's own values live in the session-locked profile
	  (profile.boards[base] = { week, weekly, total }), so the profile is the
	  source of truth and an ordered-store write is a plain SetAsync of the
	  current value — idempotent, never double counted, no read needed.
	  submit() only updates the profile and marks the board dirty; dirty boards
	  are written at most once per WRITE_INTERVAL per player, when the player
	  leaves and when the server shuts down, and only while the OrderedWrite
	  request budget allows (otherwise they stay dirty for the next pass).

	Reads
	  GetLeaderboard(boardId) -> ok, entries, ownRank?. The top TOP_SIZE of a
	  store are cached for CACHE_TTL seconds; concurrent requests share one
	  read. Names come from players in the server or a cached
	  GetNameFromUserIdAsync.
]]

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local Leaderboards = require(Shared.Progression.Leaderboards)
local Types = require(Shared.Types)
local DataService = require(script.Parent.DataService)

local log = Log.scope("Leaderboard")

local Service = {}

local WRITE_INTERVAL = 60
local CACHE_TTL = 60
local TOP_SIZE = 50
local MAX_DIRTY_PER_FLUSH = 8

type CacheEntry = {
	fetchedAt: number,
	entries: { Types.LeaderboardEntry }?,
	loading: boolean,
}

local dirty: { [Player]: { [string]: boolean } } = {} -- base board id -> needs a write
local lastFlush: { [Player]: number } = {}
local cache: { [string]: CacheEntry } = {}
local names: { [number]: string } = {}

local function now(): number
	return os.time()
end

local function boardRecord(profile: any, base: string, week: number): any
	local record = profile.boards[base]
	if not record then
		record = { week = week, weekly = 0, total = 0 }
		profile.boards[base] = record
	elseif record.week ~= week then
		record.week = week
		record.weekly = 0
	end
	return record
end

local function writeBudget(): number
	local ok, budget = pcall(function(): number
		return DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedWrite)
	end)
	return if ok then budget else 0
end

-- Writes the player's dirty boards (weekly + all-time each). Yields.
local function flush(player: Player)
	local boards = dirty[player]
	local profile = DataService.getProfile(player)
	if not boards or not profile then
		return
	end
	lastFlush[player] = os.clock()
	local week = Leaderboards.weekIndex(now())
	local written = 0
	for base, _ in table.clone(boards) do
		if written >= MAX_DIRTY_PER_FLUSH or writeBudget() < 2 then
			break
		end
		local ref = Leaderboards.parse(base)
		local record = profile.boards[base]
		boards[base] = nil
		if not ref or not record then
			continue
		end
		written += 1
		local key = tostring(player.UserId)
		local ok, err = pcall(function()
			if record.week == week and record.weekly > 0 then
				local weekly: Leaderboards.BoardRef = { def = ref.def, base = ref.base, scope = "weekly" }
				DataStoreService:GetOrderedDataStore(Leaderboards.storeName(weekly, week)):SetAsync(key, record.weekly)
			end
			if record.total > 0 then
				local alltime: Leaderboards.BoardRef = { def = ref.def, base = ref.base, scope = "alltime" }
				DataStoreService:GetOrderedDataStore(Leaderboards.storeName(alltime, week)):SetAsync(key, record.total)
			end
		end)
		if not ok then
			log.warn("board %s write for %s failed: %s", base, player.Name, tostring(err))
			if dirty[player] then
				dirty[player][base] = true -- try again next pass
			end
		end
	end
end

local function nameOf(userId: number): string
	local player = Players:GetPlayerByUserId(userId)
	if player then
		names[userId] = player.DisplayName
		return player.DisplayName
	end
	local known = names[userId]
	if known then
		return known
	end
	local ok, name = pcall(function(): string
		return Players:GetNameFromUserIdAsync(userId)
	end)
	local result = if ok and type(name) == "string" then name else "Officer " .. tostring(userId)
	names[userId] = result
	return result
end

-- Reads (or returns the cached) top of a store. Yields. nil when the read failed.
local function readTop(storeName: string, ascending: boolean, def: Leaderboards.BoardDef): { Types.LeaderboardEntry }?
	local entry = cache[storeName]
	local clock = os.clock()
	if entry and entry.entries and clock - entry.fetchedAt < CACHE_TTL then
		return entry.entries
	end
	if entry and entry.loading then
		while entry.loading do
			task.wait(0.1)
		end
		return entry.entries
	end
	local current: CacheEntry = entry or { fetchedAt = 0, entries = nil, loading = false }
	cache[storeName] = current
	current.loading = true
	local ok, result = pcall(function(): { Types.LeaderboardEntry }
		local pages = DataStoreService:GetOrderedDataStore(storeName):GetSortedAsync(ascending, TOP_SIZE, 1, nil)
		local list: { Types.LeaderboardEntry } = {}
		for index, item in pages:GetCurrentPage() do
			local userId = tonumber(item.key) or 0
			table.insert(list, {
				rank = index,
				userId = userId,
				name = nameOf(userId),
				value = Leaderboards.decode(def, item.value),
			})
		end
		return list
	end)
	current.loading = false
	if not ok then
		log.warn("reading %s failed: %s", storeName, tostring(result))
		return current.entries -- stale is better than nothing
	end
	current.entries = result
	current.fetchedAt = os.clock()
	return result
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

-- Offers a value to a board ("arrests", "timeattack.loop_a", any scope
-- suffix is ignored: both weekly and all-time are updated). "sum" boards add
-- `value`; "best" boards keep the better result. Returns false for unknown
-- boards or without a profile. Does not yield; the write happens later.
function Service.submit(player: Player, boardId: string, value: number): boolean
	local ref = Leaderboards.parse(boardId)
	if not ref then
		return false
	end
	local encoded = Leaderboards.encode(ref.def, value)
	if encoded <= 0 then
		return false
	end
	local week = Leaderboards.weekIndex(now())
	local changed = false
	local ok = DataService.update(player, function(profile)
		local record = boardRecord(profile, ref.base, week)
		local weekly = Leaderboards.merge(ref.def, if record.weekly > 0 then record.weekly else nil, encoded)
		local total = Leaderboards.merge(ref.def, if record.total > 0 then record.total else nil, encoded)
		changed = weekly ~= record.weekly or total ~= record.total
		record.weekly = weekly
		record.total = total
	end)
	if ok and changed then
		local boards = dirty[player]
		if not boards then
			boards = {}
			dirty[player] = boards
		end
		boards[ref.base] = true
	end
	return ok
end

-- The player's own value on a board (decoded), weekly or all-time.
function Service.getOwn(player: Player, boardId: string): number?
	local ref = Leaderboards.parse(boardId)
	local profile = DataService.getProfile(player)
	if not ref or not profile then
		return nil
	end
	local record = profile.boards[ref.base]
	if not record then
		return nil
	end
	if ref.scope == "weekly" then
		if record.week ~= Leaderboards.weekIndex(now()) or record.weekly <= 0 then
			return nil
		end
		return Leaderboards.decode(ref.def, record.weekly)
	end
	return if record.total > 0 then Leaderboards.decode(ref.def, record.total) else nil
end

-- Top entries of a board and the asking player's position in them (nil when
-- outside the top). Yields. ok = false for unknown boards or a failed read
-- with nothing cached.
function Service.get(player: Player?, boardId: string): (boolean, { Types.LeaderboardEntry }?, number?)
	local ref = Leaderboards.parse(boardId)
	if not ref then
		return false, nil, nil
	end
	local storeName = Leaderboards.storeName(ref, Leaderboards.weekIndex(now()))
	local entries = readTop(storeName, Leaderboards.ascending(ref.def), ref.def)
	if not entries then
		return false, nil, nil
	end
	local ownRank: number? = nil
	if player then
		for _, entry in entries do
			if entry.userId == player.UserId then
				ownRank = entry.rank
				break
			end
		end
	end
	return true, entries, ownRank
end

-- Writes every dirty board of a player now. Yields.
function Service.flush(player: Player)
	flush(player)
end

-- Drops cached reads (tests, live ops).
function Service.clearCache()
	table.clear(cache)
end

function Service.Init(_self: any)
	Net.handle("GetLeaderboard", function(player: Player, boardId: string)
		return Service.get(player, boardId)
	end)
	DataService.ProfileReleasing:Connect(function(player: Player)
		-- Runs synchronously before the final save; the board writes go out on
		-- their own thread (the profile values are already final).
		task.spawn(flush, player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		task.defer(function()
			dirty[player] = nil
			lastFlush[player] = nil
		end)
	end)
end

function Service.Start(_self: any)
	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt: number)
		accumulator += dt
		if accumulator < 5 then
			return
		end
		accumulator = 0
		local clock = os.clock()
		for player, boards in dirty do
			if next(boards) ~= nil and clock - (lastFlush[player] or 0) >= WRITE_INTERVAL then
				task.spawn(flush, player)
			end
		end
	end)
end

return Service
