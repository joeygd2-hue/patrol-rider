--!strict
--[[
	Signal — lightweight event primitive used for all in-process messaging.

	* Handlers run in their own coroutine (a yielding or erroring handler never
	  blocks or breaks the other handlers).
	* A handler connected during a Fire is not invoked by that Fire.
	* Disconnecting during a Fire is safe.

	Usage:
		local changed = Signal.new() :: Signal.Signal<number, string>
		local conn = changed:Connect(function(n, s) ... end)
		changed:Fire(1, "a")
		conn:Disconnect()
]]

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

export type Signal<T...> = {
	Connect: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Once: (self: Signal<T...>, fn: (T...) -> ()) -> Connection,
	Fire: (self: Signal<T...>, T...) -> (),
	Wait: (self: Signal<T...>) -> T...,
	DisconnectAll: (self: Signal<T...>) -> (),
	Destroy: (self: Signal<T...>) -> (),
}

type Node = {
	Connected: boolean,
	_fn: (...any) -> (),
	_next: Node?,
	_signal: any,
	Disconnect: (self: any) -> (),
}

local Signal = {}
Signal.__index = Signal

local ConnectionClass = {}
ConnectionClass.__index = ConnectionClass

function ConnectionClass.Disconnect(self: any)
	if not self.Connected then
		return
	end
	self.Connected = false
	local signal = self._signal
	if signal._head == self then
		signal._head = self._next
	else
		local prev = signal._head
		while prev and prev._next ~= self do
			prev = prev._next
		end
		if prev then
			prev._next = self._next
		end
	end
end

-- A single reusable runner coroutine avoids allocating a thread per handler
-- call in the common case where handlers do not yield.
local freeRunner: thread? = nil

local function acquireRunnerAndCall(fn: (...any) -> (), ...: any)
	local runner = freeRunner
	freeRunner = nil
	fn(...)
	freeRunner = runner
end

local function runnerLoop()
	while true do
		acquireRunnerAndCall(coroutine.yield())
	end
end

function Signal.new(): any
	return setmetatable({ _head = nil :: Node? }, Signal)
end

function Signal.Connect(self: any, fn: (...any) -> ()): Connection
	local node = setmetatable({
		Connected = true,
		_fn = fn,
		_next = self._head,
		_signal = self,
	}, ConnectionClass)
	self._head = node
	return node :: any
end

function Signal.Once(self: any, fn: (...any) -> ()): Connection
	local conn: Connection
	local fired = false
	conn = self:Connect(function(...)
		if fired then
			return
		end
		fired = true
		conn:Disconnect()
		fn(...)
	end)
	return conn
end

function Signal.Fire(self: any, ...: any)
	local node: Node? = self._head
	while node do
		if node.Connected then
			if not freeRunner then
				freeRunner = coroutine.create(runnerLoop)
				coroutine.resume(freeRunner :: thread)
			end
			task.spawn(freeRunner :: thread, node._fn, ...)
		end
		node = node._next
	end
end

function Signal.Wait(self: any): ...any
	local thread = coroutine.running()
	local conn: Connection
	conn = self:Connect(function(...)
		conn:Disconnect()
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

function Signal.DisconnectAll(self: any)
	local node: Node? = self._head
	while node do
		node.Connected = false
		node = node._next
	end
	self._head = nil
end

Signal.Destroy = Signal.DisconnectAll

return Signal
