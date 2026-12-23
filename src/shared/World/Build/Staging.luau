--!strict
--[[
	Staging — the start lot beside the bay straight (Config/YardConfig): a
	paved lot with start bays, the dealership and the workshop with the
	working outfitting bay. Its outer walls and the ways in and out belong to
	the map (World/Build/Expressway). The main menu films the player's car in
	front of the workshop.

		Staging.starts(block)              -- start poses on the surface, first = nearest the middle, nose to the buildings
		Staging.exit(block)                -- pose on the lane out of the lot, with the traffic
		Staging.show(plan): CFrame?        -- where the menu's car stands
		Staging.home(plan): CFrame?        -- where characters stand (the SpawnLocation)
		Staging.building(at, spec)         -- a building's own space (YardConfig.Building)
		Staging.inside(plan, position)     -- on the lot
		Staging.build(kit, block)          -- the site

	Block frame: +X = direction of travel, -Z = toward the road; the block's
	centre lies on the surface.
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
local ST = YardConfig
local THICK = 1.2
local PAINT = 0.06 -- thickness of the markings
local ASPHALT = Enum.Material.Asphalt
local METAL, SMOOTH = Enum.Material.Metal, Enum.Material.SmoothPlastic

local Staging = {}

Staging.KIND = "Staging"

local function frameOf(block: Block): CFrame
	return CFrame.new(block.center) * CFrame.Angles(0, block.rotation, 0)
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
		local side = if index % 2 == 0 then 1 else -1
		local along = side * (starts.inner + index // 2 * starts.spacing)
		table.insert(list, Staging.at(block, along, starts.deep, math.pi))
	end
	return list
end

function Staging.exit(block: Block): CFrame
	return Staging.at(block, ST.exit.along, ST.exit.deep, -math.pi / 2) -- with the traffic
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

type At = (number, number, number) -> CFrame

-- Turns a building's +X away from the road.
local INWARD = CFrame.Angles(0, -math.pi / 2, 0)

function Staging.building(at: At, spec: YardConfig.Building): CFrame
	return at(spec.along, 0, spec.deep) * INWARD
end

-- True while `position` is on the lot.
function Staging.inside(plan: Plan, position: Vector3): boolean
	local block = Staging.find(plan)
	if not block then
		return false
	end
	local p = frameOf(block):PointToObjectSpace(position)
	return math.abs(p.X) <= ST.width / 2 and math.abs(p.Z) <= ST.depth / 2 and math.abs(p.Y) < 60
end

local function markings(kit: Kit, at: At)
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
	-- start bays: a line between neighbours
	local S = ST.starts
	for _, side in { -1, 1 } do
		for index = 0, S.count / 2 do
			line(at(side * (S.inner + (index - 0.5) * S.spacing), 0, S.deep), Vector3.new(0.5, PAINT, 22))
		end
	end
	local row = ST.parked
	for index = 0, row.count do
		line(at(row.from + (index - 0.5) * row.spacing, 0, row.deep), Vector3.new(0.5, PAINT, 22))
	end
	-- the lane through the lot: an edge line towards the bays, arrows to the way out
	local lane = ST.through + 9
	line(at(0, 0, lane), Vector3.new(ST.width - 60, PAINT, 0.5))
	for along = -200, 200, 100 do
		line(at(along, 0, ST.through), Vector3.new(9, PAINT, 0.6))
		for _, side in { -1, 1 } do
			line(
				at(along + 3.4, 0, ST.through + side * 1.2) * CFrame.Angles(0, side * math.rad(35), 0),
				Vector3.new(4, PAINT, 0.6)
			)
		end
	end
end

-- Areas that open a page or start a mode (the client lights them:
-- Client/Controllers/YardController).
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
		head:SetAttribute("RoadY", at(0, 0, 0).Position.Y)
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
	-- the lot itself: one slab
	local lot = SiteKit.put(
		kit,
		"YardLot",
		at(0, -THICK / 2, ST.depth / 2),
		Vector3.new(ST.width, THICK, ST.depth),
		ST.asphalt,
		ASPHALT,
		{ collide = true, shadow = false }
	)
	lot:AddTag(WorldConfig.Tags.RoadSurface)
	lot:AddTag(ST.tag)
	markings(kit, at)
	zones(kit, at)
	lamps(kit, at)
	for _, spec in ST.buildings do
		Garage.build(kit, spec, Staging.building(at, spec))
	end
	Garage.bay(kit, Staging.building(at, ST.buildings.workshop), lot)
	Garage.pylon(kit, at(ST.pylon.along, 0, ST.pylon.deep))

	-- where characters appear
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
	SiteKit.terminal(kit, at(ST.home.along + 12, 0, ST.home.deep + 14))
end

return Staging
