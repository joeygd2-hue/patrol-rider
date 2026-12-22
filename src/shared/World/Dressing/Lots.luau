--!strict
--[[
	Lots — parked cars and the ground pieces around them (pure):

	  * Lots.parking(P, frame, size, rng, opts): a surface lot — asphalt pad,
	    a row of stalls facing the street (or two rows back to back), parked
	    cars at DressingConfig.parked.occupancy, lamp posts with lot lights;
	  * Lots.driveway(P, frame, rng): one car on a short concrete pad;
	  * Lots.car(P, spec, frame): one parked car item (CivilianBuilder body,
	    pivot on the surface at the footprint centre, Body collides when
	    DressingConfig.parked.collide is true).

	`frame` is the lot centre on the ground; LookVector points at the street.
]]

local CivilianVehicles = require(script.Parent.Parent.Parent.Config.CivilianVehicles)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)
local Pieces = require(script.Parent.Pieces)
local RngModule = require(script.Parent.Parent.Parent.Core.Rng)

type Collector = Pieces.Collector
type Rng = RngModule.Rng

local Lots = {}

local PARKED = DressingConfig.parked
local PAD = 0.2 -- asphalt / concrete pad thickness (top at y = PAD)

-- Footprint of a body id (width, height, length).
function Lots.size(body: string): Vector3
	local index = CivilianVehicles.indexOf(body) or 1
	local b = CivilianVehicles.bodies[index]
	return Vector3.new(b.width, 6, b.length)
end

-- One parked car.
function Lots.car(P: Collector, spec: Pieces.CarSpec, frame: CFrame, collide: boolean?): Pieces.Item
	local item = P:car(spec, frame)
	item.size = Lots.size(spec.body)
	item.collide = if collide == nil then PARKED.collide else collide
	return item
end

local function randomCar(rng: Rng): Pieces.CarSpec
	return {
		body = PARKED.bodies[rng:NextInteger(1, #PARKED.bodies)],
		color = rng:NextInteger(1, #CivilianVehicles.colors),
	}
end

-- Lamp post with a head that glows at night and carries a lot light.
function Lots.lamp(P: Collector, ground: CFrame, height: number, look: string, light: string?)
	P:vcyl("SteelDark", ground.Position, height, 0.7)
	local head = P:box(look, ground * CFrame.new(0, height + 0.3, -1.2), Vector3.new(1.4, 0.6, 3))
	head.light = light
end

export type ParkingOptions = {
	rows: number?, -- 1 (facing the street) or 2 (back to back)
	lamps: boolean?,
	occupancy: number?,
}

-- A surface parking lot of `size` (X along the street, Y deep) at `frame`.
function Lots.parking(P: Collector, frame: CFrame, size: Vector2, rng: Rng, opts: ParkingOptions?)
	local o: ParkingOptions = opts or {}
	local rows = o.rows or 1
	local occupancy = o.occupancy or PARKED.occupancy
	local w, d = PARKED.stallWidth, PARKED.stallDepth
	P:box("Asphalt", frame * CFrame.new(0, PAD / 2, 0), Vector3.new(size.X, PAD, size.Y))
	local stalls = math.max(1, math.floor((size.X - 4) / w))
	local rowZ = if rows == 2 then { -d / 2, d / 2 } else { size.Y / 2 - d / 2 - 2 }
	for rowIndex, z in rowZ do
		-- cars nose in toward the row's back line (away from the street; two
		-- rows meet back to back on the lot's centre line)
		local facing = if rows == 2 and rowIndex == 2 then 0 else math.pi
		local back = if facing == 0 then z - d / 2 else z + d / 2
		for index = 0, stalls do
			local x = (index - stalls / 2) * w
			P:box("Paint", frame * CFrame.new(x, PAD + 0.02, z), Vector3.new(0.35, 0.04, d - 1))
		end
		P:box("Paint", frame * CFrame.new(0, PAD + 0.02, back), Vector3.new(stalls * w, 0.04, 0.35))
		for index = 1, stalls do
			if rng:Chance(occupancy) then
				local x = (index - 0.5 - stalls / 2) * w
				local spec = randomCar(rng)
				local jitter = CFrame.new(rng:Range(-0.4, 0.4), 0, rng:Range(-0.6, 0.6))
					* CFrame.Angles(0, rng:Range(-0.04, 0.04), 0)
				-- a car longer than the stall stands out into the aisle, not into the row behind it
				local over = CFrame.new(0, 0, math.max(0, Lots.size(spec.body).Z + 1 - d) / 2)
				Lots.car(P, spec, frame * CFrame.new(x, PAD, z) * CFrame.Angles(0, facing, 0) * over * jitter)
			end
		end
	end
	if o.lamps ~= false then
		for _, x in { -size.X / 2 + 2, size.X / 2 - 2 } do
			Lots.lamp(
				P,
				frame * CFrame.new(x, 0, -size.Y / 2 + 2) * CFrame.Angles(0, math.pi, 0),
				20,
				"WhiteLamp",
				"LotLamp"
			)
		end
	end
end

-- One car on a concrete pad (house driveway); `frame` on the ground facing the street.
function Lots.driveway(P: Collector, frame: CFrame, rng: Rng)
	local spec = randomCar(rng)
	local size = Lots.size(spec.body)
	P:box("Concrete", frame * CFrame.new(0, PAD / 2, 0), Vector3.new(size.X + 3, PAD, size.Z + 4))
	local nose = if rng:Chance(0.5) then 0 else math.pi
	Lots.car(P, spec, frame * CFrame.new(0, PAD, 0) * CFrame.Angles(0, nose, 0))
end

return Lots
