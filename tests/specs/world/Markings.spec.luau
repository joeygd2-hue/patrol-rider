-- Roads marking helpers: dash intervals and marker stations (pure).

return function(t)
	local expect = t.expect
	local env, Roads

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Roads = env.require("ReplicatedStorage/Shared/World/Build/Roads")
	end)

	t.it("produces 11-stud dashes every 44 studs with a phase fixed at distance 0", function()
		local pieces = Roads.dashIntervals(0, 440, 11, 33)
		expect(#pieces).toBe(10)
		for index, piece in pieces do
			expect(piece[1]).toBeNear((index - 1) * 44, 1e-9)
			expect(piece[2] - piece[1]).toBeNear(11, 1e-9)
		end
	end)

	t.it("keeps the pattern continuous when a line is split into runs", function()
		local seed = 7
		local function nextLength(): number -- small LCG: 5..120 studs
			seed = (seed * 1103515245 + 12345) % 2147483648
			return 5 + 115 * seed / 2147483648
		end
		local whole = Roads.dashIntervals(0, 2000, 11, 33, 0)
		local wholeLength = 0
		for _, piece in whole do
			wholeLength += piece[2] - piece[1]
		end
		local start, splitLength = 0, 0
		while start < 2000 do
			local length = math.min(nextLength(), 2000 - start)
			for _, piece in Roads.dashIntervals(start, length, 11, 33, 0) do
				expect(piece[1]).toBeGreaterOrEqual(start - 1e-9)
				expect(piece[2]).toBeLessOrEqual(start + length + 1e-9)
				expect(piece[2] - piece[1]).toBeLessOrEqual(11 + 1e-9)
				-- every piece lies inside a dash of the global pattern
				expect(piece[1] % 44).toBeLessOrEqual(11 + 1e-6)
				splitLength += piece[2] - piece[1]
			end
			start += length
		end
		expect(splitLength).toBeNear(wholeLength, 1e-6)
		expect(wholeLength / 2000).toBeNear(0.25, 0.01)
	end)

	t.it("drops slivers shorter than the minimum", function()
		local pieces = Roads.dashIntervals(10.8, 100, 11, 33) -- first dash would be 0.2 long
		expect(pieces[1][1]).toBeNear(44, 1e-9)
	end)

	t.it("places markers every N studs at a fixed phase across runs", function()
		local stations = {}
		local start = 0
		for _, length in { 50, 13, 200, 7, 400 } do
			for _, s in Roads.markerStations(start, length, 88, 27.5) do
				expect(s).toBeGreaterOrEqual(start)
				expect(s).toBeLessThan(start + length)
				table.insert(stations, s)
			end
			start += length
		end
		for index, s in stations do
			expect(s).toBeNear(27.5 + (index - 1) * 88, 1e-9)
		end
		expect(#stations).toBe(math.floor((670 - 27.5) / 88) + 1)
	end)
end
