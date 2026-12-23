--[[
	Env — an offline "mini Roblox" for the Lune runtime.

	It deserializes the Rojo-built place, loads ModuleScripts from it with a
	Roblox-like global environment, and shims the engine surface the game
	touches (services, signals, remotes, a virtual clock and scheduler).

	What it IS good for
	  * executing real game modules exactly as shipped (same instance tree,
	    same require graph),
	  * catching wrong property names / wrong value types on Instances
	    (Lune validates writes against the Roblox reflection database),
	  * driving time-based logic deterministically (env.advance).

	What it is NOT
	  * a physics engine or renderer. Nothing moves by itself, nothing
	    collides, no engine event fires unless a test fires it.
	  * engine-computed properties (Position, AssemblyMass, AbsoluteSize,
	    WorldCFrame, ...) are not derived. Game code reads/writes CFrame and
	    uses GetPivot/PivotTo; tests seed anything else they need.

	See tests/README.md for the authoring guide.
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local Env = {}

local PLACE_PATH = process.env.PR_PLACE or "build/test.rbxl"

-- Deserialized once on the main thread: Lune file IO and place decoding
-- yield to Lune's scheduler, which must not happen inside a test coroutine
-- driven by the virtual clock. Each Env.new clones this pristine tree.
local pristine: any = if fs.isFile(PLACE_PATH) then roblox.deserializePlace(fs.readFile(PLACE_PATH)) else nil
local EPOCH = 1_800_000_000 -- virtual unix time at clock 0

--------------------------------------------------------------------------
-- State (one environment per process; shims are class-level in Lune)
--------------------------------------------------------------------------

type Timer = { due: number, seq: number, thread: thread, args: { any }, cancelled: boolean }

local state = {
	game = nil :: any,
	side = "server",
	clock = 0,
	seq = 0,
	timers = {} :: { Timer },
	deferred = {} :: { { thread: thread, args: { any } } },
	signals = {} :: { [any]: { [string]: any } },
	modules = {} :: { [any]: { loaded: boolean, value: any } },
	callbacks = {} :: { [any]: { [string]: any } },
	renderSteps = {} :: { { name: string, priority: number, fn: (number) -> () } },
	sent = {} :: { any },
	fired = {} :: { any },
	errors = {} :: { any },
	warnings = {} :: { string },
	prints = {} :: { string },
	owners = {} :: { [any]: any },
	collisionGroups = { Default = true } :: { [string]: boolean },
	actions = {} :: { [string]: any },
	invokeHandlers = {} :: { [string]: (...any) -> ...any },
	raycast = nil :: any,
	localPlayer = nil :: any,
	extraGlobals = {} :: { [string]: any },
	tagSignals = {} :: { [string]: any },
	verbose = process.env.VERBOSE == "1",
}

local shimsInstalled = false
local shimExtensions: { (ctx: any) -> () } = {}

--------------------------------------------------------------------------
-- Typed shim objects
--------------------------------------------------------------------------

local function tagged(typeName: string, value: any): any
	local mt = getmetatable(value)
	if mt then
		mt.__rbxType = typeName
		return value
	end
	return setmetatable(value, { __rbxType = typeName })
end

local function rbxTypeof(value: any): string
	if type(value) == "table" then
		local mt = getmetatable(value)
		if mt and type(mt) == "table" and rawget(mt, "__rbxType") then
			return rawget(mt, "__rbxType")
		end
	end
	return typeof(value)
end

--------------------------------------------------------------------------
-- Virtual scheduler
--------------------------------------------------------------------------

local function reportError(err: any, thread: thread?)
	local message = tostring(err)
	local trace = if thread then debug.traceback(thread) else debug.traceback()
	table.insert(state.errors, { message = message, trace = trace })
	if state.verbose then
		print("[env error] " .. message .. "\n" .. trace)
	end
end

local function resumeThread(thread: thread, ...: any)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then
		reportError(err, thread)
	end
end

local vtask = {}

function vtask.spawn(target: any, ...: any): thread
	local thread = if type(target) == "thread" then target else coroutine.create(target)
	resumeThread(thread, ...)
	return thread
end

function vtask.defer(target: any, ...: any): thread
	local thread = if type(target) == "thread" then target else coroutine.create(target)
	table.insert(state.deferred, { thread = thread, args = table.pack(...) })
	return thread
end

local function addTimer(delaySeconds: number, thread: thread, args: { any }): Timer
	state.seq += 1
	local timer = {
		due = state.clock + math.max(delaySeconds, 0),
		seq = state.seq,
		thread = thread,
		args = args,
		cancelled = false,
	}
	table.insert(state.timers, timer)
	return timer
end

function vtask.delay(delaySeconds: number?, target: any, ...: any): thread
	local thread = if type(target) == "thread" then target else coroutine.create(target)
	addTimer(delaySeconds or 0, thread, table.pack(...))
	return thread
end

function vtask.wait(delaySeconds: number?): number
	local thread = coroutine.running()
	local started = state.clock
	local timer = addTimer(delaySeconds or 0, thread, {})
	timer.args = nil :: any -- resumed with elapsed time instead
	coroutine.yield()
	return state.clock - started
end

function vtask.cancel(thread: thread)
	for _, timer in state.timers do
		if timer.thread == thread then
			timer.cancelled = true
		end
	end
	for _, entry in state.deferred do
		if entry.thread == thread then
			entry.thread = coroutine.create(function() end)
		end
	end
	if coroutine.status(thread) == "suspended" then
		pcall(coroutine.close, thread)
	end
end

function vtask.synchronize() end
function vtask.desynchronize() end

local function flushDeferred()
	local guard = 0
	while #state.deferred > 0 do
		guard += 1
		if guard > 10000 then
			reportError("deferred task flood (>10000 flushes)")
			table.clear(state.deferred)
			break
		end
		local batch = state.deferred
		state.deferred = {}
		for _, entry in batch do
			if coroutine.status(entry.thread) == "suspended" then
				resumeThread(entry.thread, table.unpack(entry.args, 1, entry.args.n))
			end
		end
	end
end

local function runTimers()
	while true do
		local best: Timer? = nil
		local bestIndex = 0
		for index, timer in state.timers do
			if timer.cancelled then
				continue
			end
			if timer.due <= state.clock + 1e-9 then
				if not best or timer.due < best.due or (timer.due == best.due and timer.seq < best.seq) then
					best = timer
					bestIndex = index
				end
			end
		end
		if not best then
			break
		end
		table.remove(state.timers, bestIndex)
		if coroutine.status(best.thread) == "suspended" then
			if best.args then
				resumeThread(best.thread, table.unpack(best.args, 1, (best.args :: any).n))
			else
				resumeThread(best.thread)
			end
		end
		flushDeferred()
	end
	-- drop cancelled timers
	for index = #state.timers, 1, -1 do
		if state.timers[index].cancelled then
			table.remove(state.timers, index)
		end
	end
end

--------------------------------------------------------------------------
-- Shim signal (stands in for RBXScriptSignal)
--------------------------------------------------------------------------

local ConnectionMT = { __rbxType = "RBXScriptConnection" }
ConnectionMT.__index = ConnectionMT

function ConnectionMT.Disconnect(self: any)
	if not self.Connected then
		return
	end
	self.Connected = false
	local handlers = self._signal._handlers
	local index = table.find(handlers, self)
	if index then
		table.remove(handlers, index)
	end
end

local SignalMT = { __rbxType = "RBXScriptSignal" }
SignalMT.__index = SignalMT

function SignalMT.Connect(self: any, fn: (...any) -> ()): any
	local connection = setmetatable({ Connected = true, _fn = fn, _signal = self }, ConnectionMT)
	table.insert(self._handlers, connection)
	return connection
end

SignalMT.ConnectParallel = SignalMT.Connect

function SignalMT.Once(self: any, fn: (...any) -> ()): any
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		fn(...)
	end)
	return connection
end

function SignalMT.Wait(self: any): ...any
	local thread = coroutine.running()
	local connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		resumeThread(thread, ...)
	end)
	return coroutine.yield()
end

function SignalMT.Fire(self: any, ...: any)
	for _, connection in table.clone(self._handlers) do
		if connection.Connected then
			vtask.spawn(connection._fn, ...)
		end
	end
	flushDeferred()
end

local function newSignal(): any
	return setmetatable({ _handlers = {} }, SignalMT)
end

local function instanceSignal(instance: any, name: string): any
	local bucket = state.signals[instance]
	if not bucket then
		bucket = {}
		state.signals[instance] = bucket
	end
	local signal = bucket[name]
	if not signal then
		signal = newSignal()
		bucket[name] = signal
	end
	return signal
end

local function defineEvents(className: string, names: { string })
	for _, name in names do
		roblox.implementProperty(className, name, function(instance: any)
			return instanceSignal(instance, name)
		end)
	end
end

local function defineMethods(className: string, methods: { [string]: (...any) -> ...any })
	for name, fn in methods do
		roblox.implementMethod(className, name, fn)
	end
end

local function defineCallback(className: string, name: string)
	roblox.implementProperty(className, name, function(instance: any)
		local bucket = state.callbacks[instance]
		return bucket and bucket[name]
	end, function(instance: any, value: any)
		local bucket = state.callbacks[instance]
		if not bucket then
			bucket = {}
			state.callbacks[instance] = bucket
		end
		bucket[name] = value
	end)
end

--------------------------------------------------------------------------
-- Datatype shims missing from Lune
--------------------------------------------------------------------------

local Vector3 = roblox.Vector3
local Vector2 = roblox.Vector2
local CFrame = roblox.CFrame
local Instance = roblox.Instance

local RandomShim = {}
do
	local RandomMT = { __rbxType = "Random" }
	RandomMT.__index = RandomMT
	local function nextRaw(self: any): number
		-- xorshift32
		local x = self._s
		x = bit32.bxor(x, bit32.lshift(x, 13))
		x = bit32.bxor(x, bit32.rshift(x, 17))
		x = bit32.bxor(x, bit32.lshift(x, 5))
		self._s = x
		return x / 4294967296
	end
	function RandomMT.NextNumber(self: any, min: number?, max: number?): number
		local value = nextRaw(self)
		if min ~= nil and max ~= nil then
			return min + value * (max - min)
		end
		return value
	end
	function RandomMT.NextInteger(self: any, min: number, max: number): number
		return min + math.floor(nextRaw(self) * (max - min + 1))
	end
	function RandomMT.NextUnitVector(self: any): any
		local theta = nextRaw(self) * math.pi * 2
		local z = nextRaw(self) * 2 - 1
		local r = math.sqrt(1 - z * z)
		return Vector3.new(r * math.cos(theta), r * math.sin(theta), z)
	end
	function RandomMT.Shuffle(self: any, list: { any })
		for i = #list, 2, -1 do
			local j = self:NextInteger(1, i)
			list[i], list[j] = list[j], list[i]
		end
	end
	function RandomMT.Clone(self: any): any
		return setmetatable({ _s = self._s }, RandomMT)
	end
	function RandomShim.new(seed: number?): any
		local s = bit32.band(math.floor(seed or 12345), 0xFFFFFFFF)
		if s == 0 then
			s = 0x9E3779B9
		end
		return setmetatable({ _s = s }, RandomMT)
	end
end

local TweenInfoShim = {}
function TweenInfoShim.new(
	time: number?,
	easingStyle: any,
	easingDirection: any,
	repeatCount: number?,
	reverses: boolean?,
	delayTime: number?
): any
	return tagged("TweenInfo", {
		Time = time or 1,
		EasingStyle = easingStyle or roblox.Enum.EasingStyle.Quad,
		EasingDirection = easingDirection or roblox.Enum.EasingDirection.Out,
		RepeatCount = repeatCount or 0,
		Reverses = reverses or false,
		DelayTime = delayTime or 0,
	})
end

local function newFilterParams(typeName: string): any
	local params = {
		FilterDescendantsInstances = {},
		FilterType = roblox.Enum.RaycastFilterType.Exclude,
		IgnoreWater = false,
		CollisionGroup = "Default",
		RespectCanCollide = false,
		BruteForceAllSlow = false,
		MaxParts = 0,
	}
	function params.AddToFilter(self: any, items: any)
		if type(items) == "table" then
			for _, item in items do
				table.insert(self.FilterDescendantsInstances, item)
			end
		else
			table.insert(self.FilterDescendantsInstances, items)
		end
	end
	return tagged(typeName, params)
end

local RaycastParamsShim = {
	new = function()
		return newFilterParams("RaycastParams")
	end,
}
local OverlapParamsShim = {
	new = function()
		return newFilterParams("OverlapParams")
	end,
}

local DateTimeShim = {}
do
	local function make(unixMillis: number): any
		local seconds = math.floor(unixMillis / 1000)
		local value = { UnixTimestamp = seconds, UnixTimestampMillis = unixMillis }
		function value.ToUniversalTime(_self: any): any
			local d = os.date("!*t", seconds) :: any
			return {
				Year = d.year,
				Month = d.month,
				Day = d.day,
				Hour = d.hour,
				Minute = d.min,
				Second = d.sec,
				Millisecond = unixMillis % 1000,
			}
		end
		value.ToLocalTime = value.ToUniversalTime
		function value.ToIsoDate(_self: any): string
			return os.date("!%Y-%m-%dT%H:%M:%SZ", seconds) :: string
		end
		function value.FormatUniversalTime(_self: any, _format: string, _locale: string): string
			return os.date("!%Y-%m-%d %H:%M:%S", seconds) :: string
		end
		value.FormatLocalTime = value.FormatUniversalTime
		return tagged("DateTime", value)
	end
	function DateTimeShim.now(): any
		return make(math.floor((EPOCH + state.clock) * 1000))
	end
	function DateTimeShim.fromUnixTimestamp(seconds: number): any
		return make(seconds * 1000)
	end
	function DateTimeShim.fromUnixTimestampMillis(millis: number): any
		return make(millis)
	end
end

--------------------------------------------------------------------------
-- Geometry helpers for shims
--------------------------------------------------------------------------

local function descendantParts(root: any): { any }
	local parts = {}
	if root:IsA("BasePart") then
		table.insert(parts, root)
	end
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function boundsOf(parts: { any }): (any, any)
	if #parts == 0 then
		return CFrame.new(), Vector3.new(0, 0, 0)
	end
	local minX, minY, minZ = math.huge, math.huge, math.huge
	local maxX, maxY, maxZ = -math.huge, -math.huge, -math.huge
	for _, part in parts do
		local cf = part.CFrame
		local size = part.Size
		local right, up, look = cf.RightVector, cf.UpVector, cf.LookVector
		local ex = math.abs(right.X) * size.X + math.abs(up.X) * size.Y + math.abs(look.X) * size.Z
		local ey = math.abs(right.Y) * size.X + math.abs(up.Y) * size.Y + math.abs(look.Y) * size.Z
		local ez = math.abs(right.Z) * size.X + math.abs(up.Z) * size.Y + math.abs(look.Z) * size.Z
		local p = cf.Position
		minX = math.min(minX, p.X - ex / 2)
		maxX = math.max(maxX, p.X + ex / 2)
		minY = math.min(minY, p.Y - ey / 2)
		maxY = math.max(maxY, p.Y + ey / 2)
		minZ = math.min(minZ, p.Z - ez / 2)
		maxZ = math.max(maxZ, p.Z + ez / 2)
	end
	local center = Vector3.new((minX + maxX) / 2, (minY + maxY) / 2, (minZ + maxZ) / 2)
	return CFrame.new(center), Vector3.new(maxX - minX, maxY - minY, maxZ - minZ)
end

local function modelPivot(model: any): any
	local primary = model.PrimaryPart
	if primary then
		return primary.CFrame
	end
	local bucket = state.callbacks[model]
	if bucket and bucket.__pivot then
		return bucket.__pivot
	end
	local cf = boundsOf(descendantParts(model))
	return cf
end

local function groundRaycast(origin: any, direction: any): any
	if direction.Y >= 0 or origin.Y <= 0 then
		return nil
	end
	local t = -origin.Y / direction.Y
	if t > 1 then
		return nil
	end
	local position = origin + direction * t
	return {
		Position = position,
		Normal = Vector3.new(0, 1, 0),
		Distance = (direction * t).Magnitude,
		Instance = state.game:GetService("Workspace"),
		Material = roblox.Enum.Material.Asphalt,
	}
end

--------------------------------------------------------------------------
-- Engine shims (installed once per process)
--------------------------------------------------------------------------

local function installShims()
	if shimsInstalled then
		return
	end
	shimsInstalled = true

	-- Instance ----------------------------------------------------------
	defineEvents("Instance", {
		"Changed",
		"ChildAdded",
		"ChildRemoved",
		"DescendantAdded",
		"DescendantRemoving",
		"AncestryChanged",
		"Destroying",
		"AttributeChanged",
	})
	defineMethods("Instance", {
		WaitForChild = function(instance: any, name: string): any
			return instance:FindFirstChild(name)
		end,
		GetPropertyChangedSignal = function(instance: any, property: string): any
			return instanceSignal(instance, "Property:" .. property)
		end,
		GetAttributeChangedSignal = function(instance: any, attribute: string): any
			return instanceSignal(instance, "Attribute:" .. attribute)
		end,
		IsAncestorOf = function(instance: any, other: any): boolean
			return other ~= nil and other:IsDescendantOf(instance)
		end,
	})

	-- DataModel ---------------------------------------------------------
	defineEvents("DataModel", { "Loaded", "Close" })
	defineMethods("DataModel", {
		IsLoaded = function(): boolean
			return true
		end,
		BindToClose = function(game: any, fn: () -> ())
			local bucket = state.callbacks[game]
			if not bucket then
				bucket = {}
				state.callbacks[game] = bucket
			end
			bucket.__close = bucket.__close or {}
			table.insert(bucket.__close, fn)
		end,
	})

	-- RunService --------------------------------------------------------
	defineEvents("RunService", {
		"Heartbeat",
		"Stepped",
		"PreSimulation",
		"PostSimulation",
		"PreRender",
		"RenderStepped",
		"PreAnimation",
	})
	defineMethods("RunService", {
		IsServer = function(): boolean
			return state.side == "server"
		end,
		IsClient = function(): boolean
			return state.side == "client"
		end,
		IsStudio = function(): boolean
			return true
		end,
		IsRunning = function(): boolean
			return true
		end,
		IsRunMode = function(): boolean
			return false
		end,
		IsEdit = function(): boolean
			return false
		end,
		BindToRenderStep = function(_service: any, name: string, priority: number, fn: (number) -> ())
			table.insert(state.renderSteps, { name = name, priority = priority, fn = fn })
			table.sort(state.renderSteps, function(a, b)
				return a.priority < b.priority
			end)
		end,
		UnbindFromRenderStep = function(_service: any, name: string)
			for index = #state.renderSteps, 1, -1 do
				if state.renderSteps[index].name == name then
					table.remove(state.renderSteps, index)
				end
			end
		end,
	})

	-- Players -----------------------------------------------------------
	defineEvents("Players", { "PlayerAdded", "PlayerRemoving" })
	defineMethods("Players", {
		GetPlayers = function(players: any): { any }
			local list = {}
			for _, child in players:GetChildren() do
				if child:IsA("Player") then
					table.insert(list, child)
				end
			end
			return list
		end,
		GetPlayerByUserId = function(players: any, userId: number): any
			for _, child in players:GetChildren() do
				if child:IsA("Player") and child.UserId == userId then
					return child
				end
			end
			return nil
		end,
		GetPlayerFromCharacter = function(players: any, character: any): any
			for _, child in players:GetChildren() do
				if child:IsA("Player") and child.Character == character then
					return child
				end
			end
			return nil
		end,
		GetUserThumbnailAsync = function(): (string, boolean)
			return "rbxasset://textures/ui/GuiImagePlaceholder.png", true
		end,
		GetNameFromUserIdAsync = function(_players: any, userId: number): string
			return "User" .. tostring(userId)
		end,
	})
	defineEvents("Player", { "CharacterAdded", "CharacterRemoving", "CharacterAppearanceLoaded", "Chatted", "Idled" })
	defineMethods("Player", {
		Kick = function(player: any, message: string?)
			local bucket = state.callbacks[player]
			if not bucket then
				bucket = {}
				state.callbacks[player] = bucket
			end
			bucket.__kicked = message or true
		end,
		LoadCharacter = function(player: any)
			local character = Instance.new("Model")
			character.Name = player.Name
			local root = Instance.new("Part")
			root.Name = "HumanoidRootPart"
			root.Size = Vector3.new(2, 2, 1)
			root.CFrame = CFrame.new(0, 3, 0)
			root.Parent = character
			local humanoid = Instance.new("Humanoid")
			humanoid.Parent = character
			character.PrimaryPart = root
			character.Parent = state.game:GetService("Workspace")
			player.Character = character
			instanceSignal(player, "CharacterAdded"):Fire(character)
		end,
		GetRankInGroup = function(): number
			return 0
		end,
		IsInGroup = function(): boolean
			return false
		end,
		RequestStreamAroundAsync = function() end,
		GetJoinData = function(): any
			return {}
		end,
		IsFriendsWith = function(): boolean
			return false
		end,
	})

	-- Workspace ---------------------------------------------------------
	local function cast(_workspace: any, origin: any, direction: any, params: any): any
		if state.raycast then
			return state.raycast(origin, direction, params)
		end
		return groundRaycast(origin, direction)
	end
	defineMethods("Workspace", {
		Raycast = cast,
		Spherecast = function(workspace: any, origin: any, _radius: number, direction: any, params: any): any
			return cast(workspace, origin, direction, params)
		end,
		Blockcast = function(workspace: any, cframe: any, _size: any, direction: any, params: any): any
			return cast(workspace, cframe.Position, direction, params)
		end,
		Shapecast = function(workspace: any, part: any, direction: any, params: any): any
			return cast(workspace, part.CFrame.Position, direction, params)
		end,
		GetServerTimeNow = function(): number
			return EPOCH + state.clock
		end,
		GetPartBoundsInBox = function(): { any }
			return {}
		end,
		GetPartBoundsInRadius = function(): { any }
			return {}
		end,
		GetPartsInPart = function(): { any }
			return {}
		end,
	})

	-- BasePart ----------------------------------------------------------
	defineEvents("BasePart", { "Touched", "TouchEnded" })
	defineMethods("BasePart", {
		GetPivot = function(part: any): any
			return part.CFrame
		end,
		PivotTo = function(part: any, cframe: any)
			part.CFrame = cframe
		end,
		SetNetworkOwner = function(part: any, owner: any)
			state.owners[part] = owner or false
		end,
		GetNetworkOwner = function(part: any): any
			local owner = state.owners[part]
			return if owner == false then nil else owner
		end,
		SetNetworkOwnershipAuto = function(part: any)
			state.owners[part] = nil
		end,
		CanSetNetworkOwnership = function(): (boolean, string?)
			return true, nil
		end,
		GetMass = function(part: any): number
			local size = part.Size
			return size.X * size.Y * size.Z * 0.7
		end,
		ApplyImpulse = function() end,
		ApplyImpulseAtPosition = function() end,
		ApplyAngularImpulse = function() end,
		GetVelocityAtPosition = function(part: any): any
			local ok, velocity = pcall(function()
				return part.AssemblyLinearVelocity
			end)
			return if ok then velocity else Vector3.new(0, 0, 0)
		end,
		GetTouchingParts = function(): { any }
			return {}
		end,
		GetConnectedParts = function(): { any }
			return {}
		end,
		GetRootPart = function(part: any): any
			return part
		end,
		CanCollideWith = function(): boolean
			return true
		end,
		IsGrounded = function(): boolean
			return false
		end,
		BreakJoints = function() end,
	})

	-- Model -------------------------------------------------------------
	defineMethods("Model", {
		GetPivot = modelPivot,
		PivotTo = function(model: any, target: any)
			local current = modelPivot(model)
			local delta = target * current:Inverse()
			for _, part in descendantParts(model) do
				part.CFrame = delta * part.CFrame
			end
			if not model.PrimaryPart then
				local bucket = state.callbacks[model]
				if not bucket then
					bucket = {}
					state.callbacks[model] = bucket
				end
				bucket.__pivot = target
			end
		end,
		GetBoundingBox = function(model: any): (any, any)
			return boundsOf(descendantParts(model))
		end,
		GetExtentsSize = function(model: any): any
			local _, size = boundsOf(descendantParts(model))
			return size
		end,
		MoveTo = function(model: any, position: any)
			local current = modelPivot(model)
			local delta = position - current.Position
			for _, part in descendantParts(model) do
				part.CFrame = part.CFrame + delta
			end
		end,
		ScaleTo = function() end,
		GetScale = function(): number
			return 1
		end,
		BreakJoints = function() end,
	})

	-- Humanoid / seats --------------------------------------------------
	defineEvents(
		"Humanoid",
		{ "Died", "Seated", "StateChanged", "HealthChanged", "Running", "Jumping", "MoveToFinished" }
	)
	defineMethods("Humanoid", {
		ChangeState = function() end,
		GetState = function(): any
			return roblox.Enum.HumanoidStateType.Running
		end,
		SetStateEnabled = function() end,
		TakeDamage = function() end,
		MoveTo = function() end,
		UnequipTools = function() end,
		ApplyDescription = function() end,
	})
	defineMethods("Seat", {
		Sit = function(seat: any, humanoid: any)
			instanceSignal(humanoid, "Seated"):Fire(true, seat)
		end,
	})
	defineMethods("VehicleSeat", {
		Sit = function(seat: any, humanoid: any)
			instanceSignal(humanoid, "Seated"):Fire(true, seat)
		end,
	})

	-- Remotes -----------------------------------------------------------
	local function sendRecord(remote: any, player: any, args: { any }): any
		return { name = remote.Name, remote = remote, player = player, args = args }
	end
	for _, className in { "RemoteEvent", "UnreliableRemoteEvent" } do
		defineEvents(className, { "OnServerEvent", "OnClientEvent" })
		defineMethods(className, {
			FireClient = function(remote: any, player: any, ...: any)
				table.insert(state.sent, sendRecord(remote, player, table.pack(...)))
			end,
			FireAllClients = function(remote: any, ...: any)
				table.insert(state.sent, sendRecord(remote, nil, table.pack(...)))
			end,
			FireServer = function(remote: any, ...: any)
				table.insert(state.fired, sendRecord(remote, state.localPlayer, table.pack(...)))
			end,
		})
	end
	defineCallback("RemoteFunction", "OnServerInvoke")
	defineCallback("RemoteFunction", "OnClientInvoke")
	defineMethods("RemoteFunction", {
		InvokeServer = function(remote: any, ...: any): ...any
			table.insert(state.fired, sendRecord(remote, state.localPlayer, table.pack(...)))
			local handler = state.invokeHandlers[remote.Name]
			if handler then
				return handler(...)
			end
			return nil
		end,
	})
	defineEvents("BindableEvent", { "Event" })
	defineMethods("BindableEvent", {
		Fire = function(bindable: any, ...: any)
			instanceSignal(bindable, "Event"):Fire(...)
		end,
	})
	defineCallback("BindableFunction", "OnInvoke")
	defineMethods("BindableFunction", {
		Invoke = function(bindable: any, ...: any): ...any
			local bucket = state.callbacks[bindable]
			if bucket and bucket.OnInvoke then
				return bucket.OnInvoke(...)
			end
			return nil
		end,
	})

	-- CollectionService -------------------------------------------------
	local function tagSignal(kind: string, tag: string): any
		local key = kind .. ":" .. tag
		-- per environment: controllers of an earlier test must not hear this one
		local signal = state.tagSignals[key]
		if not signal then
			signal = newSignal()
			state.tagSignals[key] = signal
		end
		return signal
	end
	defineMethods("CollectionService", {
		GetTagged = function(_service: any, tag: string): { any }
			local found = {}
			for _, descendant in state.game:GetDescendants() do
				if descendant:HasTag(tag) then
					table.insert(found, descendant)
				end
			end
			return found
		end,
		GetInstanceAddedSignal = function(_service: any, tag: string): any
			return tagSignal("added", tag)
		end,
		GetInstanceRemovedSignal = function(_service: any, tag: string): any
			return tagSignal("removed", tag)
		end,
		AddTag = function(_service: any, instance: any, tag: string)
			instance:AddTag(tag)
			tagSignal("added", tag):Fire(instance)
		end,
		RemoveTag = function(_service: any, instance: any, tag: string)
			instance:RemoveTag(tag)
			tagSignal("removed", tag):Fire(instance)
		end,
		HasTag = function(_service: any, instance: any, tag: string): boolean
			return instance:HasTag(tag)
		end,
		GetTags = function(_service: any, instance: any): { string }
			return instance:GetTags()
		end,
	})

	-- PhysicsService ----------------------------------------------------
	defineMethods("PhysicsService", {
		RegisterCollisionGroup = function(_service: any, name: string)
			state.collisionGroups[name] = true
		end,
		UnregisterCollisionGroup = function(_service: any, name: string)
			state.collisionGroups[name] = nil
		end,
		IsCollisionGroupRegistered = function(_service: any, name: string): boolean
			return state.collisionGroups[name] == true
		end,
		CollisionGroupSetCollidable = function(_service: any, a: string, b: string, _collidable: boolean)
			if not state.collisionGroups[a] or not state.collisionGroups[b] then
				error("collision group not registered: " .. a .. " / " .. b, 2)
			end
		end,
		CollisionGroupsAreCollidable = function(): boolean
			return true
		end,
		GetRegisteredCollisionGroups = function(): { any }
			local list = {}
			for name in state.collisionGroups do
				table.insert(list, { name = name, mask = 0 })
			end
			return list
		end,
	})

	-- TweenService ------------------------------------------------------
	defineMethods("TweenService", {
		Create = function(_service: any, instance: any, info: any, goals: { [string]: any }): any
			local tween = {
				Instance = instance,
				TweenInfo = info,
				PlaybackState = roblox.Enum.PlaybackState.Begin,
				Completed = newSignal(),
			}
			function tween.Play(self: any)
				for property, value in goals do
					instance[property] = value
				end
				self.PlaybackState = roblox.Enum.PlaybackState.Completed
				self.Completed:Fire(roblox.Enum.PlaybackState.Completed)
			end
			function tween.Cancel(self: any)
				self.PlaybackState = roblox.Enum.PlaybackState.Cancelled
			end
			function tween.Pause(self: any)
				self.PlaybackState = roblox.Enum.PlaybackState.Paused
			end
			function tween.Destroy(_self: any) end
			return tagged("Tween", tween)
		end,
		GetValue = function(_service: any, alpha: number): number
			return alpha
		end,
	})

	-- Misc services -----------------------------------------------------
	defineMethods("Debris", {
		AddItem = function(_service: any, instance: any, lifetime: number?)
			vtask.delay(lifetime or 10, function()
				pcall(function()
					instance:Destroy()
				end)
			end)
		end,
	})
	-- Assets arrive at once; a spec that wants them late sets
	-- `env.state.preload = function(list, callback) ... end`.
	defineMethods("ContentProvider", {
		PreloadAsync = function(_service: any, list: { any }, callback: ((string, any) -> ())?)
			if state.preload then
				state.preload(list, callback)
				return
			end
			for _, item in list do
				local id = if type(item) == "string" then item elseif item:IsA("ImageLabel") then item.Image else nil
				if callback and id then
					callback(id, roblox.Enum.AssetFetchStatus.Success)
				end
			end
		end,
	})
	local guidCounter = 0
	defineMethods("HttpService", {
		GenerateGUID = function(_service: any, wrap: boolean?): string
			guidCounter += 1
			local id = string.format("00000000-0000-4000-8000-%012d", guidCounter)
			return if wrap == false then id else "{" .. id .. "}"
		end,
		JSONEncode = function(_service: any, value: any): string
			return serde.encode("json", value)
		end,
		JSONDecode = function(_service: any, text: string): any
			return serde.decode("json", text)
		end,
	})
	defineMethods("StarterGui", {
		SetCore = function() end,
		GetCore = function(): any
			return nil
		end,
		SetCoreGuiEnabled = function() end,
		GetCoreGuiEnabled = function(): boolean
			return true
		end,
	})
	defineMethods("GuiService", {
		GetGuiInset = function(): (any, any)
			return Vector2.new(0, 0), Vector2.new(0, 0)
		end,
		IsTenFootInterface = function(): boolean
			return false
		end,
	})
	defineEvents("UserInputService", {
		"InputBegan",
		"InputEnded",
		"InputChanged",
		"TouchPinch",
		"LastInputTypeChanged",
		"TouchStarted",
		"TouchEnded",
		"TouchMoved",
		"GamepadConnected",
		"GamepadDisconnected",
		"JumpRequest",
		"WindowFocused",
		"WindowFocusReleased",
	})
	defineMethods("UserInputService", {
		GetLastInputType = function(): any
			return roblox.Enum.UserInputType.Keyboard
		end,
		GetGamepadConnected = function(): boolean
			return false
		end,
		GetConnectedGamepads = function(): { any }
			return {}
		end,
		IsKeyDown = function(): boolean
			return false
		end,
		IsGamepadButtonDown = function(): boolean
			return false
		end,
		IsMouseButtonPressed = function(): boolean
			return false
		end,
		GetGamepadState = function(): { any }
			return {}
		end,
		GetMouseLocation = function(): any
			return Vector2.new(0, 0)
		end,
		GetKeysPressed = function(): { any }
			return {}
		end,
		GetStringForKeyCode = function(_service: any, keyCode: any): string
			return keyCode.Name
		end,
	})
	defineMethods("ContextActionService", {
		BindAction = function(_service: any, name: string, fn: any, createTouchButton: boolean, ...: any)
			state.actions[name] = { fn = fn, touch = createTouchButton, inputs = table.pack(...) }
		end,
		BindActionAtPriority = function(
			_service: any,
			name: string,
			fn: any,
			createTouchButton: boolean,
			priority: number,
			...: any
		)
			state.actions[name] = { fn = fn, touch = createTouchButton, priority = priority, inputs = table.pack(...) }
		end,
		UnbindAction = function(_service: any, name: string)
			state.actions[name] = nil
		end,
		UnbindAllActions = function()
			table.clear(state.actions)
		end,
		SetTitle = function() end,
		SetImage = function() end,
		SetPosition = function() end,
		SetDescription = function() end,
		GetButton = function(): any
			return nil
		end,
	})

	-- GUI / prompt / audio events --------------------------------------
	defineEvents("GuiObject", {
		"InputBegan",
		"InputEnded",
		"InputChanged",
		"MouseEnter",
		"MouseLeave",
		"MouseMoved",
		"TouchTap",
		"TouchLongPress",
		"SelectionGained",
		"SelectionLost",
	})
	defineEvents("GuiButton", {
		"Activated",
		"MouseButton1Click",
		"MouseButton1Down",
		"MouseButton1Up",
		"MouseButton2Click",
	})
	defineEvents("TextBox", { "FocusLost", "Focused", "ReturnPressedFromOnScreenKeyboard" })
	defineMethods("TextBox", {
		IsFocused = function(): boolean
			return false
		end,
		CaptureFocus = function() end,
		ReleaseFocus = function() end,
	})
	defineEvents(
		"ProximityPrompt",
		{ "Triggered", "TriggerEnded", "PromptShown", "PromptHidden", "PromptButtonHoldBegan" }
	)
	defineEvents("ClickDetector", { "MouseClick", "MouseHoverEnter", "MouseHoverLeave" })
	defineEvents("Sound", { "Ended", "Played", "Stopped", "Loaded", "DidLoop" })
	defineMethods("Sound", {
		Play = function(sound: any)
			pcall(function()
				sound.Playing = true
			end)
		end,
		Stop = function(sound: any)
			pcall(function()
				sound.Playing = false
			end)
		end,
		Pause = function(sound: any)
			pcall(function()
				sound.Playing = false
			end)
		end,
		Resume = function(sound: any)
			pcall(function()
				sound.Playing = true
			end)
		end,
	})
	defineMethods("SoundService", {
		PlayLocalSound = function() end,
	})
	for _, className in { "AudioPlayer", "AudioTextToSpeech" } do
		defineEvents(className, { "Ended", "Looped" })
		defineMethods(className, {
			Play = function() end,
			Stop = function() end,
			Pause = function() end,
		})
	end
	defineMethods("ParticleEmitter", {
		Emit = function() end,
		Clear = function() end,
	})
	defineMethods("Camera", {
		WorldToViewportPoint = function(_camera: any, position: any): (any, boolean)
			return Vector3.new(position.X, position.Y, 10), true
		end,
		WorldToScreenPoint = function(_camera: any, position: any): (any, boolean)
			return Vector3.new(position.X, position.Y, 10), true
		end,
		ViewportPointToRay = function(_camera: any, x: number, y: number): any
			return roblox.Ray.new(Vector3.new(x, y, 0), Vector3.new(0, 0, -1))
		end,
	})
	defineMethods("Terrain", {
		FillBlock = function() end,
		FillBall = function() end,
		FillWedge = function() end,
		FillCylinder = function() end,
		FillRegion = function() end,
		Clear = function() end,
		WriteVoxels = function() end,
		SetMaterialColor = function() end,
	})
	defineMethods("Lighting", {
		GetSunDirection = function(): any
			return Vector3.new(0, 1, 0)
		end,
		GetMinutesAfterMidnight = function(lighting: any): number
			local ok, clockTime = pcall(function()
				return lighting.ClockTime
			end)
			return (if ok then clockTime else 14) * 60
		end,
		SetMinutesAfterMidnight = function(lighting: any, minutes: number)
			lighting.ClockTime = minutes / 60
		end,
	})

	local context = {
		state = state,
		roblox = roblox,
		newSignal = newSignal,
		instanceSignal = instanceSignal,
		defineEvents = defineEvents,
		defineMethods = defineMethods,
		defineCallback = defineCallback,
		tagged = tagged,
		task = vtask,
		epoch = EPOCH,
	}
	for _, extension in shimExtensions do
		extension(context)
	end
end

-- Extra shims (service mocks etc.) register here before the first Env.new.
function Env.extend(extension: (ctx: any) -> ())
	table.insert(shimExtensions, extension)
	if shimsInstalled then
		extension({
			state = state,
			roblox = roblox,
			newSignal = newSignal,
			instanceSignal = instanceSignal,
			defineEvents = defineEvents,
			defineMethods = defineMethods,
			defineCallback = defineCallback,
			tagged = tagged,
			task = vtask,
			epoch = EPOCH,
		})
	end
end

--------------------------------------------------------------------------
-- Module loading
--------------------------------------------------------------------------

local globalsFor: (script: any) -> { [string]: any }

local function requireModule(target: any): any
	if rbxTypeof(target) ~= "Instance" or not target:IsA("ModuleScript") then
		error(
			"require: expected a ModuleScript instance, got " .. rbxTypeof(target) .. " (" .. tostring(target) .. ")",
			2
		)
	end
	local entry = state.modules[target]
	if entry then
		if not entry.loaded then
			error("require: cyclic dependency involving " .. target:GetFullName(), 2)
		end
		return entry.value
	end
	entry = { loaded = false, value = nil }
	state.modules[target] = entry
	local chunk = luau.load(target.Source, {
		debugName = target:GetFullName(),
		environment = globalsFor(target),
	})
	local results = table.pack(chunk())
	if results.n ~= 1 then
		error("module " .. target:GetFullName() .. " must return exactly one value", 2)
	end
	entry.value = results[1]
	entry.loaded = true
	return entry.value
end

local function wrappedPrint(...: any)
	local parts = {}
	for index = 1, select("#", ...) do
		parts[index] = tostring((select(index, ...)))
	end
	local line = table.concat(parts, " ")
	table.insert(state.prints, line)
	if state.verbose then
		print(line)
	end
end

local function wrappedWarn(...: any)
	local parts = {}
	for index = 1, select("#", ...) do
		parts[index] = tostring((select(index, ...)))
	end
	local line = table.concat(parts, " ")
	table.insert(state.warnings, line)
	if state.verbose then
		print("[warn] " .. line)
	end
end

local virtualOs = {
	clock = function(): number
		return state.clock
	end,
	time = function(value: any): number
		if value ~= nil then
			return os.time(value)
		end
		return math.floor(EPOCH + state.clock)
	end,
	date = function(format: string?, time: number?): any
		return os.date(format, time or math.floor(EPOCH + state.clock))
	end,
	difftime = os.difftime,
}

local wrappedInstance = {
	new = function(className: string, parent: any): any
		local instance = Instance.new(className)
		if parent ~= nil then
			instance.Parent = parent
		end
		return instance
	end,
	fromExisting = function(existing: any): any
		return existing:Clone()
	end,
}

globalsFor = function(script: any): { [string]: any }
	local game = state.game
	local globals: { [string]: any } = {
		script = script,
		game = game,
		workspace = game:GetService("Workspace"),
		require = requireModule,
		task = vtask,
		os = virtualOs,
		typeof = rbxTypeof,
		print = wrappedPrint,
		warn = wrappedWarn,
		tick = function(): number
			return EPOCH + state.clock
		end,
		time = function(): number
			return state.clock
		end,
		elapsedTime = function(): number
			return state.clock
		end,
		shared = {},
		_G = {},
		Instance = wrappedInstance,
		Enum = roblox.Enum,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		Vector3int16 = roblox.Vector3int16,
		Vector2int16 = roblox.Vector2int16,
		CFrame = roblox.CFrame,
		Color3 = roblox.Color3,
		ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
		NumberRange = roblox.NumberRange,
		NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint,
		UDim = roblox.UDim,
		UDim2 = roblox.UDim2,
		Rect = roblox.Rect,
		Ray = roblox.Ray,
		Region3 = roblox.Region3,
		BrickColor = roblox.BrickColor,
		Font = roblox.Font,
		PhysicalProperties = roblox.PhysicalProperties,
		Axes = roblox.Axes,
		Faces = roblox.Faces,
		Content = roblox.Content,
		Random = RandomShim,
		TweenInfo = TweenInfoShim,
		RaycastParams = RaycastParamsShim,
		OverlapParams = OverlapParamsShim,
		DateTime = DateTimeShim,
	}
	for name, value in state.extraGlobals do
		globals[name] = value
	end
	return globals
end

--------------------------------------------------------------------------
-- Public API
--------------------------------------------------------------------------

export type Options = { side: ("server" | "client")? }

local function resolvePath(path: string): any
	local current = state.game
	for index, segment in string.split(path, "/") do
		local nextInstance
		if index == 1 then
			local ok, service = pcall(function()
				return current:GetService(segment)
			end)
			nextInstance = if ok then service else current:FindFirstChild(segment)
		else
			nextInstance = current:FindFirstChild(segment)
		end
		if not nextInstance then
			error("path not found: " .. path .. " (at '" .. segment .. "')", 3)
		end
		current = nextInstance
	end
	return current
end

function Env.new(options: Options?): any
	local opts: Options = options or {}
	installShims()

	if not pristine then
		error("build/test.rbxl is missing — run tools/check.sh build", 2)
	end
	local dataModel = roblox.Instance.new("DataModel")
	for _, child in pristine:GetChildren() do
		child:Clone().Parent = dataModel
	end
	state.game = dataModel
	state.side = opts.side or "server"
	state.clock = 0
	state.seq = 0
	state.timers = {}
	state.deferred = {}
	state.signals = {}
	state.tagSignals = {}
	state.modules = {}
	state.callbacks = {}
	state.renderSteps = {}
	state.sent = {}
	state.fired = {}
	state.errors = {}
	state.warnings = {}
	state.prints = {}
	state.owners = {}
	state.collisionGroups = { Default = true }
	state.actions = {}
	state.invokeHandlers = {}
	state.raycast = nil
	state.localPlayer = nil

	local game = state.game
	local workspace = game:GetService("Workspace")
	local players = game:GetService("Players")
	local lighting = game:GetService("Lighting")

	-- Seed commonly read engine properties that have no stored default.
	pcall(function()
		game.PlaceId = 0
	end)
	pcall(function()
		game.GameId = 0
	end)
	pcall(function()
		game.JobId = ""
	end)
	pcall(function()
		game.PrivateServerId = ""
	end)
	pcall(function()
		game.PrivateServerOwnerId = 0
	end)
	pcall(function()
		lighting.ClockTime = 14
	end)

	local env = {}
	env.game = game
	env.workspace = workspace
	env.state = state
	env.roblox = roblox
	env.task = vtask

	-- env.require("ReplicatedStorage/Shared/Core/Rng") or env.require(instance)
	function env.require(target: any): any
		if type(target) == "string" then
			target = resolvePath(target)
		end
		local value = requireModule(target)
		flushDeferred()
		return value
	end

	function env.find(path: string): any
		return resolvePath(path)
	end

	-- Advances virtual time. Fires scheduler timers and the RunService
	-- frame events once per step.
	function env.advance(dt: number?, steps: number?)
		local stepDt = dt or 1 / 60
		local runService = game:GetService("RunService")
		for _ = 1, steps or 1 do
			state.clock += stepDt
			runTimers()
			if state.side == "client" then
				for _, binding in table.clone(state.renderSteps) do
					vtask.spawn(binding.fn, stepDt)
				end
				instanceSignal(runService, "PreRender"):Fire(stepDt)
				instanceSignal(runService, "RenderStepped"):Fire(stepDt)
				instanceSignal(runService, "PreAnimation"):Fire(stepDt)
			end
			instanceSignal(runService, "Stepped"):Fire(state.clock, stepDt)
			instanceSignal(runService, "PreSimulation"):Fire(stepDt)
			instanceSignal(runService, "PostSimulation"):Fire(stepDt)
			instanceSignal(runService, "Heartbeat"):Fire(stepDt)
			flushDeferred()
		end
	end

	function env.flush()
		flushDeferred()
		runTimers()
	end

	function env.clock(): number
		return state.clock
	end

	function env.serverTime(): number
		return EPOCH + state.clock
	end

	-- Shim signal behind an engine event, so a test can fire it:
	--   env.signal(part, "Touched"):Fire(otherPart)
	function env.signal(instance: any, name: string): any
		return instanceSignal(instance, name)
	end

	function env.setGlobal(name: string, value: any)
		state.extraGlobals[name] = value
	end

	-- Replace workspace:Raycast (and the shape casts). Default: ground plane y = 0.
	function env.setRaycast(fn: ((origin: any, direction: any, params: any) -> any)?)
		state.raycast = fn
	end

	function env.addPlayer(name: string?, userId: number?): any
		local player = Instance.new("Player")
		local id = userId or (1000 + #players:GetChildren())
		player.Name = name or ("Player" .. tostring(id))
		player.UserId = id
		pcall(function()
			player.DisplayName = player.Name
		end)
		pcall(function()
			player.AccountAge = 400
		end)
		player.Parent = players
		if state.side == "client" and not state.localPlayer then
			state.localPlayer = player
			players.LocalPlayer = player
			local playerGui = Instance.new("PlayerGui")
			playerGui.Parent = player
			local playerScripts = Instance.new("PlayerScripts")
			playerScripts.Parent = player
		end
		instanceSignal(players, "PlayerAdded"):Fire(player)
		return player
	end

	function env.removePlayer(player: any)
		instanceSignal(players, "PlayerRemoving"):Fire(player)
		player.Parent = nil
	end

	function env.kicked(player: any): any
		local bucket = state.callbacks[player]
		return bucket and bucket.__kicked
	end

	local function findRemote(name: string): any
		local folder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")
		local remote = folder and folder:FindFirstChild(name)
		if not remote then
			error("remote not found: " .. name .. " (was Net.setup() called?)", 3)
		end
		return remote
	end

	-- Server side: simulate a client firing a remote.
	function env.fireRemote(name: string, player: any, ...: any)
		instanceSignal(findRemote(name), "OnServerEvent"):Fire(player, ...)
	end

	-- Server side: simulate a client invoking a RemoteFunction.
	function env.invokeRemote(name: string, player: any, ...: any): ...any
		local bucket = state.callbacks[findRemote(name)]
		local handler = bucket and bucket.OnServerInvoke
		if not handler then
			error("no OnServerInvoke handler for " .. name, 2)
		end
		return handler(player, ...)
	end

	-- Client side: simulate the server firing a remote at this client.
	function env.receive(name: string, ...: any)
		instanceSignal(findRemote(name), "OnClientEvent"):Fire(...)
	end

	-- Client side: stub what InvokeServer returns for a RemoteFunction.
	function env.onInvoke(name: string, handler: (...any) -> ...any)
		state.invokeHandlers[name] = handler
	end

	-- Records of server -> client sends ({ name, player?, args }).
	function env.sent(name: string?, player: any): { any }
		local found = {}
		for _, record in state.sent do
			if
				(name == nil or record.name == name)
				and (player == nil or record.player == nil or record.player == player)
			then
				table.insert(found, record)
			end
		end
		return found
	end

	function env.lastSent(name: string, player: any): any
		local found = env.sent(name, player)
		return found[#found]
	end

	function env.clearSent()
		table.clear(state.sent)
	end

	-- Records of client -> server sends ({ name, args }).
	function env.fired(name: string?): { any }
		local found = {}
		for _, record in state.fired do
			if name == nil or record.name == name then
				table.insert(found, record)
			end
		end
		return found
	end

	function env.clearFired()
		table.clear(state.fired)
	end

	function env.errors(): { any }
		return state.errors
	end

	function env.clearErrors()
		table.clear(state.errors)
	end

	function env.warnings(): { string }
		return state.warnings
	end

	function env.prints(): { string }
		return state.prints
	end

	-- Runs a Script / LocalScript instance as its own thread.
	function env.runScript(target: any)
		if type(target) == "string" then
			target = resolvePath(target)
		end
		local chunk = luau.load(target.Source, {
			debugName = target:GetFullName(),
			environment = globalsFor(target),
		})
		vtask.spawn(chunk)
		flushDeferred()
	end

	-- Boots the game the way Roblox would for this side: runs the server
	-- entry script, or (client) clones StarterPlayerScripts into the local
	-- player's PlayerScripts and runs the client entry script.
	function env.boot()
		if state.side == "server" then
			env.runScript("ServerScriptService/Server/Main")
		else
			if not state.localPlayer then
				env.addPlayer("LocalTester", 1)
			end
			local source = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts")
			local playerScripts = state.localPlayer:FindFirstChildOfClass("PlayerScripts")
			local client = source:FindFirstChild("Client"):Clone()
			client.Parent = playerScripts
			env.runScript(client:FindFirstChild("Main"))
		end
	end

	function env.bindActions(): { [string]: any }
		return state.actions
	end

	return env
end

return Env
