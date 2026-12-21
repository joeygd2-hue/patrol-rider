--!strict
--[[
	Units — one place for the world scale and speed conversions.

	PATROLRIDER uses Roblox's documented scale of 1 stud = 0.28 m. All
	gameplay code works in studs and studs/second; only UI converts.
]]

local Units = {}

Units.METERS_PER_STUD = 0.28
Units.STUDS_PER_METER = 1 / 0.28

Units.MPH_PER_SPS = 0.28 * 2.2369362921 -- ≈ 0.6263
Units.KPH_PER_SPS = 0.28 * 3.6 -- 1.008

export type SpeedUnit = "mph" | "kph"

function Units.toMph(studsPerSecond: number): number
	return studsPerSecond * Units.MPH_PER_SPS
end

function Units.fromMph(mph: number): number
	return mph / Units.MPH_PER_SPS
end

function Units.toKph(studsPerSecond: number): number
	return studsPerSecond * Units.KPH_PER_SPS
end

function Units.fromKph(kph: number): number
	return kph / Units.KPH_PER_SPS
end

function Units.toDisplaySpeed(studsPerSecond: number, unit: SpeedUnit): number
	if unit == "kph" then
		return studsPerSecond * Units.KPH_PER_SPS
	end
	return studsPerSecond * Units.MPH_PER_SPS
end

function Units.metersToStuds(meters: number): number
	return meters * Units.STUDS_PER_METER
end

function Units.studsToMeters(studs: number): number
	return studs * Units.METERS_PER_STUD
end

-- "0.4 mi" / "650 ft" style distance for dispatch and HUD text.
function Units.formatDistance(studs: number, unit: SpeedUnit): string
	local meters = studs * Units.METERS_PER_STUD
	if unit == "kph" then
		if meters >= 1000 then
			return string.format("%.1f km", meters / 1000)
		end
		return string.format("%d m", math.floor(meters / 10 + 0.5) * 10)
	end
	local feet = meters * 3.28084
	if feet >= 1000 then
		return string.format("%.1f mi", feet / 5280)
	end
	return string.format("%d ft", math.floor(feet / 50 + 0.5) * 50)
end

return Units
