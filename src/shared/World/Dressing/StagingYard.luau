--!strict
--[[
	StagingYard — the modelled pieces of the motor pool yard (Config/YardConfig;
	World/Build/Staging and Garage build the floors, walls and lights under
	them): barrier, gate, kerbed islands with their parking stalls, masts, the
	ribbed garage front with its copper portals, showroom glass, car park
	decks, covered cars, and the parked patrol cars. Client-built, like all
	dressing; without the road kit plain blocks mark the same things.

		StagingYard.items(at)   -- shape pieces (far) and parked cars (near)
]]

local Dressing = require(script.Parent.Dressing)
local Lots = require(script.Parent.Lots)
local Pieces = require(script.Parent.Pieces)
local Staging = require(script.Parent.Parent.Build.Staging)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Collector = Pieces.Collector
type At = (number, number, number) -> CFrame

local Y = YardConfig
local MODULE = 25
local STOREY = 12
local PI = math.pi
-- Pieces run along Z with their street side on -X; these turn that side ...
local TO_ROAD = CFrame.Angles(0, -PI / 2, 0) -- ... toward the road
local TO_GARAGE = CFrame.Angles(0, PI / 2, 0) -- ... away from it
local WITH_TRAFFIC = CFrame.Angles(0, PI, 0) -- ... downstream

local StagingYard = {}

StagingYard.KIT = "StagingYard"

-- A kit piece at `cframe`; `look` matters only for pieces that glow.
local function piece(P: Collector, name: string, cframe: CFrame, scale: Vector3?, look: string?)
	P:add({ look = look or "Steel", cframe = cframe, size = scale or Vector3.one, mesh = name })
end

-- A stand-in shown only without the kit.
local function plain(item: Pieces.Item)
	item.blocks = true
end

local function walls(P: Collector, at: At)
	for index, run in Staging.walls() do
		if index > 6 then
			break -- the back wall stands in nobody's sight: plain blocks only
		end
		local a, b = at(run[1], 0, run[2]).Position, at(run[3], 0, run[4]).Position
		local length = (b - a).Magnitude
		local count = math.max(1, math.round(length / MODULE))
		local step = (b - a) / count
		for k = 1, count do
			local middle = a + step * (k - 0.5)
			piece(P, "Barrier", CFrame.lookAt(middle, middle + step), Vector3.new(1, 1, step.Magnitude / MODULE))
		end
	end
	piece(P, "GateArch", at(0, 0, Y.gate.deep) * TO_ROAD)
end

local function rows(P: Collector, at: At)
	for _, row in Y.rows do
		for _, side in { -1, 1 } do
			local middle = side * (Y.row.from + Y.row.modules * MODULE / 2)
			piece(P, "KerbRow", at(middle, 0, row.deep) * TO_GARAGE)
			for _, face in row.sides do
				piece(P, "StallRow", at(middle, 0, row.deep) * (if face < 0 then TO_ROAD else TO_GARAGE))
				for k = 2, Y.row.modules * 2 - 1, 6 do
					plain(
						P:box(
							"FloorJoint",
							at(side * (Y.row.from + k * Y.stall.width), 0.03, row.deep + face * Y.stall.middle),
							Vector3.new(1.6, 0.06, 19)
						)
					)
				end
			end
		end
	end
end

local function masts(P: Collector, at: At)
	for _, spot in Y.mast.at do
		local foot = at(spot[1], 0, spot[2])
		piece(P, "YardLamp", foot)
		piece(P, "YardLampLens", foot, nil, "YardLens")
		plain(P:box("YardLens", foot * CFrame.new(0, Y.mast.height + 0.4, 0), Vector3.new(8, 0.6, 1.6)))
	end
end

local function garage(P: Collector, at: At)
	local G = Y.garage
	local front = at(0, 0, G.deep) * TO_ROAD
	local function clad(from: number, to: number, y: number)
		local count = math.max(1, math.round((to - from) / MODULE))
		local width = (to - from) / count
		for k = 1, count do
			-- (the pieces' Z runs against the traffic here)
			piece(P, "Cladding", front * CFrame.new(0, y, from + (k - 0.5) * width), Vector3.new(1, 1, width / MODULE))
		end
	end
	local frame = 22 -- half a portal's width; the working bay's is half as wide again
	local half, side = G.width / 2, G.side.along
	local gaps = { { -half, -side - frame }, { -side + frame, -frame * 1.5 } }
	for level = 0, 1 do
		for _, gap in gaps do
			clad(gap[1], gap[2], level * STOREY)
			clad(-gap[2], -gap[1], level * STOREY)
		end
	end
	clad(-half, half, G.band)
	piece(P, "BayPortal", front, Vector3.new(1, 1, 1.5))
	for _, along in { -side, side } do
		piece(P, "BayPortal", front * CFrame.new(0, 0, along))
		piece(P, "BayPortalLens", front * CFrame.new(0, 0, along))
		piece(P, "TwoPostLift", at(along, 0.4, G.deep + 52))
	end
	for _, x in { -122, -70, -36, 36, 70, 122 } do
		piece(P, "Bollard", at(x, 0, G.deep - 6))
	end
end

local function covered(P: Collector, at: At)
	for _, spot in Y.plinths.at do
		local stand = at(spot[1], 0, spot[2]) * CFrame.Angles(0, math.rad(Y.plinths.turn), 0)
		piece(P, "DisplayPlinth", stand)
		piece(P, "CarCover", stand * CFrame.new(0, 0.85, 0))
		plain(P:box("AviationRed", stand * CFrame.new(0, 2.6, 0), Vector3.new(7.4, 3.6, 18)))
	end
end

local function showroom(P: Collector, at: At)
	local S = Y.showroom
	local middle = S.from + S.modules * MODULE / 2
	piece(P, "StorefrontLens", at(S.front, 0, middle) * WITH_TRAFFIC, Vector3.new(1, 1, S.modules))
	for k = 0, S.modules - 1 do
		local front = at(S.front, 0, S.from + (k + 0.5) * MODULE) * WITH_TRAFFIC
		piece(P, "Storefront", front)
		plain(P:box("OfficeGlass", front * CFrame.new(0.4, 6.8, 0), Vector3.new(0.3, 12.4, MODULE - 0.6)))
	end
end

local function carpark(P: Collector, at: At)
	local C = Y.carpark
	local middle = C.from + C.modules * MODULE / 2
	piece(P, "CarParkFront", at(C.front, 0, middle))
	piece(P, "CarParkTubes", at(C.front, 0, middle), nil, "ParkLens")
	for level = 0, C.levels - 1 do
		plain(
			P:box(
				"SodiumDim",
				at(C.front + C.facade, level * STOREY + 7, middle),
				Vector3.new(0.6, 6, C.modules * MODULE - 4)
			)
		)
	end
end

-- Patrol cars standing in the stalls, in the garage and in the showroom.
local function cars(P: Collector, at: At)
	local rng = Rng.new(20261222)
	local function park(frame: CFrame)
		Lots.car(P, { body = "sedan", color = 1, police = true }, frame)
	end
	for _, row in Y.rows do
		for _, face in row.sides do
			for _, side in { -1, 1 } do
				for k = 0, Y.row.modules * 2 - 1 do
					if rng:Chance(Y.parkedShare) then
						local along = side * (Y.row.from + (k + 0.5) * Y.stall.width + Y.stall.width / 2)
						if math.abs(along) < Y.row.from + Y.row.modules * MODULE - 4 then
							-- nose to the island
							park(
								at(along, 0, row.deep + face * Y.stall.middle)
									* CFrame.Angles(0, if face < 0 then PI else 0, 0)
							)
						end
					end
				end
			end
		end
	end
	for _, along in { -Y.garage.side.along, Y.garage.side.along } do
		park(at(along, 0.4, Y.garage.deep + 26))
	end
	local S = Y.showroom
	for k = 1, 3 do
		park(at(S.front - 27, 0.4, S.from + (k - 0.5) * S.modules * MODULE / 3) * CFrame.Angles(0, math.rad(-60), 0))
	end
end

function StagingYard.items(at: At): ({ Pieces.Item }, { Pieces.Item })
	local P = Pieces.new()
	walls(P, at)
	rows(P, at)
	masts(P, at)
	garage(P, at)
	covered(P, at)
	showroom(P, at)
	carpark(P, at)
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
	local centre = Vector3.new(block.center.X, WorldConfig.RoadY, block.center.Z)
	ctx:addTogether("skyline", StagingYard.KIT, centre, shape)
	ctx:addAll("medium", StagingYard.KIT, near)
end

return StagingYard
