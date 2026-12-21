-- RadioQueue: one radio channel, lines never overlap.

return function(t)
	local expect = t.expect
	local env, RadioQueue

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		RadioQueue = env.require("ReplicatedStorage/Shared/Dispatch/RadioQueue")
	end)

	t.it("transmits one line at a time, in order", function()
		local queue = RadioQueue.new()
		queue:push(0, "first", { duration = 3 })
		queue:push(0, "second", { duration = 2 })
		expect(queue:size()).toBe(2)
		expect(queue:pop(0)).toBe("first")
		expect(queue:busyUntil()).toBe(3)
		expect(queue:pop(1)).toBeNil() -- still on air
		expect(queue:pop(2.9)).toBeNil()
		expect(queue:pop(3)).toBe("second")
		expect(queue:pop(4.9)).toBeNil()
		expect(queue:pop(5)).toBeNil() -- nothing left
		expect(queue:size()).toBe(0)
	end)

	t.it("a higher priority line goes ahead of queued lower ones", function()
		local queue = RadioQueue.new()
		queue:push(0, "on air", { duration = 2 })
		expect(queue:pop(0)).toBe("on air")
		queue:push(0.1, "routine", { priority = 1, duration = 1, ttl = 30 })
		queue:push(0.2, "update", { priority = 2, duration = 1, ttl = 30 })
		queue:push(0.3, "emergency", { priority = 3, duration = 1, ttl = 30 })
		queue:push(0.4, "second update", { priority = 2, duration = 1, ttl = 30 })
		-- the line on air is never cut off
		expect(queue:pop(1)).toBeNil()
		expect(queue:pop(2)).toBe("emergency")
		expect(queue:pop(3)).toBe("update")
		expect(queue:pop(4)).toBe("second update")
		expect(queue:pop(5)).toBe("routine")
	end)

	t.it("drops queued lines that have gone stale", function()
		local queue = RadioQueue.new()
		queue:push(0, "long call", { priority = 3, duration = 9 })
		expect(queue:pop(0)).toBe("long call")
		queue:push(1, "routine chatter", { priority = 1 }) -- default ttl 6 s
		queue:push(1, "pursuit update", { priority = 2 }) -- default ttl 10 s
		queue:push(1, "kept", { priority = 1, ttl = 60 })
		expect(queue:pop(9)).toBe("pursuit update")
		expect(queue:size()).toBe(1) -- the routine line expired at 7 s
		expect(queue:pop(11)).toBe("kept")
		expect(RadioQueue.defaultTtl[1]).toBeLessThan(RadioQueue.defaultTtl[3])
	end)

	t.it("a newer line with the same key replaces the queued one", function()
		local queue = RadioQueue.new()
		queue:push(0, "on air", { duration = 5 })
		queue:pop(0)
		queue:push(1, "suspect now northbound", { priority = 2, key = "update", ttl = 30 })
		queue:push(2, "something else", { priority = 2, ttl = 30 })
		queue:push(3, "suspect now westbound", { priority = 2, key = "update", ttl = 30 })
		expect(queue:size()).toBe(2)
		expect(queue:pop(5)).toBe("something else")
		expect(queue:pop(7)).toBe("suspect now westbound")
		expect(queue:pop(9)).toBeNil()
	end)

	t.it("never builds a backlog: the least important, oldest lines go first", function()
		local queue = RadioQueue.new()
		for index = 1, 20 do
			queue:push(index * 0.01, "routine " .. index, { priority = 1, ttl = 600, duration = 1 })
		end
		queue:push(1, "urgent", { priority = 3, ttl = 600, duration = 1 })
		expect(queue:size()).toBe(RadioQueue.maxQueued)
		expect(queue:pop(2)).toBe("urgent")
		expect(queue:pop(3)).toBe("routine 14") -- 1..13 were pushed out
		queue:clear()
		expect(queue:size()).toBe(0)
	end)

	t.it("estimates how long a subtitle occupies the channel", function()
		expect(RadioQueue.estimateDuration("Copy.")).toBe(1.2)
		local medium = RadioQueue.estimateDuration(string.rep("x", 100))
		expect(medium).toBeBetween(6, 7)
		expect(RadioQueue.estimateDuration(string.rep("x", 280))).toBe(9)
	end)
end
