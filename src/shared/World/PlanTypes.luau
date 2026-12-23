--!strict
--[[
	PlanTypes — the data contract between the road map (World/Map/MapPlan), the
	geometry builder (WorldBuilder), the lane graph (RoadGraph), traffic AI,
	dispatch and the minimap. Types only.

	Conventions
	  * Units are studs. +Y is up. North is -Z, east is +X.
	  * A lane is a directed polyline; travel direction is points[1] -> points[n].
	  * Lane ids, road ids, signal ids and intersection ids are their index in
	    the corresponding Plan array (1-based, dense).
]]

export type RoadClass = "Highway" | "Arterial" | "Street" | "Ramp"

export type Control = "signal" | "stop" | "yield"

export type Lane = {
	id: number,
	roadId: number,
	class: RoadClass,
	points: { Vector3 }, -- centre line of the lane, at road surface height
	width: number,
	shoulder: number?, -- paved studs beyond the right edge of a rightmost lane
	speedLimit: number, -- studs/second
	roadName: string,
	district: string,
	-- Successor lanes reachable from the end of this lane. A lane entering an
	-- intersection lists the connector lanes (straight / left / right).
	next: { number },
	-- Same-direction neighbours on the same road section (lane changes).
	left: number?,
	right: number?,
	-- True for the short lanes that cross an intersection or join a ramp.
	connector: boolean,
	turn: ("straight" | "left" | "right" | "merge")?,
	-- What controls the END of this lane (its stop line), if anything.
	control: Control?,
	signalId: number?,
	signalGroup: number?,
	-- Structure flags used by rendering and audio.
	elevated: boolean?,
	tunnel: boolean?,
	private: boolean?, -- the start lot and the way into it: players only, no traffic
}

export type Road = {
	id: number,
	name: string,
	class: RoadClass,
	points: { Vector3 }, -- road centre line
	width: number, -- full paved width
	lanesPerDirection: number,
	oneWay: boolean,
	speedLimit: number,
	district: string,
	laneIds: { number },
	elevated: boolean?,
	tunnel: boolean?,
}

export type Intersection = {
	id: number,
	position: Vector3,
	radius: number,
	roadNames: { string },
	signalId: number?,
}

-- A fixed-time traffic signal. Group g is green during slot g of the cycle:
--   slot length = green + yellow + allRed, cycle = groups * slot length.
-- State is a pure function of server time, so it never needs replication.
export type Signal = {
	id: number,
	position: Vector3,
	groups: number,
	green: number,
	yellow: number,
	allRed: number,
	offset: number,
}

export type District = {
	id: string,
	name: string,
	kind: "Downtown" | "Commercial" | "Residential" | "Industrial" | "Highway" | "Rural" | "Civic",
	min: Vector3, -- axis-aligned bounds (Y ignored)
	max: Vector3,
}

-- A parcel of land between roads that the builder fills with buildings.
export type Block = {
	id: number,
	district: string,
	kind: string,
	center: Vector3,
	size: Vector3, -- X/Z footprint, Y = suggested max building height
	rotation: number, -- radians about Y
}

export type Poi = {
	id: string,
	kind: "PoliceStation" | "Substation" | "GasStation" | "RestStop" | "Parking" | "Landmark" | "SpeedTrap",
	name: string,
	cframe: CFrame,
	district: string,
}

export type SpawnPoint = {
	id: string,
	name: string,
	kind: "Staging" | "HQ" | "Substation" | "Highway" | "TestTrack",
	cframe: CFrame, -- vehicle spawn pose, on the road surface, facing travel direction
}

export type Plan = {
	seed: number,
	min: Vector3, -- world bounds
	max: Vector3,
	roads: { Road },
	lanes: { Lane },
	intersections: { Intersection },
	signals: { Signal },
	districts: { District },
	blocks: { Block },
	pois: { Poi },
	spawns: { SpawnPoint },
}

return {}
