--!strict
--[[
	Net — the only module that touches RemoteEvents / RemoteFunctions.

	Every remote is declared once in Shared/Config/RemoteDefs. The server
	creates the instances at boot (Net.setup) and the client waits for them.
	Client -> server traffic is:
	  * rate limited per player per remote (token bucket),
	  * validated with the validators from RemoteDefs before the handler runs.
	Anything that fails is dropped silently (and counted) — the handler never
	sees malformed input. Several services may listen to the same remote: the
	rate limit and validation run once per call, then every handler runs in its
	own thread (an error or yield in one does not affect the others).

	Server API
		Net.setup()
		Net.on(name, function(player, ...) end)          -- client -> server events
		Net.handle(name, function(player, ...) return ... end) -- RemoteFunction
		Net.send(player, name, ...)
		Net.sendList(players, name, ...)
		Net.broadcast(name, ...)
		Net.violations(player) -> number

	Client API
		Net.on(name, function(...) end)                  -- server -> client events
		Net.fire(name, ...)                              -- client -> server
		Net.call(name, ...) -> (ok: boolean, ...results) -- RemoteFunction, yields
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Check = require(script.Parent.Check)
local Log = require(script.Parent.Log)
local RemoteDefs = require(script.Parent.Parent.Config.RemoteDefs)

local Net = {}

local log = Log.scope("Net")

local IS_SERVER = RunService:IsServer()
local FOLDER_NAME = "Remotes"
local DEFAULT_RATE = 10
local CLIENT_WAIT_TIMEOUT = 30

type Bucket = { tokens: number, last: number }

local folder: Folder? = nil
local remotes: { [string]: Instance } = {}
local buckets: { [Player]: { [string]: Bucket } } = {}
local violationCounts: { [Player]: number } = {}
-- Server: every handler registered with Net.on, per client-fired remote. The
-- remote has one connection, made on the first Net.on (B-009).
local serverHandlers: { [string]: { (player: Player, ...any) -> () } } = {}

local function getDef(name: string): RemoteDefs.RemoteDef
	local def = RemoteDefs.defs[name]
	if def == nil then
		error("Net: unknown remote '" .. name .. "' (declare it in Config/RemoteDefs)", 3)
	end
	return def
end

local function classNameFor(def: RemoteDefs.RemoteDef): string
	if def.kind == "Function" then
		return "RemoteFunction"
	elseif def.kind == "Unreliable" then
		return "UnreliableRemoteEvent"
	end
	return "RemoteEvent"
end

local function getFolder(): Folder
	if folder then
		return folder
	end
	if IS_SERVER then
		error("Net.setup() must be called on the server before any other Net call", 3)
	end
	local found = ReplicatedStorage:WaitForChild(FOLDER_NAME, CLIENT_WAIT_TIMEOUT)
	if not found or not found:IsA("Folder") then
		error("Net: remotes folder did not replicate", 3)
	end
	folder = found
	return found
end

local function getRemote(name: string): Instance
	local cached = remotes[name]
	if cached then
		return cached
	end
	local def = getDef(name)
	local container = getFolder()
	local remote: Instance?
	if IS_SERVER then
		remote = container:FindFirstChild(name)
	else
		remote = container:WaitForChild(name, CLIENT_WAIT_TIMEOUT)
	end
	if not remote or not remote:IsA(classNameFor(def)) then
		error("Net: remote '" .. name .. "' is missing", 3)
	end
	remotes[name] = remote
	return remote
end

-- Token bucket: `rate` calls per second sustained, `burst` at once.
local function allow(player: Player, name: string, def: RemoteDefs.RemoteDef): boolean
	local rate = def.rate or DEFAULT_RATE
	local burst = def.burst or math.max(rate * 2, 1)
	local playerBuckets = buckets[player]
	if not playerBuckets then
		playerBuckets = {}
		buckets[player] = playerBuckets
	end
	local now = os.clock()
	local bucket = playerBuckets[name]
	if not bucket then
		bucket = { tokens = burst, last = now }
		playerBuckets[name] = bucket
	end
	bucket.tokens = math.min(burst, bucket.tokens + (now - bucket.last) * rate)
	bucket.last = now
	if bucket.tokens < 1 then
		return false
	end
	bucket.tokens -= 1
	return true
end

local function recordViolation(player: Player, name: string, reason: string)
	violationCounts[player] = (violationCounts[player] or 0) + 1
	log.debug("dropped %s from %s (%s)", name, player.Name, reason)
end

--------------------------------------------------------------------------
-- Server
--------------------------------------------------------------------------

function Net.setup()
	assert(IS_SERVER, "Net.setup is server only")
	if folder then
		return
	end
	local container = Instance.new("Folder")
	container.Name = FOLDER_NAME
	for name, def in RemoteDefs.defs do
		local remote = Instance.new(classNameFor(def))
		remote.Name = name
		remote.Parent = container
		remotes[name] = remote
	end
	container.Parent = ReplicatedStorage
	folder = container

	Players.PlayerRemoving:Connect(function(player)
		buckets[player] = nil
		violationCounts[player] = nil
	end)
end

function Net.violations(player: Player): number
	return violationCounts[player] or 0
end

local function connectServer(name: string, def: RemoteDefs.RemoteDef, handler: (player: Player, ...any) -> ())
	assert(def.from == "Client", "Net.on('" .. name .. "'): the server can only listen to client-fired remotes")
	local validators = def.args
	assert(validators ~= nil, "Net: client-fired remote '" .. name .. "' must declare args validators")
	local existing = serverHandlers[name]
	if existing then
		table.insert(existing, handler)
		return
	end
	local handlers = { handler }
	serverHandlers[name] = handlers
	local remote = getRemote(name)
	local function onEvent(player: Player, ...: any)
		if not allow(player, name, def) then
			recordViolation(player, name, "rate")
			return
		end
		if not Check.args(validators, ...) then
			recordViolation(player, name, "args")
			return
		end
		for _, fn in table.clone(handlers) do
			task.spawn(fn, player, ...)
		end
	end
	if remote:IsA("RemoteEvent") then
		remote.OnServerEvent:Connect(onEvent)
	elseif remote:IsA("UnreliableRemoteEvent") then
		remote.OnServerEvent:Connect(onEvent)
	else
		error("Net.on('" .. name .. "'): use Net.handle for functions")
	end
end

local function connectClient(name: string, def: RemoteDefs.RemoteDef, handler: (...any) -> ())
	assert(def.from == "Server", "Net.on('" .. name .. "'): the client can only listen to server-fired remotes")
	local remote = getRemote(name)
	if remote:IsA("RemoteEvent") then
		remote.OnClientEvent:Connect(handler)
	elseif remote:IsA("UnreliableRemoteEvent") then
		remote.OnClientEvent:Connect(handler)
	else
		error("Net.on('" .. name .. "'): not an event")
	end
end

-- Server: handler(player, ...). Client: handler(...).
function Net.on(name: string, handler: (...any) -> ())
	local def = getDef(name)
	if IS_SERVER then
		connectServer(name, def, handler)
	else
		connectClient(name, def, handler)
	end
end

-- Server only. The handler's return values go back to the calling client.
-- A handler error or rejected call returns nothing (client sees ok = false).
function Net.handle(name: string, handler: (player: Player, ...any) -> ...any)
	assert(IS_SERVER, "Net.handle is server only")
	local def = getDef(name)
	assert(def.kind == "Function", "Net.handle('" .. name .. "'): not a function remote")
	local validators = def.args
	assert(validators ~= nil, "Net: function remote '" .. name .. "' must declare args validators")
	local remote = getRemote(name) :: RemoteFunction
	remote.OnServerInvoke = function(player: Player, ...: any): ...any
		if not allow(player, name, def) then
			recordViolation(player, name, "rate")
			return false
		end
		if not Check.args(validators, ...) then
			recordViolation(player, name, "args")
			return false
		end
		local results = table.pack(pcall(handler, player, ...))
		if not results[1] then
			log.warn("handler for %s failed: %s", name, tostring(results[2]))
			return false
		end
		return true, table.unpack(results, 2, results.n)
	end
end

function Net.send(player: Player, name: string, ...: any)
	assert(IS_SERVER, "Net.send is server only")
	local remote = getRemote(name)
	if remote:IsA("RemoteEvent") then
		remote:FireClient(player, ...)
	elseif remote:IsA("UnreliableRemoteEvent") then
		remote:FireClient(player, ...)
	end
end

function Net.sendList(players: { Player }, name: string, ...: any)
	assert(IS_SERVER, "Net.sendList is server only")
	local remote = getRemote(name)
	if remote:IsA("RemoteEvent") then
		for _, player in players do
			remote:FireClient(player, ...)
		end
	elseif remote:IsA("UnreliableRemoteEvent") then
		for _, player in players do
			remote:FireClient(player, ...)
		end
	end
end

function Net.broadcast(name: string, ...: any)
	assert(IS_SERVER, "Net.broadcast is server only")
	local remote = getRemote(name)
	if remote:IsA("RemoteEvent") then
		remote:FireAllClients(...)
	elseif remote:IsA("UnreliableRemoteEvent") then
		remote:FireAllClients(...)
	end
end

--------------------------------------------------------------------------
-- Client
--------------------------------------------------------------------------

function Net.fire(name: string, ...: any)
	assert(not IS_SERVER, "Net.fire is client only")
	local def = getDef(name)
	assert(def.from == "Client", "Net.fire('" .. name .. "'): not a client-fired remote")
	local remote = getRemote(name)
	if remote:IsA("RemoteEvent") then
		remote:FireServer(...)
	elseif remote:IsA("UnreliableRemoteEvent") then
		remote:FireServer(...)
	else
		error("Net.fire('" .. name .. "'): use Net.call for functions")
	end
end

-- Yields. Returns ok plus the handler's results; ok is false when the call
-- was rejected, the handler failed or the request could not be delivered.
function Net.call(name: string, ...: any): (boolean, ...any)
	assert(not IS_SERVER, "Net.call is client only")
	local def = getDef(name)
	assert(def.kind == "Function", "Net.call('" .. name .. "'): not a function remote")
	local remote = getRemote(name) :: RemoteFunction
	local results = table.pack(pcall(remote.InvokeServer, remote, ...))
	if not results[1] then
		log.warn("call %s failed: %s", name, tostring(results[2]))
		return false
	end
	if results[2] ~= true then
		return false
	end
	return true, table.unpack(results, 3, results.n)
end

return Net
