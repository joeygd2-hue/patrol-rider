--[[
	Backend — shared fixture for the backend specs (a Lune module, loaded with
	`t.load("specs/backend/support/Backend")` at the top of a spec).

		local world = Backend.start(t, { datastore = true, services = { "EconomyService" } })
		local player = world.join("Rookie", 501)
		world.Data.update(player, function(profile) profile.credits = 9000 end)

	It boots only the services a spec asks for (plus what they require), in the
	Loader's order (Init by Priority, then Start), on a fresh environment.

	options
	  datastore   true: use the persistent backend against the DataStore mock
	              (sets GameConfig.Debug.MockDataInStudio = false before load)
	  services    names under Server/Services to Init/Start; DataService is
	              always included
	  configure   function(env) run after the environment exists and before any
	              service module is required (seed stores, edit config tables)
]]

local Backend = {}

local SERVICES = "ServerScriptService/Server/Services/"
local SHARED = "ReplicatedStorage/Shared/"

function Backend.start(t: any, options: any): any
	local opts = options or {}
	local env = t.newEnv({ side = "server" })
	local world: any = { env = env }

	world.GameConfig = env.require(SHARED .. "Config/GameConfig")
	if opts.datastore then
		world.GameConfig.Debug.MockDataInStudio = false
	end
	if opts.configure then
		opts.configure(env)
	end

	env.require(SHARED .. "Core/Net").setup()
	-- Send analytics through the mock even though the harness reports Studio.
	world.Analytics = env.require(SERVICES .. "AnalyticsService")
	world.Analytics.sendInStudio = true

	local names = { "DataService" }
	for _, name in opts.services or {} do
		if not table.find(names, name) then
			table.insert(names, name)
		end
	end
	local loaded = {}
	for _, name in names do
		local module = env.require(SERVICES .. name)
		table.insert(
			loaded,
			{
				name = name,
				module = module,
				priority = if type(module.Priority) == "number" then module.Priority else 100,
			}
		)
		world[(string.gsub(name, "Service$", ""))] = module
	end
	table.sort(loaded, function(a: any, b: any): boolean
		if a.priority == b.priority then
			return a.name < b.name
		end
		return a.priority < b.priority
	end)
	for _, entry in loaded do
		if type(entry.module.Init) == "function" then
			entry.module.Init(entry.module)
		end
	end
	for _, entry in loaded do
		if type(entry.module.Start) == "function" then
			env.task.spawn(entry.module.Start, entry.module)
		end
	end
	env.flush()

	world.STORE = world.Data.STORE_NAME
	world.QUARANTINE = world.Data.QUARANTINE_STORE_NAME

	-- Loads a shared module from the place.
	function world.shared(name: string): any
		return env.require(SHARED .. name)
	end

	-- DataStore key of a user's profile.
	function world.key(userId: number): string
		return world.Data.KEY_PREFIX .. tostring(userId)
	end

	-- Adds a player and advances the clock until the profile is loaded (or
	-- `seconds`, default 2, have passed). Returns the player.
	function world.join(name: string?, userId: number?, seconds: number?): any
		local player = env.addPlayer(name, userId)
		local steps = math.ceil((seconds or 2) * 10)
		for _ = 1, steps do
			if world.Data.getProfile(player) then
				break
			end
			env.advance(0.1)
		end
		return player
	end

	-- Removes a player and lets the final save finish (`seconds`, default 1).
	function world.leave(player: any, seconds: number?)
		env.removePlayer(player)
		env.advance(0.1, math.ceil((seconds or 1) * 10))
	end

	-- A ProfileStore record as it sits in the DataStore. `lock` (optional) is
	-- { jobId = "...", sessionId = "...", lastUpdate = unix } for a session
	-- held by another server.
	function world.envelope(userId: number, data: any, lock: any): any
		local now = math.floor(env.serverTime())
		local meta: any = {
			ProfileCreateTime = now - 1000,
			SessionLoadCount = 1,
			LastUpdate = now,
			MetaTags = {},
		}
		if lock then
			meta.ActiveSession = { 0, lock.jobId or "other-server", lock.sessionId or "other-session" }
			meta.LastUpdate = lock.lastUpdate or now
			meta.SessionLoadCount = lock.loadCount or 1
		end
		return {
			Data = data,
			MetaData = meta,
			RobloxMetaData = {},
			UserIds = { userId },
			GlobalUpdates = { 0, {} },
		}
	end

	-- Plants a saved profile for a user (datastore backend).
	function world.seed(userId: number, data: any, lock: any)
		env.services.dataStores.set(world.STORE, world.key(userId), world.envelope(userId, data, lock))
	end

	-- The raw record saved for a user (nil when the key does not exist).
	function world.record(userId: number): any
		return env.services.dataStores.get(world.STORE, world.key(userId))
	end

	-- The profile data saved for a user.
	function world.saved(userId: number): any
		local record = world.record(userId)
		return record and record.Data
	end

	-- Quarantined copies for a user: { record, ... } (datastore backend).
	function world.quarantined(userId: number): { any }
		local found = {}
		for _, key in env.services.dataStores.keys(world.QUARANTINE) do
			if string.sub(key, 1, #tostring(userId) + 1) == tostring(userId) .. "_" then
				table.insert(found, env.services.dataStores.get(world.QUARANTINE, key))
			end
		end
		return found
	end

	-- A healthy current-version profile to seed, with optional overrides.
	function world.profile(overrides: any): any
		local Template = env.require(SHARED .. "Progression/ProfileTemplate")
		local profile = Template.new(math.floor(env.serverTime()) - 5000)
		for key, value in overrides or {} do
			profile[key] = value
		end
		return profile
	end

	return world
end

return Backend
