--!strict
--[[
	TrafficTypes — contract between TrafficService (owner: traffic) and the
	systems that steer individual cars (incidents, pursuit, activities).
	Types only. Lead-owned.
]]

local Types = require(script.Parent.Parent.Types)

-- Server-side state of one simulated car. Read-only for other systems.
export type ServerCar = {
	id: number,
	info: Types.TrafficCarInfo,
	laneId: number,
	s: number, -- studs along the lane
	lateral: number, -- studs right of the lane centre
	speed: number, -- studs/s
	speedLimit: number, -- limit of the lane it is on, studs/s
	fleeing: boolean,
	pulledOver: boolean, -- stopped on the shoulder
	crashed: boolean,
	override: DrivingOverride?,
}

-- Per-car behaviour override. Absent fields keep the personality default.
export type DrivingOverride = {
	speedFactor: number?, -- desired speed as a multiple of the lane limit
	maxSpeed: number?, -- hard cap, studs/s (flee top speed)
	weave: number?, -- 0..1 lateral wandering (impaired / reckless)
	runSignals: boolean?, -- ignores red lights and stop control
	aggression: number?, -- 0..1: short gaps, frequent lane changes
	routeBias: ("highway" | "streets" | "any")?,
	accel: number?, -- fleeing only: how hard it accelerates, studs/s²
	changeTime: number?, -- fleeing only: seconds per lane change
}

-- One evasive move of a fleeing car (Traffic/TrafficManeuver).
export type Maneuver = {
	kind: "run" | "brake" | "cut" | "juke" | "swipe" | "exit" | "slip",
	seconds: number, -- it ends after this long at the latest
	side: number?, -- -1 left, 1 right (cut, juke, swipe)
	power: number?, -- run: acceleration; brake, slip: deceleration (studs/s²)
	floor: number?, -- brake, slip: share of the entry speed it slows to
	changeTime: number?, -- cut, juke, exit: seconds per lane change
}

-- What a fleeing driver sees of the road around it.
export type Road = {
	highway: boolean,
	left: boolean, -- it could change to the lane on that side now
	right: boolean,
	leftClear: boolean, -- nobody but police beside it on that side
	rightClear: boolean,
	exitIn: number?, -- studs to the last place where it can still dive into the next exit
	exitCuts: number, -- lane changes that takes (1 or 2)
}

export type SuspectParams = {
	near: Vector3?, -- spawn relative to this position (default: anywhere)
	minDistance: number?, -- studs from `near`
	maxDistance: number?,
	ahead: Vector3?, -- prefer lanes in front of this travel direction
	body: number?, -- CivilianBuilder body index (default: random)
	color: number?, -- palette index (default: random)
	convert: number?, -- turn this existing car into the suspect instead of spawning
	override: DrivingOverride?,
}

return {}
