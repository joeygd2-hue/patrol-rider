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
local BodyStyles = require(script.Parent.Parent.Styles.BodyStyles)

export type Layout = {
	spec: Types.BodySpec,
	profile: BodyStyles.Profile,
	L: number,
	W: number,
	H: number,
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
	seatTop: number, -- driver cushion top
	seatX: number,
	seatZ: number,
	chassisY: number, -- chassis part centre height
}

local Geometry = {}

-- Vertical room a seated default character needs above the cushion (studs).
Geometry.HEAD_ROOM = 3.0
-- Shortest roof the layout allows before it shortens the glass rakes.
local MIN_ROOF = 1.2

-- Height of the chassis part centre above the ground at rest (studs).
function Geometry.chassisCentreHeight(spec: Types.BodySpec): number
	return spec.rideHeight + (spec.height - spec.rideHeight) * 0.5
end

-- Full layout for a body spec. Pure; never yields.
function Geometry.layout(spec: Types.BodySpec): Layout
	local p = BodyStyles.get(spec.style)
	local L, W, H, r = spec.length, spec.width, spec.height, spec.wheelRadius
	local ride = spec.rideHeight
	local roofT = p.roof

	local archTop = 2 * r + p.archGap
	-- (min/max rather than math.clamp: clamp throws when the bounds cross)
	local belt = math.max(math.min(p.belt * H, H - roofT - 0.8), ride + 0.8)
	local fenderTop = math.min(math.max(belt, archTop + 0.15), H - roofT - 0.3)
	local gh = H - roofT - belt
	local gw = W * (1 - 2 * p.tumble)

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

	local front, rear = -L / 2, L / 2
	local axleF, axleR = -spec.wheelbase / 2, spec.wheelbase / 2
	local halfArch = r + p.archGap + 0.1
	local wsBase = front + hoodLen
	local wsTop = wsBase + run
	local rgBase = rear - deckLen
	local rgTop = rgBase - rearRun

	local seatTop = math.max(math.min(ride + 0.9, H - roofT - Geometry.HEAD_ROOM), ride + 0.15)
	return {
		spec = spec,
		profile = p,
		L = L,
		W = W,
		H = H,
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
		gh = gh,
		roofT = roofT,
		wsBase = wsBase,
		wsTop = wsTop,
		rgTop = rgTop,
		rgBase = rgBase,
		seatTop = seatTop,
		seatX = -gw * 0.24,
		seatZ = wsTop + 0.6,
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
