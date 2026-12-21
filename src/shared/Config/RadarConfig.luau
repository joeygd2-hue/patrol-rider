--!strict
--[[
	RadarConfig — tuning for Radar/RadarMath, RadarController and
	RadarService (research/02 §4.1, GAME_DESIGN §2.1). Studs, studs/s,
	seconds; speeds via Units.fromMph.
]]

local Units = require(script.Parent.Parent.Core.Units)

export type Antenna = {
	range: number, -- studs along the beam axis
	halfWidth: number, -- corridor half width at the antenna (three lanes + the oncoming side)
	spread: number, -- radians: the corridor widens by tan(spread) per stud of range
}

local RadarConfig = {}

RadarConfig.Antennas = {
	front = { range = 600, halfWidth = 30, spread = math.rad(3) } :: Antenna,
	rear = { range = 400, halfWidth = 30, spread = math.rad(3) } :: Antenna,
}

RadarConfig.MinTargetSpeed = 4 -- studs/s: parked cars are not targets
RadarConfig.ParallelCos = math.cos(math.rad(45)) -- ignore cross traffic (45°..135°)
RadarConfig.MaxVerticalGap = 18 -- studs: other levels (overpasses) are out of the beam
RadarConfig.StrengthExponent = 0.7

RadarConfig.LockHold = 4 -- seconds a lock persists after the car leaves the beam
RadarConfig.DefaultThresholdMph = 15 -- auto-lock margin over the limit when settings are missing
RadarConfig.UpdateRate = 10 -- Hz, client display state

-- Server verification is a little more generous than the client beam to
-- absorb replication delay, but never accepts a car clearly outside it.
RadarConfig.Server = {
	RangeFactor = 1.2,
	WidthPadding = 14,
	SpeedTolerance = Units.fromMph(3),
}

RadarConfig.Plate = {
	range = 150, -- studs ahead
	lateral = 9, -- studs off the patrol car's axis
	alignment = 0.8, -- cosine between headings (its rear faces us)
}

return RadarConfig
