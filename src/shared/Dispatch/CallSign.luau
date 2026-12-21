--!strict
--[[
	CallSign — Meridian Highway Patrol unit call signs: sector digit, unit
	word, two-digit beat, e.g. "4-Henry-21". Derived from the player's
	UserId, never from a username or anything else a player typed.

		local sign = CallSign.derive(player.UserId)          -- { sector, word, beat }
		CallSign.format(sign)                                 -- "4-Henry-21"
		CallSign.segments(sign)                               -- { "num.4", "unit.henry", "num.2", "num.1" }
]]

local DispatchLexicon = require(script.Parent.Parent.Config.DispatchLexicon)
local Rng = require(script.Parent.Parent.Core.Rng)

export type CallSign = { sector: number, word: string, beat: number }

local CallSign = {}

local BEAT_MIN, BEAT_MAX = 10, 99

-- The call sign a user id maps to (stable across sessions and servers).
function CallSign.derive(userId: number): CallSign
	local hash = Rng.hashString("mhp-unit-" .. tostring(math.floor(userId)))
	local words = DispatchLexicon.unitWords
	return {
		sector = 1 + hash % 9,
		word = words[1 + (hash // 9) % #words],
		beat = BEAT_MIN + (hash // 97) % (BEAT_MAX - BEAT_MIN + 1),
	}
end

-- The next beat number in the same sector and unit word (collision handling).
function CallSign.nextBeat(sign: CallSign): CallSign
	local beat = sign.beat + 1
	if beat > BEAT_MAX then
		beat = BEAT_MIN
	end
	return { sector = sign.sector, word = sign.word, beat = beat }
end

-- "4-Henry-21"
function CallSign.format(sign: CallSign): string
	return string.format("%d-%s-%02d", sign.sector, sign.word, sign.beat)
end

-- Segment ids for voice assembly: digits and the unit word.
function CallSign.segments(sign: CallSign): { string }
	return {
		"num." .. tostring(sign.sector),
		"unit." .. string.lower(sign.word),
		"num." .. tostring(sign.beat // 10),
		"num." .. tostring(sign.beat % 10),
	}
end

-- Parses "4-Henry-21" back into its parts; nil when it is not a call sign.
function CallSign.parse(text: string): CallSign?
	local sector, word, beat = string.match(text, "^(%d)%-(%a+)%-(%d%d)$")
	if not sector or not word or not beat then
		return nil
	end
	for _, known in DispatchLexicon.unitWords do
		if known == word then
			return { sector = tonumber(sector) :: number, word = known, beat = tonumber(beat) :: number }
		end
	end
	return nil
end

return CallSign
