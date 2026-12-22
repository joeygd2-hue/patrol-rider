--!strict
--[[
	Format — every string the HUD and menus show, as pure functions (no
	Instances), so units, rounding and wording are tested offline and agree
	across screens. Internal units are studs and studs/second (Core/Units);
	conversion happens here, at the UI boundary.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Units = require(ReplicatedStorage:WaitForChild("Shared").Core.Units)

local Format = {}

export type SpeedUnit = "mph" | "kph"

-- Normalises any setting value to a speed unit.
function Format.unit(value: any): SpeedUnit
	return if value == "kph" then "kph" else "mph"
end

-- Whole display-unit speed for a studs/second value (absolute, rounded): "72".
function Format.speedValue(studsPerSecond: number, unit: SpeedUnit): number
	if studsPerSecond ~= studsPerSecond then
		return 0
	end
	return math.floor(Units.toDisplaySpeed(math.abs(studsPerSecond), unit) + 0.5)
end

-- Speed digits: "72".
function Format.speed(studsPerSecond: number, unit: SpeedUnit): string
	return tostring(Format.speedValue(studsPerSecond, unit))
end

-- Unit label under the speed: "MPH" / "KM/H".
function Format.unitLabel(unit: SpeedUnit): string
	return if unit == "kph" then "KM/H" else "MPH"
end

-- Gear indicator: -1 -> "R", 0 -> "N", n -> "n".
function Format.gear(gear: number): string
	if gear < 0 then
		return "R"
	elseif gear == 0 then
		return "N"
	end
	return tostring(math.floor(gear))
end

-- Distance for HUD and dispatch: "650 ft" / "0.4 mi" / "120 m" / "1.2 km".
function Format.distance(studs: number, unit: SpeedUnit): string
	if studs ~= studs or studs < 0 then
		studs = 0
	end
	return Units.formatDistance(studs, unit)
end

-- Seconds as "m:ss" (negative and NaN clamp to 0:00).
function Format.clock(seconds: number): string
	if seconds ~= seconds or seconds < 0 then
		seconds = 0
	end
	local whole = math.floor(seconds)
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- Countdown seconds, rounded up: 11.2 -> "12".
function Format.countdown(seconds: number): string
	if seconds ~= seconds or seconds < 0 then
		seconds = 0
	end
	return tostring(math.ceil(seconds))
end

-- Thousands separators: 1234567 -> "1,234,567" (rounded; keeps the sign).
function Format.thousands(value: number): string
	if value ~= value then
		value = 0
	end
	local negative = value < 0
	local digits = tostring(math.floor(math.abs(value) + 0.5))
	local out = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (if negative then "-" else "") .. out
end

-- Credits: "$1,234".
function Format.credits(value: number): string
	if value < 0 then
		return "-$" .. Format.thousands(-value)
	end
	return "$" .. Format.thousands(value)
end

-- Signed reward amounts for toasts and summary lines: "+$40", "+20 XP".
function Format.plusCredits(value: number): string
	return (if value >= 0 then "+" else "-") .. "$" .. Format.thousands(math.abs(value))
end

function Format.plusXp(value: number): string
	return (if value >= 0 then "+" else "-") .. Format.thousands(math.abs(value)) .. " XP"
end

-- Over-limit helper for the radar: "+12" (display units), "" when legal.
function Format.overLimit(studsPerSecond: number, unit: SpeedUnit): string
	local value = Format.speedValue(studsPerSecond, unit)
	if studsPerSecond <= 0 or value <= 0 then
		return ""
	end
	return "+" .. tostring(value)
end

-- Radar digit window: three digits with ghost padding: 7 -> "007", nil -> "---".
function Format.radarDigits(studsPerSecond: number?, unit: SpeedUnit): string
	if studsPerSecond == nil then
		return "---"
	end
	local value = math.clamp(Format.speedValue(studsPerSecond, unit), 0, 999)
	return string.format("%03d", value)
end

local HEADING_SHORT: { [string]: string } = {
	northbound = "N",
	southbound = "S",
	eastbound = "E",
	westbound = "W",
}

-- "northbound" -> "N" (unknown text passes through upper-cased).
function Format.headingShort(heading: string): string
	return HEADING_SHORT[heading] or string.upper(string.sub(heading, 1, 2))
end

local COMPASS = { "N", "NE", "E", "SE", "S", "SW", "W", "NW" }

-- Eight-way compass point for a world direction (north = -Z, east = +X).
function Format.compass(direction: Vector3): string
	local x, z = direction.X, direction.Z
	if x * x + z * z < 1e-8 then
		return "N"
	end
	local degrees = math.deg(math.atan2(x, -z)) % 360
	return COMPASS[(math.floor(degrees / 45 + 0.5) % 8) + 1]
end

-- Compass bearing in degrees 0..359 for a world direction (north = -Z).
function Format.bearing(direction: Vector3): number
	local x, z = direction.X, direction.Z
	if x * x + z * z < 1e-8 then
		return 0
	end
	return math.floor(math.deg(math.atan2(x, -z)) % 360 + 0.5) % 360
end

-- Speed-limit sign number in display units, rounded to the nearest 5.
function Format.limitValue(studsPerSecond: number, unit: SpeedUnit): number
	local value = Units.toDisplaySpeed(math.max(studsPerSecond, 0), unit)
	return math.floor(value / 5 + 0.5) * 5
end

local STATUS_TEXT: { [string]: string } = {
	Available = "AVAILABLE",
	EnRoute = "EN ROUTE",
	OnScene = "ON SCENE",
	Busy = "BUSY",
	Pursuit = "IN PURSUIT",
	Stop = "TRAFFIC STOP",
	OffDuty = "OFF DUTY",
}

-- Unit status chip text: "EnRoute" -> "EN ROUTE".
function Format.status(status: string): string
	return STATUS_TEXT[status] or string.upper(status)
end

local PHASE_TEXT: { [string]: string } = {
	Reported = "REPORTED",
	Responding = "RESPONDING",
	Pursuit = "PURSUIT",
	Escalated = "ESCALATED",
	Stopping = "STOPPING",
	Resolved = "CODE 4",
	Failed = "FAILED",
}

-- Incident phase label.
function Format.phase(phase: string): string
	return PHASE_TEXT[phase] or string.upper(phase)
end

local PRIORITY_TEXT = { "CODE 1", "CODE 2", "CODE 3" }

-- Response code for a priority 1..3.
function Format.priority(priority: number): string
	return PRIORITY_TEXT[math.clamp(math.floor(priority), 1, 3)]
end

local SPEAKER_TAG: { [string]: string } = {
	dispatch = "DISPATCH",
	unit = "YOU",
	system = "MDT",
}

-- Transcript speaker tag: "dispatch" -> "DISPATCH", "unit" -> "YOU".
function Format.speaker(speaker: string): string
	return SPEAKER_TAG[speaker] or string.upper(speaker)
end

-- Escapes a string for RichText (player-derived text must always pass here).
function Format.escape(text: string): string
	local out = string.gsub(text, "&", "&amp;")
	out = string.gsub(out, "<", "&lt;")
	out = string.gsub(out, ">", "&gt;")
	out = string.gsub(out, '"', "&quot;")
	out = string.gsub(out, "'", "&apos;")
	return out
end

-- Percent text: 0.374 -> "37%".
function Format.percent(fraction: number): string
	if fraction ~= fraction then
		fraction = 0
	end
	return tostring(math.floor(math.clamp(fraction, 0, 1) * 100 + 0.5)) .. "%"
end

-- Upper-case label with a thin space feel for chips: "code 3" -> "CODE 3".
function Format.chip(text: string): string
	return string.upper(text)
end

return Format
