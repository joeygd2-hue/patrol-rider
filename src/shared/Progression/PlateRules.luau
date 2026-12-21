--!strict
--[[
	PlateRules — licence plate text rules shared by the server (GarageService)
	and the UI (so the input box can show the same errors before sending).

	Custom text is limited to A–Z, 0–9 and single spaces, 2..8 characters
	(research/05 §13.2: a narrow charset keeps the filter load and the risk
	low). It is STILL filtered on the server through TextService before anyone
	sees it — these rules are not a substitute.

	A vehicle without custom text shows a generated plate: digits and
	consonants only, so a generated plate can never spell a word.
]]

local Rng = require(script.Parent.Parent.Core.Rng)

local PlateRules = {}

PlateRules.MinLength = 2
PlateRules.MaxLength = 8

export type PlateError = "too_short" | "too_long" | "invalid_chars"

-- Upper-cases, trims and collapses spaces, then checks length and charset.
-- Returns the normalised text, or nil and an error code.
function PlateRules.normalize(text: string): (string?, PlateError?)
	local value = string.upper(text)
	value = string.gsub(value, "^%s+", "")
	value = string.gsub(value, "%s+$", "")
	value = string.gsub(value, "%s+", " ")
	if string.find(value, "[^A-Z0-9 ]") then
		return nil, "invalid_chars"
	end
	if #value < PlateRules.MinLength then
		return nil, "too_short"
	end
	if #value > PlateRules.MaxLength then
		return nil, "too_long"
	end
	return value, nil
end

-- True when the filter left the text untouched (Roblox replaces characters with #).
function PlateRules.passedFilter(original: string, filtered: string): boolean
	return filtered == original and string.find(filtered, "#", 1, true) == nil
end

local CONSONANTS = "BCDFGHJKLMNPQRSTVWXZ"

-- Deterministic default plate for a player's vehicle, e.g. "4KTR 927".
function PlateRules.generate(userId: number, vehicleId: string): string
	local rng = Rng.new(Rng.hashString(tostring(userId) .. ":" .. vehicleId))
	local letters = {}
	for index = 1, 3 do
		local position = rng:NextInteger(1, #CONSONANTS)
		letters[index] = string.sub(CONSONANTS, position, position)
	end
	return string.format("%d%s %03d", rng:NextInteger(1, 9), table.concat(letters), rng:NextInteger(0, 999))
end

return PlateRules
