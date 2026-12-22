--!strict
--[[
	Voicing — what the garage's sound options (VehicleStyle: muffler, exhaust
	and siren sliders) mean for the engine and the siren of a car. Everyone
	hears them: the style is an attribute of the car model. Pure.
]]

local EngineAudio = require(script.Parent.Parent.Config.EngineAudio)
local VehicleStyle = require(script.Parent.Parent.Config.VehicleStyle)

local Voicing = {}

Voicing.SIREN_STEP = 1 / 24 -- octaves per step of the pitch slider: half a semitone

export type Siren = { speed: number, low: number, high: number }
type Style = { [string]: string }

function Voicing.exhaust(style: Style?): EngineAudio.Voicing
	return {
		muffler = VehicleStyle.value(style, "muffler"),
		pop = VehicleStyle.level(style, "exhaustPop"),
		throat = VehicleStyle.level(style, "exhaustThroat"),
		bass = VehicleStyle.level(style, "exhaustBass"),
	}
end

function Voicing.siren(style: Style?): Siren
	return {
		speed = 2 ^ (VehicleStyle.level(style, "sirenPitch") * Voicing.SIREN_STEP),
		low = VehicleStyle.level(style, "sirenLow"),
		high = VehicleStyle.level(style, "sirenHigh"),
	}
end

return Voicing
