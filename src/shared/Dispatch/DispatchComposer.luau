--!strict
--[[
	DispatchComposer — turns incident data into radio lines. Pure: the only
	state is the injected Core/Rng and a memory of the last variant used per
	segment (so no phrase variant is said twice in a row).

		local composer = DispatchComposer.new(Rng.new(seed))
		local line = composer:call("delta", { kind = "speeding", callsign = "4-Henry-21", ... })
		line.text      -- "4-Henry-21, radar hit: a speeding vehicle, blue coupe, northbound on ..."
		line.segments  -- { "tone.routine.1", "num.4", "unit.henry", ..., "opener.radar.1", ... }

	Grammar (research/02 §4.2)
		CALL    [tone] addressee, opener incident, vehicle, location[, speed band]. response[ caution]
		UPDATE  addressee, update-kind [direction] [location] [speed band]
		STOP    addressee, outcome
		CLEAR   [soft tone] addressee, clear-phrase
		ACK     the unit's own acknowledgement (speaker "unit")
		STATUS  machine-readable unit status (speaker "system")

	Guarantees
	  * `text` is at most DispatchComposer.maxLength (280) characters: detail
	    is dropped (caution, district, cross street, plate) before anything is cut,
	  * speeds are spoken as bands, never as numbers,
	  * nothing a player typed can appear: units are named by call sign only,
	    plates are reduced to A-Z / 0-9, and map names are length-bounded,
	  * a missing lexicon key is recorded in `composer.missing` (tests assert
	    it stays empty) instead of raising.
]]

local DispatchLexicon = require(script.Parent.Parent.Config.DispatchLexicon)
local Incidents = require(script.Parent.Parent.Config.Incidents)
local Rng = require(script.Parent.Parent.Core.Rng)
local Units = require(script.Parent.Parent.Core.Units)
local Types = require(script.Parent.Parent.Types)
local CallSign = require(script.Parent.CallSign)

export type Info = {
	kind: string?, -- Config/Incidents id
	incidentId: number?,
	callsign: string?, -- the unit addressed (or speaking), e.g. "4-Henry-21"
	other: string?, -- another unit's call sign (attach lines)
	addressee: ("unit" | "all" | "near")?, -- default: the incident's template
	color: string?,
	class: string?,
	plate: string?,
	road: string?,
	cross: string?,
	district: string?,
	heading: string?, -- "northbound" ...
	speed: number?, -- studs/s
	level: number?,
}

export type Composer = {
	missing: { string }, -- lexicon keys that were asked for and do not exist
	truncated: number, -- lines that had to be cut (should stay 0)
	call: (self: Composer, voice: string, info: Info) -> Types.DispatchLine,
	update: (self: Composer, voice: string, kind: string, info: Info) -> Types.DispatchLine,
	stopOutcome: (self: Composer, voice: string, outcome: string, info: Info) -> Types.DispatchLine,
	clear: (self: Composer, voice: string, result: string, info: Info) -> Types.DispatchLine,
	decline: (self: Composer, voice: string, info: Info) -> Types.DispatchLine,
	ack: (self: Composer, kind: string, info: Info) -> Types.DispatchLine,
	status: (self: Composer, callsign: string, status: string) -> Types.DispatchLine,
}

local DispatchComposer = {}
DispatchComposer.__index = DispatchComposer

DispatchComposer.maxLength = 280 -- text-to-speech takes 300 characters
local NAME_LIMIT = 36 -- road / district names from the map

-- Every message form, for tools and tests.
DispatchComposer.updateKinds = {
	"pursuit_start",
	"direction",
	"speeds",
	"level",
	"ai_unit_enroute",
	"ai_unit",
	"air_enroute",
	"air",
	"air_hold",
	"air_reacquire",
	"roadblock_set",
	"roadblock_hit",
	"strip_set",
	"strip_hit",
	"visual_lost",
	"visual_regained",
	"first_contact",
	"slowing",
	"arrest_open",
	"yielding",
	"bolted",
	"attach",
	"target_ahead",
}
DispatchComposer.stopOutcomes = { "complied", "warning", "citation", "fled", "abandoned" }
DispatchComposer.clearResults = { "custody", "lost", "stop", "cancelled" }
DispatchComposer.ackKinds =
	{ "enroute", "on_scene", "pursuit", "stop", "search", "visual", "secure", "code4", "decline", "request" }
DispatchComposer.statuses = { "Available", "EnRoute", "OnScene", "Busy" }

local STATUS_TEXT: { [string]: string } = {
	Available = "AVAILABLE",
	EnRoute = "EN ROUTE",
	OnScene = "ON SCENE",
	Busy = "BUSY",
}

-- Updates worth an alert tone and the top of the queue.
local URGENT_UPDATES: { [string]: boolean } = { visual_lost = true, pursuit_start = true, yielding = true }

-- Lexicon key of the speed band for a speed in studs/s; nil under 80 mph.
function DispatchComposer.speedBand(speed: number?): string?
	if not speed then
		return nil
	end
	local mph = Units.toMph(speed)
	if mph >= 150 then
		return "speed.over_150"
	elseif mph >= 120 then
		return "speed.over_120"
	elseif mph >= 100 then
		return "speed.over_100"
	elseif mph >= 80 then
		return "speed.over_80"
	end
	return nil
end

-- A map name made safe for a radio line: printable, single spaced, bounded.
local function cleanName(name: string?): string?
	if not name then
		return nil
	end
	local cleaned = string.gsub(name, "[%c]", " ")
	cleaned = string.gsub(cleaned, "%s+", " ")
	cleaned = string.match(cleaned, "^%s*(.-)%s*$") or ""
	if cleaned == "" then
		return nil
	end
	if #cleaned > NAME_LIMIT then
		cleaned = string.sub(cleaned, 1, NAME_LIMIT)
		cleaned = string.match(cleaned, "^(.-)%s*$") or cleaned
	end
	return cleaned
end

-- Plates are spoken character by character: A-Z and 0-9 only.
local function cleanPlate(plate: string?): string?
	if not plate then
		return nil
	end
	local cleaned = string.gsub(string.upper(plate), "[^A-Z0-9]", "")
	if cleaned == "" then
		return nil
	end
	return string.sub(cleaned, 1, 8)
end

function DispatchComposer.new(rng: Rng.Rng): Composer
	local self = setmetatable({
		missing = {} :: { string },
		truncated = 0,
		_rng = rng,
		_last = {} :: { [string]: number },
	}, DispatchComposer)
	return (self :: any) :: Composer
end

--------------------------------------------------------------------------
-- One line under construction
--------------------------------------------------------------------------

type Draft = {
	voice: string,
	chosen: { [string]: number }, -- variant picked per key, fixed for this line
	text: { string },
	segments: { string },
}

-- Picks a variant of `key` for this line (never the one used last time) and
-- returns its text and segment id.
local function phrase(self: any, draft: Draft, key: string): (string, string?)
	local variants = DispatchLexicon.variants(draft.voice, key)
	if not variants or #variants == 0 then
		if not table.find(self.missing, key) then
			table.insert(self.missing, key)
		end
		return "", nil
	end
	local index = draft.chosen[key]
	if not index then
		local memory = draft.voice .. "/" .. key
		index = self._rng:NextInteger(1, #variants)
		if #variants > 1 and index == self._last[memory] then
			index = index % #variants + 1
		end
		self._last[memory] = index
		draft.chosen[key] = index
	end
	return variants[index], key .. "." .. tostring(index)
end

local function say(self: any, draft: Draft, key: string): string
	local text, segment = phrase(self, draft, key)
	if segment then
		table.insert(draft.segments, segment)
	end
	return text
end

local function capitalize(text: string): string
	return (string.gsub(text, "^%l", string.upper))
end

-- "4-Henry-21" / "All units" / "Any unit near Eastgate"
local function addressee(self: any, draft: Draft, info: Info, mode: string): string
	if mode == "unit" and info.callsign then
		local sign = CallSign.parse(info.callsign)
		if sign then
			for _, segment in CallSign.segments(sign) do
				table.insert(draft.segments, segment)
			end
			return CallSign.format(sign)
		end
	end
	local district = cleanName(info.district)
	if mode == "near" and district then
		local text = say(self, draft, "addr.near")
		table.insert(draft.segments, "district:" .. district)
		return text .. " " .. district
	end
	return say(self, draft, "addr.all")
end

-- "blue coupe" / "blue coupe, plate MC0012" / nil when nothing is known
local function vehicle(self: any, draft: Draft, info: Info, withPlate: boolean): string?
	local words: { string } = {}
	local color = info.color and string.lower(info.color)
	if color and DispatchLexicon.variants(draft.voice, "color." .. color) then
		table.insert(words, say(self, draft, "color." .. color))
	end
	local class = info.class and string.lower(info.class)
	if class and DispatchLexicon.variants(draft.voice, "class." .. class) then
		table.insert(words, say(self, draft, "class." .. class))
	elseif class or #words > 0 then
		table.insert(words, say(self, draft, "class.vehicle"))
	end
	local text = table.concat(words, " ")
	local plate = if withPlate then cleanPlate(info.plate) else nil
	if plate then
		local label = say(self, draft, "vehicle.plate")
		for index = 1, #plate do
			local character = string.sub(plate, index, index)
			table.insert(
				draft.segments,
				if string.match(character, "%d") then "num." .. character else "char." .. character
			)
		end
		text = if text == "" then label .. " " .. plate else text .. ", " .. label .. " " .. plate
	end
	return if text == "" then nil else text
end

-- "northbound on Ring Road near Test Avenue, Test Grounds". `detail`: 3 =
-- everything, 2 = no district, 1 = no cross street.
local function location(self: any, draft: Draft, info: Info, detail: number, withHeading: boolean): string?
	local parts: { string } = {}
	local heading = info.heading
	if withHeading and heading and DispatchLexicon.variants(draft.voice, "dir." .. heading) then
		table.insert(parts, say(self, draft, "dir." .. heading))
	end
	local road = cleanName(info.road)
	local cross = cleanName(info.cross)
	local district = cleanName(info.district)
	if road then
		table.insert(parts, say(self, draft, "conn.on") .. " " .. road)
		table.insert(draft.segments, "street:" .. road)
		if cross and detail >= 2 then
			table.insert(parts, say(self, draft, "conn.near") .. " " .. cross)
			table.insert(draft.segments, "street:" .. cross)
		end
	elseif district then
		table.insert(parts, say(self, draft, "conn.in") .. " " .. district)
		table.insert(draft.segments, "district:" .. district)
		return table.concat(parts, " ")
	end
	local base = table.concat(parts, " ")
	if base == "" then
		return nil
	end
	if district and detail >= 3 then
		table.insert(draft.segments, "district:" .. district)
		return base .. ", " .. district
	end
	return base
end

-- Runs `build` with decreasing detail until the text fits, then returns the line.
local function finish(
	self: any,
	voice: string,
	speaker: "dispatch" | "unit" | "system",
	priority: number,
	tone: string?,
	info: Info,
	build: (draft: Draft, detail: number) -> string
): Types.DispatchLine
	local chosen: { [string]: number } = {}
	local text = ""
	local segments: { string } = {}
	for detail = 3, 0, -1 do
		local draft: Draft = { voice = voice, chosen = chosen, text = {}, segments = {} }
		text = build(draft, detail)
		segments = draft.segments
		if #text <= DispatchComposer.maxLength then
			break
		end
	end
	if #text > DispatchComposer.maxLength then
		-- map names alone were too long: cut at a word and close the sentence
		self.truncated += 1
		text = string.sub(text, 1, DispatchComposer.maxLength - 1)
		text = (string.match(text, "^(.*)%s+%S*$") or text) .. "."
	end
	return {
		id = 0, -- assigned by DispatchService when the line is transmitted
		speaker = speaker,
		voice = voice,
		priority = priority,
		text = text,
		segments = segments,
		incidentId = info.incidentId,
		tone = tone,
	}
end

--------------------------------------------------------------------------
-- Forms
--------------------------------------------------------------------------

-- A new call: who it is for, what, which vehicle, where, how to respond.
function DispatchComposer.call(self: any, voice: string, info: Info): Types.DispatchLine
	local def = if info.kind then Incidents.get(info.kind) else nil
	local template: Incidents.DispatchTemplate = if def
		then def.dispatch
		else { opener = "report", response = "code2", addressee = "all", tone = "routine" }
	local priority = if def then def.priority else 1
	local incidentKey = "incident." .. (if def then def.id else "unknown")
	local mode = info.addressee or template.addressee
	local wantsPlate = def ~= nil and def.flagOnly

	return finish(
		self,
		voice,
		"dispatch",
		priority,
		if priority >= 2 then "alert" else nil,
		info,
		function(draft, detail)
			say(self, draft, "tone." .. template.tone)
			local text = addressee(self, draft, info, mode)
			text ..= ", " .. say(self, draft, "opener." .. template.opener)
			text ..= " " .. say(self, draft, incidentKey)
			local described = vehicle(self, draft, info, wantsPlate and detail >= 1)
			if described then
				text ..= ", " .. described
			end
			-- "Any unit near <district>" already names the district
			local where = location(self, draft, info, if mode == "near" then math.min(detail, 2) else detail, true)
			if where then
				text ..= ", " .. where
			end
			local band = DispatchComposer.speedBand(info.speed)
			if band then
				text ..= ", " .. say(self, draft, band)
			end
			text ..= ". " .. say(self, draft, "response." .. template.response)
			if template.caution and detail >= 3 then
				text ..= " " .. say(self, draft, "caution." .. template.caution)
			end
			return capitalize(text)
		end
	)
end

-- A pursuit / incident update (see DispatchComposer.updateKinds).
function DispatchComposer.update(self: any, voice: string, kind: string, info: Info): Types.DispatchLine
	local urgent = URGENT_UPDATES[kind] == true
	local priority = if urgent then 3 else 2
	return finish(self, voice, "dispatch", priority, if urgent then "alert" else nil, info, function(draft, detail)
		local band = DispatchComposer.speedBand(info.speed)
		if kind == "pursuit_start" then
			local text = addressee(self, draft, info, "all") .. ", "
			local sign = info.callsign and CallSign.parse(info.callsign)
			if sign then
				for _, segment in CallSign.segments(sign) do
					table.insert(draft.segments, segment)
				end
				text ..= CallSign.format(sign) .. " "
			else
				text ..= "a patrol unit "
			end
			text ..= say(self, draft, "update.pursuit_start")
			local described = vehicle(self, draft, info, false)
			text ..= " " .. (if described then "a " .. described else "a vehicle")
			local where = location(self, draft, info, math.min(detail, 2), true)
			if where then
				text ..= ", " .. where
			end
			if band then
				text ..= ", " .. say(self, draft, band)
			end
			return capitalize(text) .. "."
		elseif kind == "direction" or kind == "speeds" then
			local text = addressee(self, draft, info, "unit") .. ", "
			local where = location(self, draft, info, math.min(detail, 1), true)
			if kind == "speeds" and band then
				text ..= say(self, draft, "update.speeds") .. " " .. say(self, draft, band)
			else
				text ..= say(self, draft, "update.direction")
				if where then
					text ..= " " .. where
				end
				if band then
					text ..= ", " .. say(self, draft, band)
				end
			end
			return capitalize(text) .. "."
		elseif kind == "level" then
			local level = math.clamp(math.floor(info.level or 2), 2, 5)
			return capitalize(
				addressee(self, draft, info, "all") .. ", " .. say(self, draft, "update.level" .. tostring(level))
			)
		elseif kind == "air_hold" or kind == "air_reacquire" or kind == "visual_regained" then
			local text = addressee(self, draft, info, "all") .. ", " .. say(self, draft, "update." .. kind)
			local where = location(self, draft, info, math.min(detail, 2), true)
			text ..= " " .. (where or "close to the last position")
			return capitalize(text) .. "."
		elseif kind == "visual_lost" then
			local text = addressee(self, draft, info, "all") .. ", " .. say(self, draft, "update.visual_lost")
			local where = location(self, draft, info, detail, false)
			text ..= " " .. (where or "in the area") .. ". " .. say(self, draft, "update.search")
			return capitalize(text)
		elseif kind == "roadblock_set" or kind == "strip_set" then
			local text = addressee(self, draft, info, "unit") .. ", " .. say(self, draft, "update." .. kind)
			local where = location(self, draft, info, math.min(detail, 2), false)
			if where then
				text ..= " " .. where
			end
			return capitalize(text) .. "."
		elseif kind == "attach" then
			local text = addressee(self, draft, info, "unit") .. ", "
			local sign = info.other and CallSign.parse(info.other)
			if sign then
				for _, segment in CallSign.segments(sign) do
					table.insert(draft.segments, segment)
				end
				text ..= CallSign.format(sign) .. " "
			else
				text ..= "another unit "
			end
			return capitalize(text .. say(self, draft, "update.attach"))
		end
		-- fixed phrases: ai_unit, air, roadblock_hit, strip_hit, first_contact, ...
		return capitalize(addressee(self, draft, info, "unit") .. ", " .. say(self, draft, "update." .. kind))
	end)
end

-- Dispatch's reply to a traffic stop outcome.
function DispatchComposer.stopOutcome(self: any, voice: string, outcome: string, info: Info): Types.DispatchLine
	return finish(self, voice, "dispatch", if outcome == "fled" then 2 else 1, nil, info, function(draft, _detail)
		return capitalize(addressee(self, draft, info, "unit") .. ", " .. say(self, draft, "stop." .. outcome))
	end)
end

-- Code 4: the incident is over ("custody" | "lost" | "stop" | "cancelled").
function DispatchComposer.clear(self: any, voice: string, result: string, info: Info): Types.DispatchLine
	local everyone = result == "custody" or result == "lost"
	return finish(self, voice, "dispatch", 2, "code4", info, function(draft, _detail)
		say(self, draft, "tone.clear")
		local who = addressee(self, draft, info, if everyone then "all" else "unit")
		return capitalize(who .. ", " .. say(self, draft, "clear." .. result))
	end)
end

-- "Copy, another unit is taking it." after a declined or missed call.
function DispatchComposer.decline(self: any, voice: string, info: Info): Types.DispatchLine
	return finish(self, voice, "dispatch", 1, nil, info, function(draft, _detail)
		return say(self, draft, "decline.other_unit")
	end)
end

-- The unit's own acknowledgement ("Copy, en route."), shown as YOU.
function DispatchComposer.ack(self: any, kind: string, info: Info): Types.DispatchLine
	return finish(self, "unit", "unit", 1, "ack", info, function(draft, _detail)
		local text = say(self, draft, "ack." .. kind)
		say(self, draft, "tone.chirp")
		return text
	end)
end

-- Machine-readable unit status. `segments` = { "status.<Status>", "callsign.<sign>" }.
function DispatchComposer.status(_self: any, callsign: string, status: string): Types.DispatchLine
	return {
		id = 0,
		speaker = "system",
		voice = "system",
		priority = 1,
		text = callsign .. " · " .. (STATUS_TEXT[status] or string.upper(status)),
		segments = { "status." .. status, "callsign." .. callsign },
		incidentId = nil,
		tone = nil,
	}
end

return DispatchComposer
