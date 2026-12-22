--!strict
--[[
	Staging — the patrol staging area: a paved pull-off beside the Beltway
	(WorldConfig.Staging) where every player starts. Two rows of start bays point
	down the motorway, cruisers stand along the back wall (client dressing,
	World/Dressing/StagingYard), and the main menu films the player's car here
	with the skyline behind it.

		Staging.place(positionAt)          -- block centre, size, rotation (CityPlan)
		Staging.starts(block)              -- start poses on the road surface, first = front bay
		Staging.show(plan): CFrame?        -- where the menu's car stands
		Staging.home(plan): CFrame?        -- where characters stand (the SpawnLocation)
		Staging.build(kit, block)          -- the site

	Block frame: +X = direction of travel, -Z = toward the road.
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local StreetLights = require(script.Parent.Parent.Props.StreetLights)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
type Plan = PlanTypes.Plan

local C = WorldConfig.Colors
local HW = WorldConfig.Highway
local ST = WorldConfig.Staging
local ROAD_Y = WorldConfig.RoadY
local THICK = 1.2

local Staging = {}

Staging.KIND = "Staging"

-- Block placement; `positionAt` is Highway.build's function of that name.
function Staging.place(
	positionAt: (carriageway: any, u: number, offset: number) -> (Vector3, Vector3)
): (Vector3, Vector3, number)
	local edge = HW.medianHalf + HW.lanes * HW.laneWidth + HW.shoulder
	local centre, direction = positionAt("cw", ST.s, edge + ST.depth / 2)
	local size = Vector3.new(ST.length + 2 * ST.taper, 0, ST.depth)
	return Vector3.new(centre.X, 0, centre.Z), size, math.atan2(-direction.Z, direction.X)
end

local function frameOf(block: Block): CFrame
	return CFrame.new(block.center.X, ROAD_Y, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
end

-- A pose on the pad: `along` in the direction of travel from the middle,
-- `across` from the road's edge, turned `turn` radians to the left of travel.
local function pose(block: Block, along: number, across: number, turn: number): CFrame
	return frameOf(block) * CFrame.new(along, 0, across - ST.depth / 2) * CFrame.Angles(0, turn - math.pi / 2, 0)
end

function Staging.starts(block: Block): { CFrame }
	local list: { CFrame } = {}
	local starts = ST.starts
	for row = 0, starts.rows - 1 do
		for index = 0, starts.count - 1 do
			local along, across = starts.front - index * starts.spacing, starts.across + row * starts.row
			table.insert(list, pose(block, along, across, math.rad(starts.turn)))
		end
	end
	return list
end

local function find(plan: Plan): Block?
	for _, block in plan.blocks do
		if block.kind == Staging.KIND then
			return block
		end
	end
	return nil
end

function Staging.show(plan: Plan): CFrame?
	local block = find(plan)
	return if block then pose(block, ST.show.along, ST.show.across, math.rad(ST.show.turn)) else nil
end

function Staging.home(plan: Plan): CFrame?
	local block = find(plan)
	return if block then pose(block, ST.home.along, ST.home.across, 0) else nil
end

function Staging.build(kit: Kit, block: Block)
	local base = frameOf(block)
	local half = ST.depth / 2
	local function part(
		name: string,
		cframe: CFrame,
		size: Vector3,
		color: Color3,
		material: Enum.Material,
		collide: boolean?,
		class: string?
	): BasePart
		return kit:part("Sites", {
			name = name,
			cframe = base * cframe,
			size = size,
			color = color,
			material = material,
			collide = collide == true,
			shadow = size.Y > 4 and class == nil,
			className = class,
		})
	end
	local function paint(x: number, z: number, sx: number, sz: number)
		part("BayLine", CFrame.new(x, 0.02, z), Vector3.new(sx, 0.08, sz), C.Marking, Enum.Material.SmoothPlastic)
	end

	-- pad with a taper at each end (wedges lying on their side)
	local X, Y, Z = Vector3.xAxis, Vector3.yAxis, Vector3.zAxis
	local pad = part(
		"StagingPad",
		CFrame.new(0, -THICK / 2, 0),
		Vector3.new(ST.length, THICK, ST.depth),
		C.Asphalt,
		Enum.Material.Asphalt,
		true
	)
	pad:AddTag(WorldConfig.Tags.RoadSurface)
	pad:AddTag(ST.tag)
	local out = (ST.length + ST.taper) / 2
	local size = Vector3.new(THICK, ST.depth, ST.taper)
	local ahead = CFrame.fromMatrix(Vector3.new(out, -THICK / 2, 0), -Y, Z, -X)
	local behind = CFrame.fromMatrix(Vector3.new(-out, -THICK / 2, 0), Y, Z, X)
	for _, cframe in { ahead, behind } do
		part("StagingTaper", cframe, size, C.Asphalt, Enum.Material.Asphalt, true, "WedgePart"):AddTag(
			WorldConfig.Tags.RoadSurface
		)
	end

	-- start bays (a line down each side of the car), stalls along the wall
	for _, start in Staging.starts(block) do
		local bay = base:ToObjectSpace(start)
		for _, side in { -1, 1 } do
			part(
				"BayLine",
				bay * CFrame.new(side * 5, 0.02, 0),
				Vector3.new(0.4, 0.08, 20),
				C.Marking,
				Enum.Material.SmoothPlastic
			)
		end
	end
	local stalls = ST.stalls
	for index = 0, stalls.count do
		paint(stalls.from + index * stalls.width, half - 4 - stalls.depth / 2, 0.4, stalls.depth)
	end

	-- wall along the back and both tapers
	local function wall(ax: number, az: number, bx: number, bz: number)
		local a, b = Vector3.new(ax, 1.7, az), Vector3.new(bx, 1.7, bz)
		part(
			"StagingWall",
			CFrame.lookAt((a + b) / 2, b),
			Vector3.new(1.4, 3.4, (b - a).Magnitude),
			C.Concrete,
			Enum.Material.Concrete,
			true
		)
	end
	local far = ST.length / 2
	wall(-far, half - 1, far, half - 1)
	wall(far, half - 1, far + ST.taper - 8, -half + 6)
	wall(-far, half - 1, -far - ST.taper + 8, -half + 6)

	-- the post: a low office, lit from inside, with the patrol's name on it
	local P = ST.post
	local office = CFrame.new(P.along, 0, half - 4 - P.size.Z / 2)
	local face = -P.size.Z / 2
	part("PostShell", office * CFrame.new(0, P.size.Y / 2, 0), P.size, P.wall, Enum.Material.Metal, true)
	part(
		"PostRoof",
		office * CFrame.new(0, P.size.Y + 0.4, -1.5),
		Vector3.new(P.size.X + 3, 0.8, P.size.Z + 5),
		P.roof,
		Enum.Material.Metal,
		true
	)
	-- (glass by day, lit at night: the CatsEye night-look hook)
	local function lit(name: string, cframe: CFrame, bar: Vector3, look: string)
		local p = part(name, cframe, bar, WorldConfig.NightLooks[look].day, Enum.Material.SmoothPlastic)
		p:SetAttribute("CatsEye", look)
		p:AddTag(WorldConfig.Tags.CatsEye)
	end
	for pane = -1, 1 do
		lit(
			"PostWindow",
			office * CFrame.new(-P.size.X * 0.1 + pane * P.size.X * 0.24, 4.8, face - 0.1),
			Vector3.new(P.size.X * 0.22, 4.2, 0.3),
			"flatsWarm"
		)
	end
	lit(
		"PostStrip",
		office * CFrame.new(0, P.size.Y + 0.4, face - 1.9 - 1.5),
		Vector3.new(P.size.X + 3, 0.35, 0.3),
		"hubBlue"
	)
	part(
		"PostDoor",
		office * CFrame.new(P.size.X * 0.38, 3.8, face - 0.1),
		Vector3.new(4.4, 7.6, 0.3),
		P.roof,
		Enum.Material.Metal
	)
	local sign = part(
		"PostSign",
		office * CFrame.new(0, P.size.Y + 3, face - 1),
		Vector3.new(P.size.X * 0.8, 3.6, 0.5),
		P.roof,
		Enum.Material.SmoothPlastic
	)
	kit:text(sign, Enum.NormalId.Front, "MERIDIAN HIGHWAY PATROL", Color3.new(1, 1, 1))

	-- white light over the pad
	for _, x in ST.lamps do
		StreetLights.post(
			kit,
			(base * CFrame.new(x, 0, half - 3)).Position,
			base:VectorToWorldSpace(-Z),
			"yard",
			ROAD_Y
		)
	end

	-- where characters appear, behind the last bay and out of the menu's picture
	local spawn = part(
		"StagingSpawn",
		CFrame.new(ST.home.along, 0.1, ST.home.across - half),
		Vector3.new(14, 0.4, 14),
		C.Asphalt,
		Enum.Material.Asphalt,
		true,
		"SpawnLocation"
	) :: SpawnLocation
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
end

return Staging
