--!strict
--[[
	BuildCode — the short share code of a build ("7K3M-Q2ZD"). Pure.

	The code is a 40-bit hash of the build's canonical text, so sharing the
	same build twice gives the same code. The build itself is stored by the
	server under the code (BuildService); a code alone carries no data.
	Alphabet: Crockford base 32 (no I, L, O, U), so codes can be read out.
]]

local Tuning = require(script.Parent.Parent.Config.Tuning)
local VehicleStyle = require(script.Parent.Parent.Config.VehicleStyle)
local Types = require(script.Parent.Parent.Types)

local BuildCode = {}

BuildCode.LENGTH = 8

local ALPHABET = "0123456789ABCDEFGHJKMNPQRSTVWXYZ"

local function sorted(map: { [string]: any }): { string }
	local lines: { string } = {}
	for key, value in map do
		table.insert(lines, key .. "=" .. tostring(value))
	end
	table.sort(lines)
	return lines
end

-- FNV-1a, 32 bits, split so the products stay exact in doubles.
local function hash(text: string, seed: number): number
	local h = seed
	for index = 1, #text do
		h = bit32.bxor(h, string.byte(text, index))
		local low, high = bit32.band(h, 0xFFFF), bit32.rshift(h, 16)
		-- 16777619 = 0x0100_0193
		h = (low * 0x0193 + bit32.lshift(bit32.band(high * 0x0193 + low * 0x0100, 0xFFFF), 16)) % 4294967296
	end
	return h
end

-- Any table -> a well-formed build: ids and values of the right shape,
-- whole stages. Nil when it has no vehicle. Ownership is not checked here.
function BuildCode.clean(raw: any): Types.BuildData?
	if type(raw) ~= "table" or type(raw.vehicleId) ~= "string" or not string.match(raw.vehicleId, "^[%w_%-%.]+$") then
		return nil
	end
	local loadout: Types.Loadout = {}
	local count = 0
	if type(raw.loadout) == "table" then
		for slot, itemId in raw.loadout do
			local fine = type(slot) == "string" and type(itemId) == "string" and #slot <= 32 and #itemId <= 48
			if fine and string.match(itemId, "^[%w_%-%.]+$") and count < 40 then
				loadout[slot] = itemId
				count += 1
			end
		end
	end
	return {
		vehicleId = string.sub(raw.vehicleId, 1, 48),
		loadout = loadout,
		tuning = Tuning.sanitize(raw.tuning),
		style = VehicleStyle.sanitize(raw.style),
	}
end

-- The share code of a build (LENGTH characters, no dash).
function BuildCode.encode(build: Types.BuildData): string
	local text = table.concat({
		build.vehicleId,
		table.concat(sorted(build.loadout), ","),
		table.concat(sorted(build.tuning), ","),
		table.concat(sorted(build.style), ","),
	}, "|")
	local parts: { string } = {}
	for _, seed in { 0x811C9DC5, 0x1F351F35 } do
		local value = hash(text, seed)
		for _ = 1, BuildCode.LENGTH / 2 do
			local digit = value % 32
			table.insert(parts, string.sub(ALPHABET, digit + 1, digit + 1))
			value = math.floor(value / 32)
		end
	end
	return table.concat(parts)
end

-- "7K3MQ2ZD" -> "7K3M-Q2ZD".
function BuildCode.format(code: string): string
	return string.sub(code, 1, 4) .. "-" .. string.sub(code, 5)
end

-- Typed text -> a code, or nil: ignores case, spaces and dashes and reads
-- the look-alikes O as 0, I and L as 1.
function BuildCode.parse(text: string): string?
	local code = string.gsub(string.upper(text), "[%s%-]", "")
	code = string.gsub(code, "O", "0")
	code = string.gsub(code, "[IL]", "1")
	if #code ~= BuildCode.LENGTH or string.find(code, "[^" .. ALPHABET .. "]") then
		return nil
	end
	return code
end

return BuildCode
