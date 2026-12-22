--[[
	Services — in-memory mocks of the Roblox cloud services the backend uses.

	Registered through Env.extend (see runSpec.luau). Every mock lives on the
	virtual clock, starts empty for each `t.newEnv()`, and exposes a control
	surface on `env.services` so a spec can seed data, inject failures and
	latency, and read back what the game did:

		env.services.dataStores    DataStoreService (standard + ordered)
		env.services.memoryStores  MemoryStoreService (sorted map, hash map)
		env.services.messaging     MessagingService (loopback pub/sub)
		env.services.marketplace   MarketplaceService (passes, products, receipts)
		env.services.analytics     AnalyticsService (records every Log* call)
		env.services.text          TextService (filter with a bad-word list)
		env.services.badges        BadgeService
		env.services.policy        PolicyService
		env.services.shutdown()    runs the game:BindToClose callbacks

	The mocks are strict on purpose: wrong argument types, non-serialisable
	values, a yielding UpdateAsync transform or an enum passed where the API
	wants a string all throw, so the specs catch API misuse that Studio would
	only reveal at runtime. Signatures follow research/05 §6, §7, §8, §13.

	Authoring guide: tests/README.md ("Service mocks").
]]

local serde = require("@lune/serde")

local Services = {}

local ACCESS_ERROR = "403: Cannot write to DataStore from Studio if API access is not enabled."
local SERVICE_ERROR = "502: API Services rejected request with error. HTTP 500 (Internal Server Error)"

local ctx: any = nil
local S: any = nil -- mock state, rebuilt for every environment

--------------------------------------------------------------------------
-- Helpers
--------------------------------------------------------------------------

local function deepCopy(value: any): any
	if type(value) ~= "table" then
		return value
	end
	local copy = {}
	for key, item in value do
		copy[key] = deepCopy(item)
	end
	return copy
end

-- Returns a reason when a value could not be stored in a DataStore (it must be
-- JSON-safe: no NaN/inf, no userdata or functions, no mixed or holey tables).
local function storableError(value: any, path: string, depth: number): string?
	local kind = type(value)
	if kind == "nil" or kind == "boolean" then
		return nil
	elseif kind == "string" then
		if utf8.len(value) == nil then
			return path .. ": string is not valid UTF-8"
		end
		return nil
	elseif kind == "number" then
		if value ~= value or value == math.huge or value == -math.huge then
			return path .. ": NaN / inf cannot be stored"
		end
		return nil
	elseif kind == "table" then
		if depth > 48 then
			return path .. ": table is too deep or cyclic"
		end
		local numeric, named = 0, 0
		for key, item in value do
			if type(key) == "number" then
				numeric += 1
			elseif type(key) == "string" then
				named += 1
			else
				return path .. ": key of type " .. typeof(key) .. " cannot be stored"
			end
			local reason = storableError(item, path .. "." .. tostring(key), depth + 1)
			if reason then
				return reason
			end
		end
		if numeric > 0 and named > 0 then
			return path .. ": mixed table (array and dictionary keys)"
		end
		if numeric > 0 and numeric ~= #value then
			return path .. ": array with gaps"
		end
		return nil
	end
	return path .. ": cannot store a " .. typeof(value)
end

local function nowSeconds(): number
	return ctx.epoch + ctx.state.clock
end

local function isPlayer(value: any): boolean
	return typeof(value) == "Instance" and value:IsA("Player")
end

local function isEnumItem(value: any, enumName: string): boolean
	return typeof(value) == "EnumItem" and tostring(value.EnumType) == "Enum." .. enumName
end

local function service(name: string): any
	return ctx.state.game:GetService(name)
end

local function latencyWait(seconds: number)
	if seconds > 0 then
		ctx.task.wait(seconds)
	end
end

--------------------------------------------------------------------------
-- Fault injection shared by the mocks
--------------------------------------------------------------------------

type Fault = {
	remaining: number,
	method: string?,
	store: string?,
	key: string?,
	message: string?,
	after: boolean?,
	predicate: ((method: string, store: string, key: string) -> boolean)?,
}

local function takeFault(faults: { Fault }, phase: string, method: string, storeName: string, key: string): string?
	for index, fault in faults do
		local wantsAfter = fault.after == true
		if wantsAfter ~= (phase == "after") then
			continue
		end
		if fault.method and fault.method ~= method then
			continue
		end
		if fault.store and fault.store ~= storeName then
			continue
		end
		if fault.key and fault.key ~= key then
			continue
		end
		if fault.predicate and not fault.predicate(method, storeName, key) then
			continue
		end
		fault.remaining -= 1
		if fault.remaining <= 0 then
			table.remove(faults, index)
		end
		return fault.message or SERVICE_ERROR
	end
	return nil
end

local function addFault(faults: { Fault }, count: number, filter: any, after: boolean)
	local fault: Fault = { remaining = count, after = after }
	if type(filter) == "table" then
		fault.method = filter.method
		fault.store = filter.store
		fault.key = filter.key
		fault.message = filter.message
		fault.predicate = filter.predicate
	elseif type(filter) == "string" then
		fault.method = filter
	end
	table.insert(faults, fault)
end

--------------------------------------------------------------------------
-- State
--------------------------------------------------------------------------

local function freshState(): any
	return {
		dataStores = {
			stores = {},
			apiAccess = true,
			latency = 0,
			faults = {},
			conflicts = 0,
			budgets = {},
			calls = {},
			versionSeq = 0,
		},
		memoryStores = { maps = {}, latency = 0, faults = {}, calls = {} },
		messaging = { topics = {}, published = {}, delay = 0, faults = {} },
		marketplace = {
			passes = {},
			products = {},
			prompts = {},
			receipts = {},
			purchaseSeq = 0,
			faults = {},
			latency = 0,
			calls = {},
		},
		analytics = { calls = {} },
		text = { badWords = {}, calls = {}, failFilter = 0, failBroadcast = 0, latency = 0, requireOnline = true },
		badges = { awarded = {}, info = {}, faults = {}, calls = {} },
		policy = { overrides = {}, faults = {}, calls = {} },
		closing = false,
	}
end

--------------------------------------------------------------------------
-- DataStoreService
--------------------------------------------------------------------------

local REQUEST_TYPES = {
	standard = {
		GetAsync = { "StandardRead" },
		SetAsync = { "StandardWrite" },
		IncrementAsync = { "StandardWrite" },
		UpdateAsync = { "StandardRead", "StandardWrite" },
		RemoveAsync = { "StandardRemove" },
	},
	ordered = {
		GetAsync = { "OrderedRead" },
		SetAsync = { "OrderedWrite" },
		IncrementAsync = { "OrderedWrite" },
		UpdateAsync = { "OrderedRead", "OrderedWrite" },
		RemoveAsync = { "OrderedRemove" },
		GetSortedAsync = { "OrderedList" },
		AdvanceToNextPageAsync = { "OrderedList" },
	},
}

local function keyInfoOf(entry: any): any
	local userIds = deepCopy(entry.userIds or {})
	local metadata = deepCopy(entry.metadata or {})
	return {
		CreatedTime = entry.created,
		UpdatedTime = entry.updated,
		Version = entry.version,
		GetUserIds = function(_self: any): { number }
			return deepCopy(userIds)
		end,
		GetMetadata = function(_self: any): { [string]: any }
			return deepCopy(metadata)
		end,
	}
end

local function checkKey(key: any)
	if type(key) ~= "string" or #key == 0 then
		error("DataStore key must be a non-empty string", 0)
	end
	if #key > 50 then
		error("101: Key name exceeds the 50 character limit.", 0)
	end
end

-- Runs one data store request: logs it, applies latency, API access, faults
-- and budgets, then the operation itself.
local function dataRequest(store: any, method: string, key: string, apply: () -> ...any): ...any
	local D = S.dataStores
	table.insert(
		D.calls,
		{ method = method, store = store.name, key = key, time = ctx.state.clock, ordered = store.ordered }
	)
	latencyWait(D.latency)
	if not D.apiAccess then
		error(ACCESS_ERROR .. " API: " .. method .. ", Data Store: " .. store.name, 0)
	end
	local before = takeFault(D.faults, "before", method, store.name, key)
	if before then
		error(before, 0)
	end
	local types = (if store.ordered then REQUEST_TYPES.ordered else REQUEST_TYPES.standard)[method]
	if types then
		for _, typeName in types do
			if D.budgets[typeName] ~= nil then
				D.budgets[typeName] = math.max(0, D.budgets[typeName] - 1)
			end
		end
	end
	local results = table.pack(apply())
	local after = takeFault(D.faults, "after", method, store.name, key)
	if after then
		error(after, 0)
	end
	return table.unpack(results, 1, results.n)
end

local function writeEntry(store: any, key: string, value: any, userIds: any, metadata: any)
	local D = S.dataStores
	if store.ordered then
		if type(value) ~= "number" or value % 1 ~= 0 or value ~= value then
			error("103: " .. typeof(value) .. " is not allowed in ordered data stores (integers only).", 0)
		end
	else
		local reason = storableError(value, "value", 0)
		if reason then
			error("104: Cannot store value in data store (" .. reason .. ").", 0)
		end
		if value ~= nil and #serde.encode("json", value) > 4_194_304 then
			error("105: Serialized value exceeds the 4MB limit.", 0)
		end
	end
	if userIds ~= nil and type(userIds) ~= "table" then
		error("DataStore userIds must be an array of numbers", 0)
	end
	D.versionSeq += 1
	local stamp = math.floor(nowSeconds() * 1000)
	local entry = store.entries[key]
	if not entry then
		entry = { created = stamp }
		store.entries[key] = entry
	end
	entry.value = deepCopy(value)
	entry.updated = stamp
	entry.version = string.format("%016X.%010d.%016X.01", 0, D.versionSeq, 0)
	entry.userIds = deepCopy(userIds or {})
	entry.metadata = deepCopy(metadata or {})
	entry.writes = (entry.writes or 0) + 1
end

local function makePages(store: any, list: { any }, pageSize: number): any
	local pages = { IsFinished = #list <= pageSize, _index = 1 }
	function pages.GetCurrentPage(self: any): { any }
		local page = {}
		for index = self._index, math.min(#list, self._index + pageSize - 1) do
			table.insert(page, { key = list[index].key, value = list[index].value })
		end
		return page
	end
	function pages.AdvanceToNextPageAsync(self: any)
		if self.IsFinished then
			error("No pages to advance to", 0)
		end
		dataRequest(store, "AdvanceToNextPageAsync", "", function()
			self._index += pageSize
			self.IsFinished = self._index + pageSize > #list
		end)
	end
	return pages
end

local function makeStore(name: string, scope: string, ordered: boolean): any
	local store = { name = name, scope = scope, ordered = ordered, entries = {} }
	local object = { Name = name }
	store.object = object

	function object.GetAsync(_self: any, key: string, _options: any): (any, any)
		checkKey(key)
		return dataRequest(store, "GetAsync", key, function()
			local entry = store.entries[key]
			if not entry then
				return nil, nil
			end
			return deepCopy(entry.value), keyInfoOf(entry)
		end)
	end

	function object.SetAsync(_self: any, key: string, value: any, userIds: any, _options: any): string
		checkKey(key)
		if value == nil then
			error("SetAsync: value cannot be nil", 0)
		end
		return dataRequest(store, "SetAsync", key, function()
			writeEntry(store, key, value, userIds, nil)
			return store.entries[key].version
		end)
	end

	function object.IncrementAsync(_self: any, key: string, delta: number?, userIds: any, _options: any): (number, any)
		checkKey(key)
		return dataRequest(store, "IncrementAsync", key, function()
			local entry = store.entries[key]
			local current = if entry then entry.value else 0
			if type(current) ~= "number" then
				error("IncrementAsync: the stored value is not a number", 0)
			end
			writeEntry(store, key, current + (delta or 1), userIds, nil)
			return store.entries[key].value, keyInfoOf(store.entries[key])
		end)
	end

	function object.UpdateAsync(_self: any, key: string, transform: (any, any) -> (any, any, any)): (any, any)
		checkKey(key)
		if type(transform) ~= "function" then
			error("UpdateAsync: transform must be a function", 0)
		end
		return dataRequest(store, "UpdateAsync", key, function()
			local D = S.dataStores
			local attempts = 1
			if D.conflicts > 0 then
				-- A write conflict makes the engine call the transform again.
				D.conflicts -= 1
				attempts = 2
			end
			local newValue, userIds, metadata
			for _ = 1, attempts do
				local entry = store.entries[key]
				local current = if entry then deepCopy(entry.value) else nil
				local info = if entry then keyInfoOf(entry) else nil
				local thread = coroutine.create(transform)
				local results = table.pack(coroutine.resume(thread, current, info))
				if coroutine.status(thread) ~= "dead" then
					pcall(coroutine.close, thread)
					error("UpdateAsync: the transform function yielded (callbacks cannot yield)", 0)
				end
				if not results[1] then
					error(results[2], 0)
				end
				newValue, userIds, metadata = results[2], results[3], results[4]
			end
			if newValue == nil then
				return nil, nil -- transform cancelled the write
			end
			writeEntry(store, key, newValue, userIds, metadata)
			local entry = store.entries[key]
			return deepCopy(entry.value), keyInfoOf(entry)
		end)
	end

	function object.RemoveAsync(_self: any, key: string): (any, any)
		checkKey(key)
		return dataRequest(store, "RemoveAsync", key, function()
			local entry = store.entries[key]
			if not entry then
				return nil, nil
			end
			store.entries[key] = nil
			return deepCopy(entry.value), keyInfoOf(entry)
		end)
	end

	if ordered then
		function object.GetSortedAsync(
			_self: any,
			ascending: boolean,
			pageSize: number,
			minValue: number?,
			maxValue: number?
		): any
			if type(ascending) ~= "boolean" then
				error("GetSortedAsync: ascending must be a boolean", 0)
			end
			if type(pageSize) ~= "number" or pageSize % 1 ~= 0 or pageSize < 1 or pageSize > 100 then
				error("GetSortedAsync: PageSize must be an integer between 1 and 100", 0)
			end
			return dataRequest(store, "GetSortedAsync", "", function()
				local list = {}
				for key, entry in store.entries do
					if
						(minValue == nil or entry.value >= minValue) and (maxValue == nil or entry.value <= maxValue)
					then
						table.insert(list, { key = key, value = entry.value })
					end
				end
				table.sort(list, function(a: any, b: any): boolean
					if a.value ~= b.value then
						if ascending then
							return a.value < b.value
						end
						return a.value > b.value
					end
					return a.key < b.key
				end)
				return makePages(store, list, pageSize)
			end)
		end
	else
		function object.GetVersionAsync()
			error("GetVersionAsync is not implemented by the DataStore mock", 0)
		end
		function object.ListVersionsAsync()
			error("ListVersionsAsync is not implemented by the DataStore mock", 0)
		end
		function object.ListKeysAsync()
			error("ListKeysAsync is not implemented by the DataStore mock", 0)
		end
	end

	return store
end

local function getStore(name: any, scope: any, ordered: boolean): any
	if type(name) ~= "string" or #name == 0 or #name > 50 then
		error("DataStore name must be 1-50 characters", 0)
	end
	local scopeName = if type(scope) == "string" and #scope > 0 then scope else "global"
	local id = (if ordered then "ordered:" else "standard:") .. name .. "/" .. scopeName
	local store = S.dataStores.stores[id]
	if not store then
		store = makeStore(name, scopeName, ordered)
		S.dataStores.stores[id] = store
	end
	return store
end

local function installDataStores()
	local setOptionsMetadata = setmetatable({}, { __mode = "k" })
	ctx.defineMethods("DataStoreService", {
		GetDataStore = function(_self: any, name: string, scope: string?, _options: any): any
			return getStore(name, scope, false).object
		end,
		GetOrderedDataStore = function(_self: any, name: string, scope: string?): any
			return getStore(name, scope, true).object
		end,
		GetRequestBudgetForRequestType = function(_self: any, requestType: any): number
			if not isEnumItem(requestType, "DataStoreRequestType") then
				error("GetRequestBudgetForRequestType expects Enum.DataStoreRequestType", 0)
			end
			local budget = S.dataStores.budgets[requestType.Name]
			return if budget ~= nil then budget else 1000
		end,
	})
	ctx.defineMethods("DataStoreOptions", {
		SetExperimentalFeatures = function() end,
	})
	for _, className in { "DataStoreSetOptions", "DataStoreIncrementOptions" } do
		ctx.defineMethods(className, {
			SetMetadata = function(instance: any, metadata: any)
				setOptionsMetadata[instance] = deepCopy(metadata)
			end,
			GetMetadata = function(instance: any): any
				return deepCopy(setOptionsMetadata[instance] or {})
			end,
		})
	end
end

local function dataStoreControls(): any
	local controls = {}

	-- false: every request fails the way Studio does without API access.
	function controls.setApiAccess(enabled: boolean)
		S.dataStores.apiAccess = enabled
	end

	-- Seconds every request takes on the virtual clock (0 = completes immediately).
	function controls.setLatency(seconds: number)
		S.dataStores.latency = seconds
	end

	-- The next `count` matching requests throw before touching the store.
	-- filter: method name, or { method?, store?, key?, message?, predicate? }.
	function controls.failNext(count: number, filter: any)
		addFault(S.dataStores.faults, count, filter, false)
	end

	-- Matching requests fail until clearFailures().
	function controls.failAll(filter: any)
		addFault(S.dataStores.faults, math.huge, filter, false)
	end

	-- The next `count` matching requests are applied and THEN throw (the
	-- "write landed but the response was lost" case).
	function controls.failAfterWrite(count: number, filter: any)
		addFault(S.dataStores.faults, count, filter, true)
	end

	function controls.clearFailures()
		table.clear(S.dataStores.faults)
	end

	-- The next `count` UpdateAsync calls run their transform twice.
	function controls.setConflicts(count: number)
		S.dataStores.conflicts = count
	end

	-- Fixes the value GetRequestBudgetForRequestType reports for a type name
	-- (e.g. "OrderedWrite"); requests of that type then count it down.
	function controls.setBudget(typeName: string, amount: number)
		S.dataStores.budgets[typeName] = amount
	end

	local function find(name: string, options: any): any
		local ordered = options ~= nil and options.ordered == true
		local scope = options and options.scope
		return getStore(name, scope, ordered)
	end

	-- Raw stored value (a copy), or nil. options: { ordered = true, scope = "..." }.
	function controls.get(name: string, key: string, options: any): any
		local entry = find(name, options).entries[key]
		return if entry then deepCopy(entry.value) else nil
	end

	-- { value, version, userIds, metadata, created, updated, writes } or nil.
	function controls.entry(name: string, key: string, options: any): any
		local entry = find(name, options).entries[key]
		return if entry then deepCopy(entry) else nil
	end

	-- Writes a raw value, bypassing validation, latency and faults (to seed
	-- corrupt or foreign data).
	function controls.set(name: string, key: string, value: any, options: any)
		local store = find(name, options)
		S.dataStores.versionSeq += 1
		local stamp = math.floor(nowSeconds() * 1000)
		local entry = store.entries[key] or { created = stamp }
		entry.value = deepCopy(value)
		entry.updated = stamp
		entry.version = string.format("%016X.%010d.%016X.01", 0, S.dataStores.versionSeq, 0)
		entry.userIds = entry.userIds or {}
		entry.metadata = entry.metadata or {}
		store.entries[key] = entry
	end

	function controls.remove(name: string, key: string, options: any)
		find(name, options).entries[key] = nil
	end

	function controls.keys(name: string, options: any): { string }
		local keys = {}
		for key in find(name, options).entries do
			table.insert(keys, key)
		end
		table.sort(keys)
		return keys
	end

	-- Names of every store the game has opened or a test has seeded.
	function controls.storeNames(): { string }
		local names = {}
		for _, store in S.dataStores.stores do
			table.insert(names, store.name)
		end
		table.sort(names)
		return names
	end

	-- Request log entries { method, store, key, time, ordered }, optionally filtered.
	function controls.calls(method: string?, storeName: string?): { any }
		local found = {}
		for _, call in S.dataStores.calls do
			if (method == nil or call.method == method) and (storeName == nil or call.store == storeName) then
				table.insert(found, call)
			end
		end
		return found
	end

	function controls.clearCalls()
		table.clear(S.dataStores.calls)
	end

	return controls
end

--------------------------------------------------------------------------
-- MemoryStoreService (sorted map and hash map essentials)
--------------------------------------------------------------------------

local function memoryRequest(method: string, name: string, key: string)
	local M = S.memoryStores
	table.insert(M.calls, { method = method, store = name, key = key, time = ctx.state.clock })
	latencyWait(M.latency)
	local fault = takeFault(M.faults, "before", method, name, key)
	if fault then
		error(fault, 0)
	end
end

local function makeMemoryMap(name: string, sorted: boolean): any
	local items: { [string]: any } = {}
	local map = {}

	local function live(key: string): any
		local item = items[key]
		if item and item.expires <= ctx.state.clock then
			items[key] = nil
			return nil
		end
		return item
	end

	local function checkExpiration(expiration: any)
		if type(expiration) ~= "number" or expiration <= 0 or expiration > 3_888_000 then
			error("MemoryStore expiration must be between 1 and 3,888,000 seconds", 0)
		end
	end

	local function checkMemoryKey(key: any)
		if type(key) ~= "string" or #key == 0 or #key > 128 then
			error("MemoryStore key must be 1-128 characters", 0)
		end
	end

	function map.SetAsync(_self: any, key: string, value: any, expiration: number, sortKey: any): boolean
		checkMemoryKey(key)
		checkExpiration(expiration)
		local reason = storableError(value, "value", 0)
		if reason then
			error("MemoryStore value cannot be stored (" .. reason .. ")", 0)
		end
		memoryRequest("SetAsync", name, key)
		items[key] = { value = deepCopy(value), sortKey = sortKey, expires = ctx.state.clock + expiration }
		return true
	end

	function map.GetAsync(_self: any, key: string): (any, any)
		checkMemoryKey(key)
		memoryRequest("GetAsync", name, key)
		local item = live(key)
		if not item then
			return nil, nil
		end
		if sorted then
			return deepCopy(item.value), item.sortKey
		end
		return deepCopy(item.value), nil
	end

	function map.UpdateAsync(
		_self: any,
		key: string,
		transform: (any, any) -> (any, any),
		expiration: number
	): (any, any)
		checkMemoryKey(key)
		checkExpiration(expiration)
		memoryRequest("UpdateAsync", name, key)
		local item = live(key)
		local newValue, newSortKey =
			transform(if item then deepCopy(item.value) else nil, if item then item.sortKey else nil)
		if newValue == nil then
			return nil, nil
		end
		items[key] = { value = deepCopy(newValue), sortKey = newSortKey, expires = ctx.state.clock + expiration }
		return deepCopy(newValue), newSortKey
	end

	function map.RemoveAsync(_self: any, key: string)
		checkMemoryKey(key)
		memoryRequest("RemoveAsync", name, key)
		items[key] = nil
	end

	function map.GetSizeAsync(_self: any): number
		memoryRequest("GetSizeAsync", name, "")
		local count = 0
		for key in items do
			if live(key) then
				count += 1
			end
		end
		return count
	end

	if sorted then
		function map.GetRangeAsync(_self: any, direction: any, count: number, _lower: any, _upper: any): { any }
			if not isEnumItem(direction, "SortDirection") then
				error("GetRangeAsync expects Enum.SortDirection", 0)
			end
			if type(count) ~= "number" or count < 1 or count > 200 then
				error("GetRangeAsync count must be between 1 and 200", 0)
			end
			memoryRequest("GetRangeAsync", name, "")
			local list = {}
			for key in items do
				local item = live(key)
				if item then
					table.insert(list, { key = key, value = deepCopy(item.value), sortKey = item.sortKey })
				end
			end
			local ascending = direction.Name == "Ascending"
			table.sort(list, function(a: any, b: any): boolean
				local ka, kb = a.sortKey or 0, b.sortKey or 0
				if ka ~= kb then
					if ascending then
						return ka < kb
					end
					return ka > kb
				end
				return a.key < b.key
			end)
			local page = {}
			for index = 1, math.min(count, #list) do
				page[index] = list[index]
			end
			return page
		end
	end

	return map
end

local function installMemoryStores()
	local function get(kind: string, name: string): any
		if type(name) ~= "string" or #name == 0 then
			error("MemoryStore name must be a non-empty string", 0)
		end
		local id = kind .. ":" .. name
		local map = S.memoryStores.maps[id]
		if not map then
			map = makeMemoryMap(name, kind == "sorted")
			S.memoryStores.maps[id] = map
		end
		return map
	end
	ctx.defineMethods("MemoryStoreService", {
		GetSortedMap = function(_self: any, name: string): any
			return get("sorted", name)
		end,
		GetHashMap = function(_self: any, name: string): any
			return get("hash", name)
		end,
	})
end

local function memoryStoreControls(): any
	local controls = {}
	function controls.setLatency(seconds: number)
		S.memoryStores.latency = seconds
	end
	function controls.failNext(count: number, filter: any)
		addFault(S.memoryStores.faults, count, filter, false)
	end
	function controls.clearFailures()
		table.clear(S.memoryStores.faults)
	end
	function controls.calls(): { any }
		return S.memoryStores.calls
	end
	return controls
end

--------------------------------------------------------------------------
-- MessagingService (loopback)
--------------------------------------------------------------------------

local function deliver(topic: string, data: any)
	local subscribers = S.messaging.topics[topic]
	if not subscribers then
		return
	end
	local message = { Data = deepCopy(data), Sent = nowSeconds() }
	for _, subscriber in table.clone(subscribers) do
		if subscriber.Connected then
			ctx.task.spawn(subscriber._callback, deepCopy(message))
		end
	end
end

local function installMessaging()
	ctx.defineMethods("MessagingService", {
		PublishAsync = function(_self: any, topic: string, message: any)
			if type(topic) ~= "string" or #topic < 1 or #topic > 80 then
				error("MessagingService topic must be 1-80 characters", 0)
			end
			local reason = storableError(message, "message", 0)
			if reason then
				error("MessagingService message cannot be sent (" .. reason .. ")", 0)
			end
			if message ~= nil and #serde.encode("json", message) > 1024 then
				error("MessagingService message exceeds 1 kB", 0)
			end
			local fault = takeFault(S.messaging.faults, "before", "PublishAsync", topic, "")
			if fault then
				error(fault, 0)
			end
			table.insert(S.messaging.published, { topic = topic, data = deepCopy(message), time = ctx.state.clock })
			-- Never delivered inside the publishing call: the real service takes ~1 s.
			ctx.task.delay(S.messaging.delay, deliver, topic, message)
		end,
		SubscribeAsync = function(_self: any, topic: string, callback: (any) -> ()): any
			if type(topic) ~= "string" or #topic < 1 or #topic > 80 then
				error("MessagingService topic must be 1-80 characters", 0)
			end
			local fault = takeFault(S.messaging.faults, "before", "SubscribeAsync", topic, "")
			if fault then
				error(fault, 0)
			end
			local subscribers = S.messaging.topics[topic]
			if not subscribers then
				subscribers = {}
				S.messaging.topics[topic] = subscribers
			end
			local connection = { Connected = true, _callback = callback }
			function connection.Disconnect(self: any)
				self.Connected = false
				local index = table.find(subscribers, self)
				if index then
					table.remove(subscribers, index)
				end
			end
			table.insert(subscribers, connection)
			return connection
		end,
	})
end

local function messagingControls(): any
	local controls = {}
	-- Seconds between PublishAsync and delivery (default 0 = next scheduler step).
	function controls.setDelay(seconds: number)
		S.messaging.delay = seconds
	end
	function controls.failNext(count: number, filter: any)
		addFault(S.messaging.faults, count, filter, false)
	end
	-- Everything the game published: { topic, data, time }.
	function controls.published(topic: string?): { any }
		local found = {}
		for _, record in S.messaging.published do
			if topic == nil or record.topic == topic then
				table.insert(found, record)
			end
		end
		return found
	end
	-- Delivers a message as if another server had published it.
	function controls.publish(topic: string, data: any)
		deliver(topic, data)
	end
	-- Topics that currently have at least one subscriber.
	function controls.topics(): { string }
		local names = {}
		for topic, subscribers in S.messaging.topics do
			if #subscribers > 0 then
				table.insert(names, topic)
			end
		end
		table.sort(names)
		return names
	end
	return controls
end

--------------------------------------------------------------------------
-- MarketplaceService
--------------------------------------------------------------------------

local function marketRequest(method: string, id: any)
	local M = S.marketplace
	table.insert(M.calls, { method = method, id = id, time = ctx.state.clock })
	latencyWait(M.latency)
	local fault = takeFault(M.faults, "before", method, tostring(id), "")
	if fault then
		error(fault, 0)
	end
end

local function userIdOf(user: any): number
	if isPlayer(user) then
		return user.UserId
	end
	if type(user) ~= "number" then
		error("MarketplaceService: expected a user id", 0)
	end
	return user
end

local function ownsPass(userId: number, passId: number): boolean
	local owned = S.marketplace.passes[userId]
	return owned ~= nil and owned[passId] ~= nil
end

local function installMarketplace()
	ctx.defineEvents("MarketplaceService", {
		"PromptGamePassPurchaseFinished",
		"PromptProductPurchaseFinished",
		"PromptPurchaseFinished",
	})
	ctx.defineCallback("MarketplaceService", "ProcessReceipt")

	local function productInfo(_self: any, id: number, infoType: any): any
		if type(id) ~= "number" then
			error("GetProductInfoAsync: assetId must be a number", 0)
		end
		if infoType ~= nil and not isEnumItem(infoType, "InfoType") then
			error("GetProductInfoAsync: infoType must be an Enum.InfoType", 0)
		end
		marketRequest("GetProductInfoAsync", id)
		local info = S.marketplace.products[id]
		if not info then
			error("MarketplaceService:GetProductInfoAsync() failed because HTTP 400 (Bad Request)", 0)
		end
		return deepCopy(info)
	end

	ctx.defineMethods("MarketplaceService", {
		UserOwnsGamePassAsync = function(_self: any, user: any, passId: number): boolean
			local userId = userIdOf(user)
			if type(passId) ~= "number" or passId <= 0 then
				error("UserOwnsGamePassAsync: gamePassId must be a positive number", 0)
			end
			marketRequest("UserOwnsGamePassAsync", passId)
			return ownsPass(userId, passId)
		end,
		GetPassOwnershipAsync = function(_self: any, player: any, passId: number): any
			if not isPlayer(player) then
				error("GetPassOwnershipAsync expects a Player", 0)
			end
			marketRequest("GetPassOwnershipAsync", passId)
			local owned = S.marketplace.passes[player.UserId]
			local state = owned and owned[passId]
			return { Owned = state == "owned", Active = state ~= nil }
		end,
		GetProductInfoAsync = productInfo,
		GetProductInfo = productInfo, -- deprecated alias, still present in the engine
		PromptGamePassPurchase = function(_self: any, player: any, passId: number)
			if not isPlayer(player) or type(passId) ~= "number" then
				error("PromptGamePassPurchase(player, gamePassId)", 0)
			end
			table.insert(S.marketplace.prompts, { kind = "pass", player = player, id = passId })
		end,
		PromptProductPurchase = function(_self: any, player: any, productId: number, _equip: any, _currency: any)
			if not isPlayer(player) or type(productId) ~= "number" then
				error("PromptProductPurchase(player, productId)", 0)
			end
			table.insert(S.marketplace.prompts, { kind = "product", player = player, id = productId })
		end,
	})
end

local function marketplaceControls(): any
	local controls = {}

	-- Makes the user own a pass (state "owned"), without firing any signal.
	function controls.grantPass(userId: number, passId: number)
		S.marketplace.passes[userId] = S.marketplace.passes[userId] or {}
		S.marketplace.passes[userId][passId] = "owned"
	end

	-- A free trial: UserOwnsGamePassAsync is true but Owned is false.
	function controls.startTrial(userId: number, passId: number)
		S.marketplace.passes[userId] = S.marketplace.passes[userId] or {}
		S.marketplace.passes[userId][passId] = "trial"
	end

	function controls.revokePass(userId: number, passId: number)
		if S.marketplace.passes[userId] then
			S.marketplace.passes[userId][passId] = nil
		end
	end

	-- Finishes a pass prompt: grants the pass when purchased and fires
	-- PromptGamePassPurchaseFinished(player, passId, purchased).
	function controls.finishPassPrompt(player: any, passId: number, purchased: boolean)
		if purchased then
			controls.grantPass(player.UserId, passId)
		end
		ctx.instanceSignal(service("MarketplaceService"), "PromptGamePassPurchaseFinished")
			:Fire(player, passId, purchased)
	end

	-- Registers what GetProductInfoAsync returns for an id.
	function controls.setProductInfo(id: number, info: any)
		S.marketplace.products[id] = deepCopy(info)
	end

	-- The next `count` requests of `method` (default: any) throw.
	function controls.failNext(count: number, filter: any)
		addFault(S.marketplace.faults, count, filter, false)
	end

	function controls.failAll(filter: any)
		addFault(S.marketplace.faults, math.huge, filter, false)
	end

	function controls.clearFailures()
		table.clear(S.marketplace.faults)
	end

	function controls.setLatency(seconds: number)
		S.marketplace.latency = seconds
	end

	-- Prompts the game opened: { kind = "pass" | "product", player, id }.
	function controls.prompts(): { any }
		return S.marketplace.prompts
	end

	function controls.calls(method: string?): { any }
		local found = {}
		for _, call in S.marketplace.calls do
			if method == nil or call.method == method then
				table.insert(found, call)
			end
		end
		return found
	end

	-- Delivers a developer-product receipt to the game's ProcessReceipt
	-- callback and returns (decision, receiptInfo). May yield. Pass the same
	-- PurchaseId again to replay a receipt. decision is nil when the game set
	-- no callback (Roblox would auto-acknowledge and the purchase is lost) and
	-- "error" when the callback threw.
	function controls.simulateReceipt(info: any): (any, any)
		local M = S.marketplace
		local record
		if info.PurchaseId then
			for _, existing in M.receipts do
				if existing.receipt.PurchaseId == info.PurchaseId then
					record = existing
					break
				end
			end
		end
		if not record then
			M.purchaseSeq += 1
			local receipt = {
				PurchaseId = info.PurchaseId or ("mock-purchase-" .. tostring(M.purchaseSeq)),
				PlayerId = info.PlayerId,
				ProductId = info.ProductId,
				PlaceIdWherePurchased = info.PlaceIdWherePurchased or 0,
				CurrencySpent = info.CurrencySpent or 0,
				CurrencyType = ctx.roblox.Enum.CurrencyType.Robux,
				ProductPurchaseChannel = info.ProductPurchaseChannel
					or ctx.roblox.Enum.ProductPurchaseChannel.InExperience,
			}
			record = { receipt = receipt, decisions = {}, granted = false }
			table.insert(M.receipts, record)
		end
		local bucket = ctx.state.callbacks[service("MarketplaceService")]
		local handler = bucket and bucket.ProcessReceipt
		if not handler then
			record.lost = true
			return nil, record.receipt
		end
		local ok, decision = pcall(handler, deepCopy(record.receipt))
		if not ok then
			table.insert(record.decisions, "error")
			record.error = decision
			return "error", record.receipt
		end
		if not isEnumItem(decision, "ProductPurchaseDecision") then
			error("ProcessReceipt must return an Enum.ProductPurchaseDecision, got " .. tostring(decision), 0)
		end
		table.insert(record.decisions, decision.Name)
		if decision.Name == "PurchaseGranted" then
			record.granted = true
		end
		return decision, record.receipt
	end

	-- Re-delivers every receipt of this user that was not granted yet, as
	-- Roblox does when the user joins a server. Returns the decisions.
	function controls.replayPending(userId: number): { any }
		local decisions = {}
		for _, record in table.clone(S.marketplace.receipts) do
			if record.receipt.PlayerId == userId and not record.granted then
				local decision = controls.simulateReceipt({ PurchaseId = record.receipt.PurchaseId })
				table.insert(decisions, decision)
			end
		end
		return decisions
	end

	-- { receipt, decisions = { "NotProcessedYet", ... }, granted, lost?, error? } per purchase.
	function controls.receipts(): { any }
		return S.marketplace.receipts
	end

	return controls
end

--------------------------------------------------------------------------
-- AnalyticsService
--------------------------------------------------------------------------

local FIELD_KEYS = { CustomField01 = true, CustomField02 = true, CustomField03 = true }

local function checkName(label: string, value: any, required: boolean)
	if value == nil and not required then
		return
	end
	if type(value) ~= "string" then
		error("AnalyticsService: " .. label .. " must be a string, got " .. typeof(value), 0)
	end
	if required and #value == 0 then
		error("AnalyticsService: " .. label .. " must not be empty", 0)
	end
	if string.find(value, "[,\"'\n]") then
		error("AnalyticsService: " .. label .. " contains a forbidden character: " .. value, 0)
	end
end

local function checkFields(fields: any)
	if fields == nil then
		return
	end
	if type(fields) ~= "table" then
		error("AnalyticsService: customFields must be a table", 0)
	end
	for key, value in fields do
		if type(key) ~= "string" or not FIELD_KEYS[key] then
			error(
				"AnalyticsService: customFields key must be Enum.AnalyticsCustomFieldKeys.X.Name, got " .. tostring(key),
				0
			)
		end
		if type(value) ~= "string" then
			error("AnalyticsService: customFields values must be strings, got " .. typeof(value), 0)
		end
	end
end

local function checkAnalyticsPlayer(player: any)
	if not isPlayer(player) then
		error("AnalyticsService: first argument must be a Player", 0)
	end
end

local function checkNumber(label: string, value: any, required: boolean)
	if value == nil and not required then
		return
	end
	if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then
		error("AnalyticsService: " .. label .. " must be a finite number", 0)
	end
end

local function record(method: string, player: any, data: any)
	data.method = method
	data.player = player
	data.time = ctx.state.clock
	table.insert(S.analytics.calls, data)
end

local function installAnalytics()
	local function progression(method: string, withStatus: boolean): (...any) -> ()
		return function(_self: any, player: any, path: any, ...: any)
			local status, level, levelName, fields
			if withStatus then
				status, level, levelName, fields = ...
				if not isEnumItem(status, "AnalyticsProgressionType") then
					error("AnalyticsService: status must be an Enum.AnalyticsProgressionType", 0)
				end
			else
				level, levelName, fields = ...
			end
			checkAnalyticsPlayer(player)
			checkName("progressionPathName", path, true)
			checkNumber("level", level, true)
			checkName("levelName", levelName, false)
			checkFields(fields)
			record(method, player, {
				progressionPathName = path,
				status = status and status.Name,
				level = level,
				levelName = levelName,
				customFields = deepCopy(fields),
			})
		end
	end

	ctx.defineMethods("AnalyticsService", {
		LogOnboardingFunnelStepEvent = function(_self: any, player: any, step: any, stepName: any, fields: any)
			checkAnalyticsPlayer(player)
			checkNumber("step", step, true)
			if step % 1 ~= 0 or step < 1 or step > 100 then
				error("AnalyticsService: step must be an integer from 1 to 100", 0)
			end
			checkName("stepName", stepName, false)
			checkFields(fields)
			record(
				"LogOnboardingFunnelStepEvent",
				player,
				{ step = step, stepName = stepName, customFields = deepCopy(fields) }
			)
		end,
		LogFunnelStepEvent = function(
			_self: any,
			player: any,
			funnelName: any,
			sessionId: any,
			step: any,
			stepName: any,
			fields: any
		)
			checkAnalyticsPlayer(player)
			checkName("funnelName", funnelName, true)
			checkName("funnelSessionId", sessionId, false)
			checkNumber("step", step, false)
			if step ~= nil and (step % 1 ~= 0 or step < 1 or step > 100) then
				error("AnalyticsService: step must be an integer from 1 to 100", 0)
			end
			checkName("stepName", stepName, false)
			checkFields(fields)
			record("LogFunnelStepEvent", player, {
				funnelName = funnelName,
				funnelSessionId = sessionId,
				step = step or 1,
				stepName = stepName,
				customFields = deepCopy(fields),
			})
		end,
		LogEconomyEvent = function(
			_self: any,
			player: any,
			flowType: any,
			currencyType: any,
			amount: any,
			endingBalance: any,
			transactionType: any,
			itemSku: any,
			fields: any
		)
			checkAnalyticsPlayer(player)
			if not isEnumItem(flowType, "AnalyticsEconomyFlowType") then
				error("AnalyticsService: flowType must be an Enum.AnalyticsEconomyFlowType", 0)
			end
			checkName("currencyType", currencyType, true)
			checkNumber("amount", amount, true)
			if amount <= 0 then
				error("AnalyticsService: amount must be positive", 0)
			end
			checkNumber("endingBalance", endingBalance, true)
			if endingBalance < 0 then
				error("AnalyticsService: endingBalance must not be negative", 0)
			end
			if type(transactionType) ~= "string" then
				error(
					"AnalyticsService: transactionType is a string parameter (pass the enum item's .Name), got "
						.. typeof(transactionType),
					0
				)
			end
			checkName("transactionType", transactionType, true)
			checkName("itemSku", itemSku, false)
			checkFields(fields)
			record("LogEconomyEvent", player, {
				flowType = flowType.Name,
				currencyType = currencyType,
				amount = amount,
				endingBalance = endingBalance,
				transactionType = transactionType,
				itemSku = itemSku,
				customFields = deepCopy(fields),
			})
		end,
		LogProgressionEvent = progression("LogProgressionEvent", true),
		LogProgressionStartEvent = progression("LogProgressionStartEvent", false),
		LogProgressionCompleteEvent = progression("LogProgressionCompleteEvent", false),
		LogProgressionFailEvent = progression("LogProgressionFailEvent", false),
		LogCustomEvent = function(_self: any, player: any, eventName: any, value: any, fields: any)
			checkAnalyticsPlayer(player)
			checkName("eventName", eventName, true)
			checkNumber("value", value, false)
			checkFields(fields)
			record(
				"LogCustomEvent",
				player,
				{ eventName = eventName, value = if value == nil then 1 else value, customFields = deepCopy(fields) }
			)
		end,
		LogJourneyEvent = function(
			_self: any,
			player: any,
			journeyName: any,
			nodeName: any,
			sessionId: any,
			fields: any
		)
			checkAnalyticsPlayer(player)
			checkName("journeyName", journeyName, true)
			checkName("nodeName", nodeName, true)
			if string.sub(nodeName, 1, 2) == "__" then
				error("AnalyticsService: node names cannot start with __", 0)
			end
			checkName("journeySessionId", sessionId, false)
			checkFields(fields)
			record("LogJourneyEvent", player, {
				journeyName = journeyName,
				nodeName = nodeName,
				journeySessionId = sessionId,
				customFields = deepCopy(fields),
			})
		end,
	})
end

local function analyticsControls(): any
	local controls = {}
	-- Recorded calls: { method, player, time, ...named arguments }. Filter by
	-- method name and/or player.
	function controls.calls(method: string?, player: any): { any }
		local found = {}
		for _, call in S.analytics.calls do
			if (method == nil or call.method == method) and (player == nil or call.player == player) then
				table.insert(found, call)
			end
		end
		return found
	end
	function controls.clear()
		table.clear(S.analytics.calls)
	end
	return controls
end

--------------------------------------------------------------------------
-- TextService
--------------------------------------------------------------------------

local function filterText(text: string): string
	local result = text
	for _, word in S.text.badWords do
		local lowered = string.lower(result)
		local needle = string.lower(word)
		local from = 1
		while true do
			local first, last = string.find(lowered, needle, from, true)
			if not first or not last then
				break
			end
			result = string.sub(result, 1, first - 1)
				.. string.rep("#", last - first + 1)
				.. string.sub(result, last + 1)
			from = last + 1
		end
	end
	return result
end

local function installText()
	ctx.defineMethods("TextService", {
		FilterStringAsync = function(_self: any, text: any, fromUserId: any, context: any): any
			if type(text) ~= "string" then
				error("FilterStringAsync: stringToFilter must be a string", 0)
			end
			if type(fromUserId) ~= "number" then
				error("FilterStringAsync: fromUserId must be a number", 0)
			end
			if context ~= nil and not isEnumItem(context, "TextFilterContext") then
				error("FilterStringAsync: textContext must be an Enum.TextFilterContext", 0)
			end
			local T = S.text
			table.insert(
				T.calls,
				{ text = text, fromUserId = fromUserId, context = context and context.Name, time = ctx.state.clock }
			)
			latencyWait(T.latency)
			if T.failFilter > 0 then
				T.failFilter -= 1
				error("TextService:FilterStringAsync failed: HTTP 500 (Internal Server Error)", 0)
			end
			if T.requireOnline and service("Players"):GetPlayerByUserId(fromUserId) == nil then
				error("TextService:FilterStringAsync failed: the author is not in this server", 0)
			end
			local filtered = filterText(text)
			local result = {}
			local function read(): string
				latencyWait(T.latency)
				if T.failBroadcast > 0 then
					T.failBroadcast -= 1
					error("TextFilterResult: request failed: HTTP 500 (Internal Server Error)", 0)
				end
				return filtered
			end
			function result.GetNonChatStringForBroadcastAsync(_result: any): string
				return read()
			end
			function result.GetNonChatStringForUserAsync(_result: any, toUserId: any): string
				if type(toUserId) ~= "number" then
					error("GetNonChatStringForUserAsync: toUserId must be a number", 0)
				end
				return read()
			end
			return result
		end,
	})
end

local function textControls(): any
	local controls = {}
	-- Words (case-insensitive) the filter replaces with # characters.
	function controls.setBadWords(words: { string })
		S.text.badWords = table.clone(words)
	end
	-- The next `count` FilterStringAsync calls throw.
	function controls.failFilter(count: number)
		S.text.failFilter = count
	end
	-- The next `count` GetNonChatStringFor…Async calls throw.
	function controls.failBroadcast(count: number)
		S.text.failBroadcast = count
	end
	function controls.setLatency(seconds: number)
		S.text.latency = seconds
	end
	-- false: FilterStringAsync also works for authors who are not in the server.
	function controls.setRequireOnline(required: boolean)
		S.text.requireOnline = required
	end
	-- { text, fromUserId, context, time } per FilterStringAsync call.
	function controls.calls(): { any }
		return S.text.calls
	end
	return controls
end

--------------------------------------------------------------------------
-- BadgeService
--------------------------------------------------------------------------

local function installBadges()
	local function check(method: string, user: any, badgeId: any): number
		local userId = userIdOf(user)
		if type(badgeId) ~= "number" or badgeId <= 0 then
			error(method .. ": badgeId must be a positive number", 0)
		end
		table.insert(S.badges.calls, { method = method, userId = userId, badgeId = badgeId, time = ctx.state.clock })
		local fault = takeFault(S.badges.faults, "before", method, tostring(badgeId), "")
		if fault then
			error(fault, 0)
		end
		return userId
	end
	ctx.defineMethods("BadgeService", {
		AwardBadgeAsync = function(_self: any, user: any, badgeId: number): boolean
			local userId = check("AwardBadgeAsync", user, badgeId)
			if service("Players"):GetPlayerByUserId(userId) == nil then
				return false -- the user must be in the server
			end
			S.badges.awarded[userId] = S.badges.awarded[userId] or {}
			if S.badges.awarded[userId][badgeId] then
				return false
			end
			S.badges.awarded[userId][badgeId] = true
			return true
		end,
		UserHasBadgeAsync = function(_self: any, user: any, badgeId: number): boolean
			local userId = check("UserHasBadgeAsync", user, badgeId)
			return S.badges.awarded[userId] ~= nil and S.badges.awarded[userId][badgeId] == true
		end,
		GetBadgeInfoAsync = function(_self: any, badgeId: number): any
			check("GetBadgeInfoAsync", 0, badgeId)
			return deepCopy(
				S.badges.info[badgeId]
					or { Name = "Badge " .. tostring(badgeId), Description = "", IconImageId = 0, IsEnabled = true }
			)
		end,
	})
end

local function badgeControls(): any
	local controls = {}
	function controls.has(userId: number, badgeId: number): boolean
		return S.badges.awarded[userId] ~= nil and S.badges.awarded[userId][badgeId] == true
	end
	function controls.give(userId: number, badgeId: number)
		S.badges.awarded[userId] = S.badges.awarded[userId] or {}
		S.badges.awarded[userId][badgeId] = true
	end
	function controls.failNext(count: number, filter: any)
		addFault(S.badges.faults, count, filter, false)
	end
	function controls.calls(method: string?): { any }
		local found = {}
		for _, call in S.badges.calls do
			if method == nil or call.method == method then
				table.insert(found, call)
			end
		end
		return found
	end
	return controls
end

--------------------------------------------------------------------------
-- PolicyService
--------------------------------------------------------------------------

local DEFAULT_POLICY = {
	AreAdsAllowed = true,
	ArePaidRandomItemsRestricted = false,
	IsContentSharingAllowed = true,
	IsEligibleToPurchaseCommerceProduct = true,
	IsEligibleToPurchaseSubscription = true,
	IsPaidItemTradingAllowed = true,
	IsPhotoToAvatarAllowed = true,
	IsSubjectToChinaPolicies = false,
	IsEndlessContentLoadAllowed = true,
	IsEndlessContentAutoplayAllowed = true,
	AllowedExternalLinkReferences = {},
}

local function installPolicy()
	ctx.defineMethods("PolicyService", {
		GetPolicyInfoForPlayerAsync = function(_self: any, player: any): any
			if not isPlayer(player) then
				error("GetPolicyInfoForPlayerAsync expects a Player", 0)
			end
			table.insert(S.policy.calls, { userId = player.UserId, time = ctx.state.clock })
			local fault =
				takeFault(S.policy.faults, "before", "GetPolicyInfoForPlayerAsync", tostring(player.UserId), "")
			if fault then
				error(fault, 0)
			end
			local info = deepCopy(DEFAULT_POLICY)
			for key, value in S.policy.overrides[player.UserId] or {} do
				info[key] = value
			end
			return info
		end,
	})
end

local function policyControls(): any
	local controls = {}
	-- Overrides policy fields for one user, e.g. { ArePaidRandomItemsRestricted = true }.
	function controls.set(userId: number, fields: { [string]: any })
		S.policy.overrides[userId] = deepCopy(fields)
	end
	function controls.failNext(count: number)
		addFault(S.policy.faults, count, nil, false)
	end
	function controls.calls(): { any }
		return S.policy.calls
	end
	return controls
end

--------------------------------------------------------------------------
-- Install
--------------------------------------------------------------------------

function Services.install(Env: any)
	S = freshState()
	Env.extend(function(context: any)
		ctx = context
		-- Engine parity: task.wait() / task.wait(0) resumes on the NEXT frame in
		-- Roblox. The base scheduler would run a zero-delay timer again inside
		-- the same runTimers() pass, so `while busy do task.wait() end` (the
		-- ProfileStore shutdown loop) spun forever. Logged in docs/BUGS.md for
		-- the harness owner; patched here because this file is backend-owned.
		local task = context.task
		if not task.__nextFrameWait then
			task.__nextFrameWait = true
			local baseWait = task.wait
			task.wait = function(seconds: number?): number
				return baseWait(math.max(seconds or 0, 1e-6))
			end
		end
		installDataStores()
		installMemoryStores()
		installMessaging()
		installMarketplace()
		installAnalytics()
		installText()
		installBadges()
		installPolicy()
	end)

	local newEnv = Env.new
	Env.new = function(options: any): any
		S = freshState()
		local env = newEnv(options)
		env.services = {
			dataStores = dataStoreControls(),
			memoryStores = memoryStoreControls(),
			messaging = messagingControls(),
			marketplace = marketplaceControls(),
			analytics = analyticsControls(),
			text = textControls(),
			badges = badgeControls(),
			policy = policyControls(),
		}

		-- Server shutdown: fires PlayerRemoving for everyone still present (unless
		-- options.keepPlayers) and starts every game:BindToClose callback. The
		-- callbacks usually yield: advance the clock afterwards, then check
		-- env.services.closed().
		local pending = 0
		function env.services.shutdown(shutdownOptions: any)
			S.closing = true
			local game = env.game
			if not (shutdownOptions and shutdownOptions.keepPlayers) then
				local players = game:GetService("Players")
				for _, player in players:GetPlayers() do
					env.removePlayer(player)
				end
			end
			local bucket = env.state.callbacks[game]
			for _, callback in (bucket and bucket.__close) or {} do
				pending += 1
				env.task.spawn(function()
					callback(env.roblox.Enum.CloseReason.DeveloperShutdown)
					pending -= 1
				end)
			end
		end

		-- True once every BindToClose callback started by shutdown() has returned.
		function env.services.closed(): boolean
			return S.closing and pending == 0
		end

		return env
	end
end

return Services
