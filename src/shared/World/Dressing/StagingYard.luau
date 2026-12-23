--!strict
--[[
	StagingYard — what you see of the start lot (Config/YardConfig): the
	modelled dealership and workshop, the sign by the lane, the masts, the cars
	for sale and a few patrol cars. Client-built, like all dressing; the floor,
	the lights and everything that collides are the server's (World/Build/
	Staging, Garage). Until the meshes are there plain blocks show the same.

		StagingYard.items(at)   -- shape pieces (far) and parked cars (near)
]]

local Dressing = require(script.Parent.Dressing)
local Lots = require(script.Parent.Lots)
local Pieces = require(script.Parent.Pieces)
local Staging = require(script.Parent.Parent.Build.Staging)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Collector = Pieces.Collector
type At = (number, number, number) -> CFrame

local Y = YardConfig

local StagingYard = {}

StagingYard.KIT = "StagingYard"

-- A kit piece at `cframe`; `look` matters only for pieces that glow at night.
local function piece(P: Collector, name: string, cframe: CFrame, look: string?)
	P:add({ look = look or "Steel", cframe = cframe, size = Vector3.one, mesh = name })
end

-- A stand-in shown only without the kit.
local function plain(item: Pieces.Item)
	item.blocks = true
end

local function building(P: Collector, spec: YardConfig.Building, frame: CFrame)
	for _, part in spec.pieces do
		piece(P, part.name, frame, part.look)
	end
	for _, block in spec.blocks do
		plain(P:box(block.look, frame * CFrame.new(block.at), block.size))
	end
	for _, strip in spec.strips do
		plain(P:box("BayNeon", frame * CFrame.new(strip.at + Vector3.new(0, 0.2, 0)), strip.size))
	end
end

local function masts(P: Collector, at: At)
	for _, spot in Y.mast.at do
		local foot = at(spot[1], 0, spot[2])
		piece(P, "YardLamp", foot)
		piece(P, "YardLampLens", foot, "YardLens")
		plain(P:box("YardLens", foot * CFrame.new(0, Y.mast.height + 0.4, 0), Vector3.new(8, 0.6, 1.6)))
	end
end

local function cars(P: Collector, at: At)
	local function park(frame: CFrame, color: number)
		Lots.car(P, { body = "sedan", color = color, police = true }, frame)
	end
	local row = Y.parked
	for index = 0, row.count - 1 do
		park(at(row.from + index * row.spacing, 0, row.deep), 1)
	end
	local inside = Staging.building(at, Y.buildings.dealership)
	for index, pad in Y.pads do
		park(inside * CFrame.new(pad[1], 0.5, pad[2]) * CFrame.Angles(0, math.rad(pad[3]) + math.pi / 2, 0), index)
	end
end

function StagingYard.items(at: At): ({ Pieces.Item }, { Pieces.Item })
	local P = Pieces.new()
	for _, spec in Y.buildings do
		building(P, spec, Staging.building(at, spec))
	end
	local pylon = at(Y.pylon.along, 0, Y.pylon.deep)
	piece(P, "DealershipPylon", pylon)
	piece(P, "DealershipPylonLens", pylon)
	plain(P:box("MhpNavy", pylon * CFrame.new(0, 20, 0), Vector3.new(2.2, 40, 9)))
	masts(P, at)
	local near = Pieces.new()
	cars(near, at)
	return P.items, near.items
end

function StagingYard.generate(ctx: Dressing.Ctx)
	local block = Staging.find(ctx.plan)
	if not block then
		return
	end
	local shape, near = StagingYard.items(function(along: number, y: number, deep: number): CFrame
		return Staging.at(block, along, deep) * CFrame.new(0, y, 0)
	end)
	ctx:addTogether("skyline", StagingYard.KIT, block.center, shape)
	ctx:addAll("medium", StagingYard.KIT, near)
end

return StagingYard
