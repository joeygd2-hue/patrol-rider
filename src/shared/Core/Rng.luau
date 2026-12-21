--!strict
--[[
	Rng — small deterministic PRNG (mulberry32) written in plain Luau so the
	same seed yields the same sequence on the server, on every client and in
	the offline test runner. Used for city generation, traffic spawning and
	anything else that must agree across machines.

		local rng = Rng.new(1234)
		rng:NextNumber()            -- [0, 1)
		rng:NextInteger(1, 6)       -- inclusive
		rng:Range(-5, 5)            -- float in [a, b)
		rng:Chance(0.25)            -- boolean
		rng:Pick(list)
		rng:Fork("buildings")       -- independent, reproducible sub-stream
]]

local Rng = {}
Rng.__index = Rng

export type Rng = {
	NextNumber: (self: Rng) -> number,
	NextInteger: (self: Rng, min: number, max: number) -> number,
	Range: (self: Rng, min: number, max: number) -> number,
	Chance: (self: Rng, probability: number) -> boolean,
	Pick: <T>(self: Rng, list: { T }) -> T,
	PickWeighted: <T>(self: Rng, list: { T }, weights: { number }) -> T,
	Shuffle: <T>(self: Rng, list: { T }) -> { T },
	Fork: (self: Rng, label: string) -> Rng,
}

-- 32-bit integer multiply without losing precision in doubles.
local function imul(a: number, b: number): number
	local aHigh = bit32.rshift(a, 16)
	local aLow = bit32.band(a, 0xFFFF)
	local bHigh = bit32.rshift(b, 16)
	local bLow = bit32.band(b, 0xFFFF)
	local low = aLow * bLow
	local mid = bit32.band(aHigh * bLow + aLow * bHigh, 0xFFFF)
	return bit32.band(low + mid * 65536, 0xFFFFFFFF)
end

local function hashString(text: string): number
	-- FNV-1a, 32 bit
	local hash = 2166136261
	for i = 1, #text do
		hash = bit32.bxor(hash, string.byte(text, i))
		hash = imul(hash, 16777619)
	end
	return hash
end

function Rng.new(seed: number): Rng
	local state = bit32.band(math.floor(seed), 0xFFFFFFFF)
	return (setmetatable({ _state = state, _seed = state }, Rng) :: any) :: Rng
end

function Rng.NextNumber(self: any): number
	local state = bit32.band(self._state + 0x6D2B79F5, 0xFFFFFFFF)
	self._state = state
	local t = imul(bit32.bxor(state, bit32.rshift(state, 15)), bit32.bor(state, 1))
	t = bit32.bxor(t, bit32.band(t + imul(bit32.bxor(t, bit32.rshift(t, 7)), bit32.bor(t, 61)), 0xFFFFFFFF))
	return bit32.bxor(t, bit32.rshift(t, 14)) / 4294967296
end

function Rng.NextInteger(self: any, min: number, max: number): number
	if max < min then
		min, max = max, min
	end
	return min + math.floor(self:NextNumber() * (max - min + 1))
end

function Rng.Range(self: any, min: number, max: number): number
	return min + self:NextNumber() * (max - min)
end

function Rng.Chance(self: any, probability: number): boolean
	return self:NextNumber() < probability
end

function Rng.Pick(self: any, list: { any }): any
	assert(#list > 0, "Rng:Pick on empty list")
	return list[self:NextInteger(1, #list)]
end

function Rng.PickWeighted(self: any, list: { any }, weights: { number }): any
	assert(#list > 0 and #list == #weights, "Rng:PickWeighted needs matching non-empty lists")
	local total = 0
	for _, weight in weights do
		total += math.max(weight, 0)
	end
	if total <= 0 then
		return list[self:NextInteger(1, #list)]
	end
	local roll = self:NextNumber() * total
	for index, weight in weights do
		roll -= math.max(weight, 0)
		if roll < 0 then
			return list[index]
		end
	end
	return list[#list]
end

-- Fisher-Yates, in place; returns the same list for convenience.
function Rng.Shuffle(self: any, list: { any }): { any }
	for i = #list, 2, -1 do
		local j = self:NextInteger(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

function Rng.Fork(self: any, label: string): Rng
	return Rng.new(bit32.bxor(self._seed, hashString(label)))
end

Rng.hashString = hashString

return Rng
