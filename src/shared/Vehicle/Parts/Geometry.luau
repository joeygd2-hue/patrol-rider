--!strict
--[[
	Geometry — pure layout maths for the part-built vehicle body.

	Build space: studs, ground at y = 0, car centred on x = z = 0, forward is
	-Z, right is +X. The chassis part centre sits at (0, chassisY, 0); the
	builder converts with CFrame.new(x, y, z) directly because the chassis is
	placed there too. Everything here is a plain number so the layout can be
	asserted without building instances.
]]

local Types = require(script.Parent.Parent.Parent.Types)
local VehicleLooks = require(script.Parent.Parent.Parent.Config.VehicleLooks)
local BodyStyles = require(script.Parent.Parent.Styles.BodyStyles)

export type Layout = {
	spec: Types.BodySpec,
	profile: BodyStyles.Profile,
	L: number,
	W: number,
	H: number, -- roof top: spec.height + roofLift
	r: number, -- wheel radius
	ride: number, -- floor height
	front: number, -- z of the nose (-L/2)
	rear: number, -- z of the tail (+L/2)
	axleF: number,
	axleR: number,
	archTop: number, -- top of the wheel openings
	archFrontF: number, -- z extent of the front wheel opening
	archRearF: number,
	archFrontR: number, -- z extent of the rear wheel opening
	archRearR: number,
	lipTop: number, -- top of the dark lower valance
	belt: number, -- window sill
	fenderTop: number, -- top of the front/rear body sections (>= belt)
	gw: number, -- greenhouse width
	gh: number, -- glass height (belt to roof underside)
	roofT: number,
	wsBase: number, -- windscreen base z
	wsTop: number, -- windscreen top z (roof front)
	rgTop: number, -- rear glass top z (roof rear)
	rgBase: number, -- rear glass base z
	roofLift: number, -- visual roof raised above spec.height for head room (studs)
	seatPartTop: number, -- DriveSeat part top surface (the SeatWeld reference)
	seatTop: number, -- visible driver cushion top (under the occupant's thighs)
	seatX: number,
	seatZ: number,
	chassisY: number, -- chassis part centre height
}

local Geometry = {}

-- Shortest roof the layout allows before it shortens the glass rakes.
local MIN_ROOF = 1.2

-- The greenhouse fields of a Layout (Geometry.ceilingAt takes either).
export type Greenhouse = {
	H: number, -- roof top (spec height + roof lift)
	gh: number,
	belt: number,
	roofT: number,
	wsBase: number,
	wsTop: number,
	rgTop: number,
	rgBase: number,
}

-- Height of the chassis part centre above the ground at rest (studs).
function Geometry.chassisCentreHeight(spec: Types.BodySpec): number
	return spec.rideHeight + (spec.height - spec.rideHeight) * 0.5
end

-- Cabin ceiling height at `z` (build space): the roof underside over the
-- roof, the inner glass line over the windscreen and rear glass, the belt
-- outside the greenhouse. Works on a Layout too. Pure; never yields.
function Geometry.ceilingAt(g: Greenhouse, z: number): number
	if z <= g.wsBase or z >= g.rgBase then
		return g.belt
	elseif z < g.wsTop then
		return g.belt + g.gh * (z - g.wsBase) / math.max(g.wsTop - g.wsBase, 1e-6)
	elseif z > g.rgTop then
		return g.belt + g.gh * (g.rgBase - z) / math.max(g.rgBase - g.rgTop, 1e-6)
	end
	return g.H - g.roofT
end

local function greenhouse(
	L: number,
	p: BodyStyles.Profile,
	belt: number,
	roofT: number,
	top: number,
	front: number,
	rear: number
): Greenhouse
	local gh = top - roofT - belt
	local hoodLen = p.hood * L
	local deckLen = p.deck * L
	local run = p.rake * gh
	local rearRun = p.rearRake * gh
	local roofLen = L - hoodLen - deckLen - run - rearRun
	if roofLen < MIN_ROOF then
		-- shorten both rakes in proportion until the roof fits
		local available = math.max(L - hoodLen - deckLen - MIN_ROOF, 0.4)
		local scale = available / (run + rearRun)
		run *= scale
		rearRun *= scale
	end
	local wsBase = front + hoodLen
	local rgBase = rear - deckLen
	return {
		H = top,
		gh = gh,
		belt = belt,
		roofT = roofT,
		wsBase = wsBase,
		wsTop = wsBase + run,
		rgTop = rgBase - rearRun,
		rgBase = rgBase,
	}
end

-- Head centre z: just behind the windscreen top, or mid-roof when the roof
-- is shorter than the head box.
local function headZFor(house: Greenhouse): number
	local occ = VehicleLooks.Occupant
	local reach = occ.headHalfDepth + occ.headMargin
	local front = house.wsTop + reach
	local back = house.rgTop - reach
	return if front <= back then front else (house.wsTop + house.rgTop) / 2
end

local HEAD_SAMPLES = 6 -- per half of the head depth

-- Height of the occupant's head (with hair) above the seat top at a
-- fraction `u` (-1 front .. 1 back) of its half depth: the 1.5 x 1.6 x 1.5
-- head box of VehicleLooks.Occupant, rounded in side view (an ellipse
-- inscribed in the box). Pure.
function Geometry.headProfile(u: number): number
	local occ = VehicleLooks.Occupant
	local ry = (occ.headTop - occ.headBottom) / 2
	return occ.headTop - ry + ry * math.sqrt(math.max(1 - u * u, 0))
end

-- Highest DriveSeat top (build-space Y) that keeps the head, centred at
-- `headZ`, under the cabin ceiling, before the roof clearance. Pure.
function Geometry.headRoom(g: Greenhouse, headZ: number): number
	local depth = VehicleLooks.Occupant.headHalfDepth
	local room = math.huge
	for i = -HEAD_SAMPLES, HEAD_SAMPLES do
		local u = i / HEAD_SAMPLES
		room = math.min(room, Geometry.ceilingAt(g, headZ + u * depth) - Geometry.headProfile(u))
	end
	return room
end

-- Lowest DriveSeat top the occupant allows: the collidable torso stays
-- above the floor, the thighs above the road (VehicleLooks.Occupant).
function Geometry.lowestSeat(ride: number): number
	local occ = VehicleLooks.Occupant
	return math.max(ride + occ.hipClearance - occ.hips, math.max(ride - occ.thighDip, occ.roadClearance) - occ.thighs)
end

-- Full layout for a body spec. Pure; never yields.
-- Seat: the DriveSeat top (`seatPartTop`) is as close to the preferred
-- cushion height as the seated-R15 head box allows (VehicleLooks.Occupant);
-- where even the lowest seat leaves the head above the roof, the visual roof
-- rises by the difference (`roofLift`, chassis and physics unchanged).
function Geometry.layout(spec: Types.BodySpec): Layout
	local p = BodyStyles.get(spec.style)
	local occ = VehicleLooks.Occupant
	local L, W, Hspec, r = spec.length, spec.width, spec.height, spec.wheelRadius
	local ride = spec.rideHeight
	local roofT = p.roof

	local archTop = 2 * r + p.archGap
	-- (min/max rather than math.clamp: clamp throws when the bounds cross)
	local belt = math.max(math.min(p.belt * Hspec, Hspec - roofT - 0.8), ride + 0.8)
	local fenderTop = math.min(math.max(belt, archTop + 0.15), Hspec - roofT - 0.3)
	local gw = W * (1 - 2 * p.tumble)
	local front, rear = -L / 2, L / 2

	local lowest = Geometry.lowestSeat(ride)
	local preferred = ride + occ.cushionAboveFloor - occ.thighs
	local function evaluate(lift: number): (Greenhouse, number, number)
		local house = greenhouse(L, p, belt, roofT, Hspec + lift, front, rear)
		local headZ = headZFor(house)
		return house, headZ, Geometry.headRoom(house, headZ) - occ.roofClearance
	end
	local lift = 0
	local house, headZ, highest = evaluate(0)
	for _ = 1, 8 do
		if highest >= lowest - 1e-6 or lift >= occ.maxRoofLift then
			break
		end
		lift = math.min(lift + (lowest - highest), occ.maxRoofLift)
		house, headZ, highest = evaluate(lift)
	end
	local seatPartTop = if highest >= lowest - 1e-6 then math.min(preferred, highest) else lowest

	local axleF, axleR = -spec.wheelbase / 2, spec.wheelbase / 2
	local halfArch = r + p.archGap + 0.1
	return {
		spec = spec,
		profile = p,
		L = L,
		W = W,
		H = house.H,
		r = r,
		ride = ride,
		front = front,
		rear = rear,
		axleF = axleF,
		axleR = axleR,
		archTop = archTop,
		archFrontF = axleF - halfArch,
		archRearF = axleF + halfArch,
		archFrontR = axleR - halfArch,
		archRearR = axleR + halfArch,
		lipTop = ride + p.lip,
		belt = belt,
		fenderTop = fenderTop,
		gw = gw,
		gh = house.gh,
		roofT = roofT,
		roofLift = lift,
		wsBase = house.wsBase,
		wsTop = house.wsTop,
		rgTop = house.rgTop,
		rgBase = house.rgBase,
		seatPartTop = seatPartTop,
		seatTop = seatPartTop + occ.thighs,
		seatX = -gw * 0.24,
		seatZ = headZ - occ.headForward,
		chassisY = Geometry.chassisCentreHeight(spec),
	}
end

-- Wheel centre positions in chassis-part space at static ride height (the
-- ARCHITECTURE §6.2 contract; the chassis sim depends on these exact values).
function Geometry.wheelAnchors(spec: Types.BodySpec): { FL: Vector3, FR: Vector3, RL: Vector3, RR: Vector3 }
	local y = spec.wheelRadius - Geometry.chassisCentreHeight(spec)
	local front, rear = -spec.wheelbase / 2, spec.wheelbase / 2
	return {
		FL = Vector3.new(-spec.trackFront / 2, y, front),
		FR = Vector3.new(spec.trackFront / 2, y, front),
		RL = Vector3.new(-spec.trackRear / 2, y, rear),
		RR = Vector3.new(spec.trackRear / 2, y, rear),
	}
end

return Geometry
