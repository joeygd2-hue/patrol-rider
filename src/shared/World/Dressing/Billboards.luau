--!strict
--[[
	Billboards — lit advertising boards for made-up brands along the
	Beltway: one every DressingConfig.billboards.spacing (+- jitter) on the
	right of each carriageway, `offset` beyond the paved edge, toed in toward
	approaching traffic. Every `vEvery`-th board is a V (two faces).

	A board: two steel legs, a catwalk, the panel with its SurfaceGui (brand
	from DressingConfig.Brands), a back frame and two lamp arms whose heads
	glow at night (one carries a wash light for the light pool). Class
	"large": they stream in from far so they never pop in at speed.
]]

local Clearance = require(script.Parent.Clearance)
local Dressing = require(script.Parent.Dressing)
local Pieces = require(script.Parent.Pieces)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)

type Ctx = Dressing.Ctx

local Billboards = {}

local CFG = DressingConfig.billboards

-- Pieces of one board face centred at `frame` (panel centre; LookVector =
-- the way the printed face looks). Returns the items.
function Billboards.face(P: Pieces.Collector, frame: CFrame, brand: number, withLegs: boolean)
	local panel = CFG.panel
	local face = P:box("Panel", frame, panel)
	face.gui = { face = Enum.NormalId.Front, kind = "brand", brand = brand }
	P:box("SteelDark", frame * CFrame.new(0, 0, panel.Z / 2 + 0.6), Vector3.new(panel.X + 1, panel.Y + 1, 0.4))
	local bottom = frame * CFrame.new(0, -panel.Y / 2 - 0.6, -1.6)
	P:box("Steel", bottom, Vector3.new(panel.X, 0.4, 3.2))
	for index, x in { -panel.X * 0.3, panel.X * 0.3 } do
		local arm = frame * CFrame.new(x, panel.Y / 2 + 0.8, -2.4)
		local head = P:box("WhiteLamp", arm, Vector3.new(2.2, 0.8, 1.4))
		if index == 1 then
			head.light = "BillboardWash"
		end
	end
	if withLegs then
		local legTop = frame * CFrame.new(0, -panel.Y / 2, panel.Z / 2 + 1.2)
		local height = legTop.Position.Y
		for _, x in { -panel.X * 0.28, panel.X * 0.28 } do
			local top = legTop * CFrame.new(x, 0, 0)
			P:vcyl("SteelDark", Vector3.new(top.Position.X, 0, top.Position.Z), height, 2.2)
		end
	end
end

-- One board (V when `v`) on the ground at `base`, facing `facing`.
function Billboards.board(P: Pieces.Collector, base: Vector3, facing: Vector3, brands: { number }, v: boolean)
	local panel = CFG.panel
	local y = CFG.legHeight + panel.Y / 2
	local centre = base + Vector3.new(0, y, 0)
	if not v then
		Billboards.face(P, CFrame.lookAt(centre, centre + facing), brands[1], true)
		return
	end
	-- V: two faces hinged at the centre, the apex toward approaching traffic,
	-- each face turned `half` outward
	local half = math.rad(16)
	for index, side in { -1, 1 } do
		local look = CFrame.lookAt(centre, centre + facing) * CFrame.Angles(0, -side * half, 0)
		local frame = look * CFrame.new(side * panel.X * 0.5 * math.cos(half), 0, 0)
		Billboards.face(P, frame, brands[index], false)
	end
	P:vcyl("SteelDark", base + facing * 2, CFG.legHeight - 0.5, 3)
	P:box(
		"Steel",
		CFrame.lookAt(centre, centre + facing) * CFrame.new(0, -panel.Y / 2 - 1, 4),
		Vector3.new(panel.X * 1.2, 0.6, 10)
	)
end

-- Generator phase: Beltway boards.
function Billboards.generate(ctx: Ctx)
	local rng = ctx:rng("billboards")
	local clearance = ctx.clearance
	local brandCount = #DressingConfig.Brands
	local count = 0
	local toe = math.rad(CFG.toe)
	for _, road in ctx.plan.roads do
		if road.class ~= "Highway" or road.elevated or road.tunnel then
			continue
		end
		local length = Clearance.length(road.points)
		if length < CFG.spacing * 0.4 then
			continue
		end
		for _, station in Clearance.stations(road.points, CFG.spacing, rng:Range(CFG.spacing * 0.2, CFG.spacing * 0.8)) do
			if rng:Chance(CFG.skipChance) then
				continue
			end
			local d, right = station.direction, station.right
			local offset = rng:Range(CFG.offset[1], CFG.offset[2])
			local jitter = rng:Range(-CFG.jitter, CFG.jitter)
			local s = math.clamp(station.s + jitter, 0, length)
			local p = station.position + d * (s - station.s)
			local base = Vector3.new(p.X, 0, p.Z) + right * (road.width / 2 + offset)
			local facing = (-d * math.cos(toe) - right * math.sin(toe)).Unit
			local frame = CFrame.lookAt(base, base + facing)
			local halfX = CFG.panel.X * 0.6 + 2
			if not clearance:rectFree(frame, halfX, 8, Clearance.LAND) then
				continue
			end
			count += 1
			local v = count % CFG.vEvery == 0
			local P = Pieces.new()
			Billboards.board(P, base, facing, { rng:NextInteger(1, brandCount), rng:NextInteger(1, brandCount) }, v)
			ctx:addAll("large", "Billboards", P.items)
			clearance:claimRect(frame, halfX, 8)
		end
	end
end

return Billboards
