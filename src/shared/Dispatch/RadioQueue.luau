--!strict
--[[
	RadioQueue — one radio channel: lines never overlap. Pure (explicit
	`now`), so DispatchService and the tests drive it the same way.

		local queue = RadioQueue.new()
		queue:push(now, line, { priority = 2, key = "pursuit-update", ttl = 8 })
		local line = queue:pop(now)      -- nil while a line is still playing

	Rules (research/02 §4.2)
	  * one line at a time; the next starts when the previous has had time
	    to be read / spoken (estimated from its length),
	  * a higher priority line goes ahead of everything queued below it,
	  * a queued line older than its time-to-live is dropped (stale),
	  * a line pushed with a `key` replaces a queued line with the same key
	    (a newer pursuit update supersedes an older one).
]]

export type Options = {
	priority: number?, -- 1 routine .. 3 emergency (default: 1)
	key: string?, -- replace a queued line with the same key
	ttl: number?, -- seconds a queued line stays worth saying
	duration: number?, -- seconds the line occupies the channel
}

type Entry<T> = { line: T, priority: number, key: string?, expires: number, duration: number, order: number }

export type RadioQueue<T> = {
	push: (self: RadioQueue<T>, now: number, line: T, options: Options?) -> (),
	pop: (self: RadioQueue<T>, now: number) -> T?,
	size: (self: RadioQueue<T>) -> number,
	busyUntil: (self: RadioQueue<T>) -> number,
	clear: (self: RadioQueue<T>) -> (),
}

local RadioQueue = {}
RadioQueue.__index = RadioQueue

RadioQueue.defaultTtl = { 6, 10, 20 } -- by priority
RadioQueue.maxQueued = 8

-- Seconds a subtitle needs on the channel (about 17 characters per second).
function RadioQueue.estimateDuration(text: string): number
	return math.clamp(0.9 + #text * 0.058, 1.2, 9)
end

function RadioQueue.new(): RadioQueue<any>
	local self = setmetatable({
		_entries = {} :: { Entry<any> },
		_busyUntil = 0,
		_order = 0,
	}, RadioQueue)
	return (self :: any) :: RadioQueue<any>
end

-- Queues a line.
function RadioQueue.push(self: any, now: number, line: any, options: Options?)
	local opts: Options = options or {}
	local priority = math.clamp(math.floor(opts.priority or 1), 1, 3)
	local entries: { Entry<any> } = self._entries
	if opts.key then
		for index = #entries, 1, -1 do
			if entries[index].key == opts.key then
				table.remove(entries, index)
			end
		end
	end
	self._order += 1
	table.insert(entries, {
		line = line,
		priority = priority,
		key = opts.key,
		expires = now + (opts.ttl or RadioQueue.defaultTtl[priority]),
		duration = opts.duration or 2,
		order = self._order,
	})
	-- never let a backlog build: the oldest, least important line goes first
	while #entries > RadioQueue.maxQueued do
		local worst = 1
		for index = 2, #entries do
			local candidate, current = entries[index], entries[worst]
			if
				candidate.priority < current.priority
				or (candidate.priority == current.priority and candidate.order < current.order)
			then
				worst = index
			end
		end
		table.remove(entries, worst)
	end
end

-- The next line to transmit, or nil while the channel is busy or empty.
function RadioQueue.pop(self: any, now: number): any
	local entries: { Entry<any> } = self._entries
	for index = #entries, 1, -1 do
		if entries[index].expires < now then
			table.remove(entries, index)
		end
	end
	if now < self._busyUntil or #entries == 0 then
		return nil
	end
	local best = 1
	for index = 2, #entries do
		local candidate, current = entries[index], entries[best]
		if
			candidate.priority > current.priority
			or (candidate.priority == current.priority and candidate.order < current.order)
		then
			best = index
		end
	end
	local entry = table.remove(entries, best) :: Entry<any>
	self._busyUntil = now + entry.duration
	return entry.line
end

-- Lines waiting.
function RadioQueue.size(self: any): number
	return #self._entries
end

-- Time at which the channel is free again.
function RadioQueue.busyUntil(self: any): number
	return self._busyUntil
end

-- Drops everything queued (the line on air finishes).
function RadioQueue.clear(self: any)
	table.clear(self._entries)
end

return RadioQueue
