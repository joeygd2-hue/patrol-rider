--!strict
--[[
	Staging — the motor pool yard beside the Beltway (Config/YardConfig) where
	every player starts: a strip along the road, a gate, a lit lot with parking
	rows, start bays on the forecourt, and the garage with the working
	outfitting bay behind them (World/Build/Garage). The main menu films the
	player's car in front of the garage.

		Staging.place(positionAt)          -- block centre, size, rotation (CityPlan)
		Staging.starts(block)              -- start poses on the surface, first = straight way out
		Staging.exit(block)                -- pose on the strip outside the gate, with the traffic
		Staging.show(plan): CFrame?        -- where the menu's car stands
		Staging.home(plan): CFrame?        -- where characters stand (the SpawnLocation)
		Staging.bay(plan): CFrame?         -- the garage door on the asphalt, -Z outside
		Staging.build(kit, block)          -- the site

	Block frame: +X = direction of travel, -Z = toward the road.
]]

local Garage = require(script.Parent.Garage)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local SiteKit = require(script.Parent.SiteKit)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan

local C = WorldConfig.Colors
local HW = WorldConfig.Highway
local ST = YardConfig
local ROAD_Y = WorldConfig.RoadY
local THICK = 1.2
local PAINT = 0.06 -- thickness of the markings
local ASPHALT, CONCRETE = Enum.Material.Asphalt, Enum.Material.Concrete
local METAL, SMOOTH = Enum.Material.Metal, Enum.Material.SmoothPlastic

local Staging = {}

Staging.KIND = "Staging"

-- Block placement; `positionAt` is Highway.build's function of that name.
function Staging.place(
	positionAt: (carriageway: any, u: number, offset: number) -> (Vector3, Vector3)
): (Vector3, Vector3, number)
	local edge = HW.medianHalf + HW.lanes * HW.laneWidth + HW.shoulder
	local centre, direction = positionAt("cw", ST.s, edge + ST.depth / 2)
	local size = Vector3.new(ST.width, 0, ST.depth)
	return Vector3.new(centre.X, 0, centre.Z), size, math.atan2(-direction.Z, direction.X)
end

local function frameOf(block: Block): CFrame
	return CFrame.new(block.center.X, ROAD_Y, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
end

-- Pose on the surface: `along` and `deep` as in YardConfig, nose to the road,
-- turned `turn` radians to the left.
function Staging.at(block: Block, along: number, deep: number, turn: number?): CFrame
	return frameOf(block) * CFrame.new(along, 0, deep - ST.depth / 2) * CFrame.Angles(0, turn or 0, 0)
end

function Staging.starts(block: Block): { CFrame }
	local list: { CFrame } = {}
	local starts = ST.starts
	for index = 0, starts.count - 1 do
		table.insert(list, Staging.at(block, starts.from + index * starts.spacing, starts.deep))
	end
	return list
end

function Staging.exit(block: Block): CFrame
	return Staging.at(block, ST.exit.along, ST.exit.deep, -math.pi / 2)
end

-- The yard's block, nil in a plan without one.
function Staging.find(plan: Plan): Block?
	for _, block in plan.blocks do
		if block.kind == Staging.KIND then
			return block
		end
	end
	return nil
end

function Staging.show(plan: Plan): CFrame?
	local block = Staging.find(plan)
	return if block then Staging.at(block, ST.show.along, ST.show.deep, math.rad(ST.show.turn)) else nil
end

function Staging.home(plan: Plan): CFrame?
	local block = Staging.find(plan)
	return if block then Staging.at(block, ST.home.along, ST.home.deep) else nil
end

function Staging.bay(plan: Plan): CFrame?
	local block = Staging.find(plan)
	return if block then Staging.at(block, 0, ST.garage.deep) else nil
end

-- True while `position` is inside the yard (its walls, not the strip).
function Staging.inside(plan: Plan, position: Vector3): boolean
	local block = Staging.find(plan)
	if not block then
		return false
	end
	local p = frameOf(block):PointToObjectSpace(position)
	return math.abs(p.X) <= ST.width / 2 and p.Z <= ST.depth / 2 and p.Z >= ST.gate.deep - ST.depth / 2
end

-- Studs from `position` back to the upstream end of the strip beside the yard
-- (and a little more), 0 when it does not stand on the strip.
function Staging.stripAhead(plan: Plan, position: Vector3): number
	local block = Staging.find(plan)
	if not block then
		return 0
	end
	local p = Staging.at(block, 0, 0):PointToObjectSpace(position)
	local on = math.abs(p.X) <= ST.width / 2 and p.Z >= -2 and p.Z <= ST.gate.deep
	return if on then p.X + ST.width / 2 + 30 else 0
end

type At = (number, number, number) -> CFrame

-- The strip beside the road, tapered at both ends. The road is a lane wider
-- along its second half, so the strip starts that much further in there.
local function apron(kit: Kit, at: At)
	local A = ST.apron
	local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
	local first, last = -ST.width / 2 + A.taper.behind, A.ahead - A.taper.ahead
	local function slab(name: string, cframe: CFrame, size: Vector3, class: string?)
		local part = SiteKit.put(kit, name, cframe, size, ST.asphalt, ASPHALT, {
			collide = true,
			shadow = false,
			className = class,
		})
		part:AddTag(WorldConfig.Tags.RoadSurface)
	end
	slab(
		"StagingPad",
		at((first + A.wideFrom) / 2, -THICK / 2, A.deep / 2),
		Vector3.new(A.wideFrom - first, THICK, A.deep)
	)
	slab(
		"StagingPad",
		at((A.wideFrom + last) / 2, -THICK / 2, (A.wide + A.deep) / 2),
		Vector3.new(last - A.wideFrom, THICK, A.deep - A.wide)
	)
	-- wedges lying on their side, thin end away from the pad
	local depth, length = A.deep - A.wide, A.taper.ahead
	slab(
		"StagingTaper",
		at(last + length / 2, -THICK / 2, A.wide + depth / 2) * CFrame.fromMatrix(Vector3.zero, -Y, Z, -X),
		Vector3.new(THICK, depth, length),
		"WedgePart"
	)
	slab(
		"StagingTaper",
		at(first - A.taper.behind / 2, -THICK / 2, A.deep / 2) * CFrame.fromMatrix(Vector3.zero, Y, Z, X),
		Vector3.new(THICK, A.deep, A.taper.behind),
		"WedgePart"
	)
end

-- Barrier round the yard, open at the gate and where buildings close it.
-- Runs as { fromAlong, fromDeep, toAlong, toDeep }; the client stands the
-- modelled barrier on the same runs.
function Staging.walls(): { { number } }
	local x, front, back = ST.width / 2 - ST.wall.inset, ST.wall.deep, ST.depth - ST.wall.inset
	local gate = ST.gate.half + 2
	local S, P = ST.showroom, ST.carpark
	return {
		{ -x, front, -gate, front },
		{ gate, front, x, front },
		{ -x, front, -x, S.from },
		{ -x, S.from + S.modules * 25, -x, back },
		{ x, front, x, P.from },
		{ x, P.from + P.modules * 25, x, back },
		{ -x, back, -ST.garage.width / 2, back },
		{ ST.garage.width / 2, back, x, back },
	}
end

local function walls(kit: Kit, at: At)
	for _, run in Staging.walls() do
		local a, b = at(run[1], 0, run[2]).Position, at(run[3], 0, run[4]).Position
		local size = Vector3.new(ST.wall.size.X, ST.wall.size.Y, (b - a).Magnitude)
		SiteKit.put(
			kit,
			"StagingWall",
			CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, size.Y / 2, 0),
			size,
			ST.concrete,
			CONCRETE,
			{ collide = true, shadow = false }
		)
	end
end

local function gate(kit: Kit, at: At)
	local G = ST.gate
	for _, side in { -1, 1 } do
		SiteKit.put(
			kit,
			"GatePylon",
			at(side * G.half, 14.4, G.deep),
			Vector3.new(2.2, 28.8, 2.2),
			ST.garage.wall,
			METAL,
			{ collide = true }
		)
	end
	-- the sign band: the patrol's name to the road, the way out to the yard
	local band = SiteKit.put(
		kit,
		"GateSign",
		at(0, 25, G.deep),
		Vector3.new(70, 5.7, 2.9),
		Color3.fromRGB(18, 30, 62),
		SMOOTH,
		{ shadow = false }
	)
	local white = Color3.fromRGB(240, 242, 244)
	kit:text(band, Enum.NormalId.Front, G.text, white)
	kit:text(band, Enum.NormalId.Back, G.out, white)
end

local function islands(kit: Kit, at: At)
	local length = ST.row.modules * 25
	for _, row in ST.rows do
		for _, side in { -1, 1 } do
			SiteKit.put(
				kit,
				"KerbIsland",
				at(side * (ST.row.from + length / 2), 0.32, row.deep),
				Vector3.new(length - 0.4, 0.64, 5.7),
				ST.concrete,
				CONCRETE,
				{ collide = true, shadow = false }
			)
		end
	end
	for _, spot in ST.plinths.at do
		SiteKit.put(
			kit,
			"DisplayPlinth",
			at(spot[1], ST.plinths.size.Y / 2, spot[2]) * CFrame.Angles(0, math.rad(ST.plinths.turn), 0),
			ST.plinths.size,
			Color3.fromRGB(150, 150, 146),
			SMOOTH,
			{ collide = true, shadow = false }
		)
	end
end

local function markings(kit: Kit, at: At, block: Block)
	local function line(cframe: CFrame, size: Vector3)
		SiteKit.put(
			kit,
			"BayLine",
			cframe * CFrame.new(0, PAINT / 2 + 0.01, 0),
			size,
			ST.line,
			SMOOTH,
			{ shadow = false }
		)
	end
	-- start bays: a line between neighbours and one across the back
	local S = ST.starts
	for index = 0, S.count do
		line(at(S.from + (index - 0.5) * S.spacing, 0, S.deep), Vector3.new(0.5, PAINT, 22))
	end
	line(at(S.from + (S.count - 1) / 2 * S.spacing, 0, S.deep + 11), Vector3.new(S.count * S.spacing + 0.5, PAINT, 0.5))
	-- dashes up the middle aisle to the gate and along the front of the garage
	for deep = 62, 312, 25 do
		line(at(0, 0, deep), Vector3.new(0.5, PAINT, 10))
	end
	for along = -240, 240, 40 do
		if math.abs(along) > 20 then
			line(at(along, 0, 312), Vector3.new(10, PAINT, 0.5))
		end
	end
end

-- Leaderboards on the islands (the client writes on them) and the areas that
-- start a mode (the client lights them): Client/Controllers/YardController.
local function boards(kit: Kit, at: At)
	local B = ST.boards
	local middle = B.bottom + B.size.Y / 2
	for _, spot in B.list do
		local stand = at(spot.along, 0, B.deep) * CFrame.Angles(0, math.rad(spot.turn), 0)
		for _, side in { -1, 1 } do
			SiteKit.put(
				kit,
				"YardBoardLeg",
				stand * CFrame.new(side * (B.size.X / 2 - 3), B.bottom / 2, 0),
				Vector3.new(0.8, B.bottom, 0.8),
				ST.garage.dark,
				METAL,
				{ collide = true, shadow = false }
			)
		end
		local panel = SiteKit.put(
			kit,
			"YardBoard",
			stand * CFrame.new(0, middle, 0),
			B.size,
			Color3.fromRGB(12, 13, 16),
			SMOOTH,
			{ collide = true }
		)
		panel:SetAttribute("Board", spot.board)
		panel:SetAttribute("Title", spot.title)
		panel:SetAttribute("Unit", spot.unit)
		panel:AddTag(B.tag)
	end
end

local function zones(kit: Kit, at: At)
	local Z = ST.zones
	for _, spot in Z.list do
		local floor = at(spot.along, 0, spot.deep or Z.deep)
		local area = SiteKit.put(kit, "ModeZone", floor * CFrame.new(0, Z.size.Y / 2, 0), Z.size, spot.color, SMOOTH, {
			transparency = 1,
			shadow = false,
		})
		area:SetAttribute("Mode", spot.mode)
		area:SetAttribute("Variant", spot.variant)
		area:SetAttribute("Menu", spot.menu)
		area:SetAttribute("Title", spot.title)
		area:AddTag(Z.tag)
		for _, side in { -1, 1 } do
			for _, edge in
				{
					{ CFrame.new(side * Z.size.X / 2, PAINT, 0), Vector3.new(0.6, PAINT, Z.size.Z + 0.6) },
					{ CFrame.new(0, PAINT, side * Z.size.Z / 2), Vector3.new(Z.size.X - 0.6, PAINT, 0.6) },
				} :: { { any } }
			do
				SiteKit.put(kit, "ZoneLine", floor * edge[1], edge[2], spot.color, SMOOTH, { shadow = false })
			end
		end
	end
end

-- Poles and the invisible lights: the client switches both like street lamps
-- (Environment/Lamps); the modelled masts are dressing.
local function lamps(kit: Kit, at: At)
	local function lamp(name: string, kind: string, cframe: CFrame, size: Vector3, light: any)
		local look = WorldConfig.Lights.kinds[kind]
		local head = SiteKit.put(kit, name, cframe, size, C.LampOff, SMOOTH, {
			category = "StreetLights",
			transparency = 1,
			shadow = false,
		})
		light.Face = Enum.NormalId.Bottom
		light.Angle = look.angle
		light.Range = look.range
		light.Brightness = look.brightness
		light.Color = look.light
		light.Shadows = false
		light.Enabled = false
		light.Parent = head
		head:SetAttribute("Lamp", kind)
		head:SetAttribute("RoadY", ROAD_Y)
		head:AddTag(GameConfig.Tags.StreetLight)
	end
	for _, spot in ST.mast.at do
		local height = ST.mast.height
		SiteKit.put(
			kit,
			"YardMast",
			at(spot[1], height / 2, spot[2]),
			Vector3.new(0.45, height, 0.45),
			C.Metal,
			METAL,
			{ collide = true, shadow = false, category = "StreetLights" }
		)
		lamp("MastLight", "mast", at(spot[1], height, spot[2]), Vector3.new(1, 0.2, 1), Instance.new("SpotLight"))
	end
	for _, along in ST.wash.along do
		for _, deep in ST.wash.deep do
			lamp("WashLight", "wash", at(along, ST.wash.height, deep), ST.wash.size, Instance.new("SurfaceLight"))
		end
	end
end

function Staging.build(kit: Kit, block: Block)
	local function at(along: number, y: number, deep: number): CFrame
		return Staging.at(block, along, deep) * CFrame.new(0, y, 0)
	end
	apron(kit, at)
	-- the lot itself: one slab, from the strip to the back wall
	local lot = SiteKit.put(
		kit,
		"YardLot",
		at(0, -THICK / 2, (ST.apron.deep + ST.depth) / 2),
		Vector3.new(ST.width, THICK, ST.depth - ST.apron.deep),
		ST.asphalt,
		ASPHALT,
		{ collide = true, shadow = false }
	)
	lot:AddTag(WorldConfig.Tags.RoadSurface)
	lot:AddTag(ST.tag)
	walls(kit, at)
	gate(kit, at)
	islands(kit, at)
	markings(kit, at, block)
	boards(kit, at)
	zones(kit, at)
	lamps(kit, at)
	Garage.build(kit, function(x: number, y: number, z: number): CFrame
		return at(x, y, ST.garage.deep + z)
	end, lot)
	Garage.showroom(kit, at)
	Garage.carpark(kit, at)

	-- where characters appear: beside the covered cars
	local spawn = SiteKit.put(
		kit,
		"StagingSpawn",
		at(ST.home.along, 0.02, ST.home.deep),
		Vector3.new(14, 0.2, 14),
		ST.asphalt,
		ASPHALT,
		{ collide = true, shadow = false, className = "SpawnLocation" }
	) :: SpawnLocation
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
	SiteKit.terminal(kit, at(ST.home.along - 12, 0, ST.home.deep + 14))
end

return Staging
