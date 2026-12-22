--!strict
--[[
	Sites — the special blocks: Meridian Highway Patrol headquarters (apron,
	garage bays, GarageTerminal kiosks with ProximityPrompts, the character
	SpawnLocation), City Hall, the Eastgate substation, gas stations, rest
	area lots and the Proving Grounds skidpad and slalom.
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block
export type Job = () -> ()

local C = WorldConfig.Colors
local ROAD_Y = WorldConfig.RoadY
local MHP_BLUE = Color3.fromRGB(28, 52, 104)

local Sites = {}

local function frameOf(block: Block): CFrame
	return CFrame.new(block.center.X, ROAD_Y, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
end

local function part(
	kit: Kit,
	category: string,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	name: string?
): BasePart
	return kit:part(category, {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = collide,
		shadow = size.Y > 4,
		name = name,
	})
end

-- Paved apron whose top is at road height.
local function apron(kit: Kit, base: CFrame, size: Vector3)
	part(
		kit,
		"Sites",
		base * CFrame.new(0, -0.6, 0),
		Vector3.new(size.X, 1.2, size.Z),
		C.Asphalt,
		Enum.Material.Asphalt,
		true,
		"Apron"
	):AddTag(WorldConfig.Tags.RoadSurface)
end

local function headquarters(kit: Kit, block: Block)
	local base = frameOf(block)
	local sx, sz = block.size.X, block.size.Z
	-- local frame: -Z faces Patrol Drive (north of the block is the road side)
	apron(kit, base, Vector3.new(sx, 0, sz))
	local depth = 160
	local buildingZ = sz / 2 - depth / 2 - 20
	local building = part(
		kit,
		"Sites",
		base * CFrame.new(0, 20, buildingZ),
		Vector3.new(sx - 100, 40, depth),
		Color3.fromRGB(214, 214, 206),
		Enum.Material.Concrete,
		true,
		"Headquarters"
	)
	building.CastShadow = true
	part(
		kit,
		"Sites",
		base * CFrame.new(0, 41, buildingZ),
		Vector3.new(sx - 96, 2, depth + 4),
		MHP_BLUE,
		Enum.Material.Metal,
		true,
		"Roof"
	)
	-- garage bays along the front face
	local front = buildingZ - depth / 2
	local bays = 6
	for index = 1, bays do
		local x = (index - (bays + 1) / 2) * 40
		part(
			kit,
			"Sites",
			base * CFrame.new(x, 9, front - 0.3),
			Vector3.new(26, 18, 0.8),
			Color3.fromRGB(40, 44, 52),
			Enum.Material.Metal,
			false,
			"GarageBay"
		)
		part(
			kit,
			"Markings",
			base * CFrame.new(x, 0.04, front - 40),
			Vector3.new(0.5, 0.2, 60),
			C.Marking,
			Enum.Material.SmoothPlastic,
			false,
			"BayLine"
		):AddTag(WorldConfig.Tags.RoadMarking)
	end
	local sign = part(
		kit,
		"Sites",
		base * CFrame.new(0, 30, front - 0.6),
		Vector3.new(220, 12, 1),
		MHP_BLUE,
		Enum.Material.SmoothPlastic,
		false,
		"HeadquartersSign"
	)
	kit:text(sign, Enum.NormalId.Front, string.upper(GameConfig.Department), Color3.new(1, 1, 1))
	-- garage terminals (open the motor pool UI)
	for _, x in { -150, 150 } do
		local kiosk = part(
			kit,
			"Sites",
			base * CFrame.new(x, 2.5, front - 70),
			Vector3.new(3, 5, 2),
			Color3.fromRGB(60, 64, 72),
			Enum.Material.Metal,
			true,
			"GarageTerminal"
		)
		kiosk:AddTag(GameConfig.Tags.GarageTerminal)
		local screen = part(
			kit,
			"Sites",
			base * CFrame.new(x, 4, front - 71.05),
			Vector3.new(2.4, 1.6, 0.1),
			Color3.fromRGB(90, 170, 255),
			Enum.Material.Neon,
			false,
			"Screen"
		)
		screen.CastShadow = false
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "GaragePrompt"
		prompt.ActionText = "Open Motor Pool"
		prompt.ObjectText = "Garage Terminal"
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.ClickablePrompt = true
		prompt.Exclusivity = Enum.ProximityPromptExclusivity.OneGlobally
		prompt.Style = Enum.ProximityPromptStyle.Default
		prompt.UIOffset = Vector2.new(0, 0)
		prompt.Enabled = true
		prompt.Parent = kiosk
	end
	-- character spawn on the apron
	local spawn = kit:part("Sites", {
		className = "SpawnLocation",
		name = "HeadquartersSpawn",
		size = Vector3.new(14, 1, 14),
		cframe = base * CFrame.new(0, 0.5, front - 90),
		color = MHP_BLUE,
		material = Enum.Material.SmoothPlastic,
		collide = true,
	}) :: SpawnLocation
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.AllowTeamChangeOnTouch = false
	spawn.Enabled = true
	-- flagpole
	part(
		kit,
		"Sites",
		base * CFrame.new(-sx / 2 + 30, 25, -sz / 2 + 30),
		Vector3.new(1, 50, 1),
		C.Metal,
		Enum.Material.Metal,
		true,
		"Flagpole"
	)
	part(
		kit,
		"Sites",
		base * CFrame.new(-sx / 2 + 36, 46, -sz / 2 + 30),
		Vector3.new(12, 7, 0.3),
		MHP_BLUE,
		Enum.Material.Fabric,
		false,
		"Flag"
	)
end

local function cityHall(kit: Kit, block: Block)
	local base = frameOf(block)
	local sx, sz = block.size.X, block.size.Z
	part(
		kit,
		"Sites",
		base * CFrame.new(0, 2, 0),
		Vector3.new(sx, 4, sz),
		C.Concrete,
		Enum.Material.Limestone,
		true,
		"Steps"
	)
	part(
		kit,
		"Sites",
		base * CFrame.new(0, 4 + 22, 20),
		Vector3.new(sx - 40, 44, sz - 60),
		Color3.fromRGB(226, 220, 204),
		Enum.Material.Limestone,
		true,
		"CityHall"
	)
	for index = 1, 8 do
		local x = (index - 4.5) * ((sx - 60) / 8)
		part(
			kit,
			"Sites",
			base * CFrame.new(x, 4 + 18, 20 - (sz - 60) / 2 - 8),
			Vector3.new(5, 36, 5),
			Color3.fromRGB(240, 236, 226),
			Enum.Material.Marble,
			true,
			"Column"
		)
	end
	kit:part("Sites", {
		size = Vector3.new(60, 60, 60),
		cframe = base * CFrame.new(0, 48 + 14, 20),
		color = Color3.fromRGB(120, 150, 140),
		material = Enum.Material.Metal,
		collide = true,
		shadow = true,
		shape = Enum.PartType.Ball,
		name = "Dome",
	})
end

local function substation(kit: Kit, block: Block)
	local base = frameOf(block)
	apron(kit, base, block.size)
	part(
		kit,
		"Sites",
		base * CFrame.new(30, 15, 0),
		Vector3.new(block.size.X - 80, 30, block.size.Z - 40),
		Color3.fromRGB(206, 206, 200),
		Enum.Material.Concrete,
		true,
		"Substation"
	)
	local sign = part(
		kit,
		"Sites",
		base * CFrame.new(30 - (block.size.X - 80) / 2 - 0.6, 22, 0),
		Vector3.new(1, 8, 60),
		MHP_BLUE,
		Enum.Material.SmoothPlastic,
		false,
		"SubstationSign"
	)
	kit:text(sign, Enum.NormalId.Left, "MHP SUBSTATION", Color3.new(1, 1, 1))
end

local function gasStation(kit: Kit, block: Block)
	local base = frameOf(block)
	local sx, sz = block.size.X, block.size.Z
	apron(kit, base, Vector3.new(sx, 0, sz))
	part(
		kit,
		"Sites",
		base * CFrame.new(0, 17, 0),
		Vector3.new(sx * 0.6, 2, sz * 0.45),
		Color3.fromRGB(230, 230, 230),
		Enum.Material.SmoothPlastic,
		true,
		"Canopy"
	)
	local band = part(
		kit,
		"Sites",
		base * CFrame.new(0, 17, 0),
		Vector3.new(sx * 0.6 + 0.4, 1, sz * 0.45 + 0.4),
		Color3.fromRGB(230, 60, 50),
		Enum.Material.Neon,
		false,
		"CanopyBand"
	)
	band.CastShadow = false
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			part(
				kit,
				"Sites",
				base * CFrame.new(dx * sx * 0.25, 8, dz * sz * 0.17),
				Vector3.new(1.6, 16, 1.6),
				C.Metal,
				Enum.Material.Metal,
				true,
				"Pillar"
			)
		end
		part(
			kit,
			"Sites",
			base * CFrame.new(dx * sx * 0.12, 2.5, 0),
			Vector3.new(3, 5, 2),
			Color3.fromRGB(200, 50, 45),
			Enum.Material.SmoothPlastic,
			true,
			"Pump"
		)
	end
	part(
		kit,
		"Sites",
		base * CFrame.new(0, 7, sz * 0.36),
		Vector3.new(sx * 0.5, 14, sz * 0.22),
		Color3.fromRGB(210, 200, 186),
		Enum.Material.Brick,
		true,
		"Shop"
	)
	local pylon = part(
		kit,
		"Sites",
		base * CFrame.new(sx * 0.45, 12, -sz * 0.4),
		Vector3.new(2, 24, 10),
		Color3.fromRGB(200, 50, 45),
		Enum.Material.SmoothPlastic,
		true,
		"FuelSign"
	)
	kit:text(pylon, Enum.NormalId.Left, "FUEL", Color3.new(1, 1, 1))
end

local function restLot(kit: Kit, block: Block)
	local base = frameOf(block)
	local sx, sz = block.size.X, block.size.Z
	apron(kit, base, Vector3.new(sx, 0, sz))
	for index = -6, 6 do
		part(
			kit,
			"Markings",
			base * CFrame.new(-sx / 2 + 20, 0.04, index * 22),
			Vector3.new(36, 0.2, 0.5),
			C.Marking,
			Enum.Material.SmoothPlastic,
			false,
			"StallLine"
		):AddTag(WorldConfig.Tags.RoadMarking)
	end
	part(
		kit,
		"Sites",
		base * CFrame.new(sx / 2 - 18, 8, 0),
		Vector3.new(30, 16, 60),
		Color3.fromRGB(176, 150, 120),
		Enum.Material.WoodPlanks,
		true,
		"RestBuilding"
	)
	part(
		kit,
		"Sites",
		base * CFrame.new(sx / 2 - 18, 17, 0),
		Vector3.new(36, 2, 68),
		Color3.fromRGB(80, 60, 50),
		Enum.Material.RoofShingles,
		true,
		"Roof"
	)
	local sign = part(
		kit,
		"Sites",
		base * CFrame.new(-sx / 2 + 2, 8, -sz / 2 + 30),
		Vector3.new(1, 8, 24),
		WorldConfig.Colors.SignGreen,
		Enum.Material.SmoothPlastic,
		true,
		"RestSign"
	)
	kit:text(sign, Enum.NormalId.Left, "REST AREA", Color3.new(1, 1, 1))
end

local function skidpad(kit: Kit, block: Block)
	local centre = CFrame.new(block.center.X, ROAD_Y, block.center.Z) * CFrame.Angles(0, 0, math.pi / 2)
	local diameter = block.size.X
	local function disc(d: number, lift: number, color: Color3, collide: boolean, name: string)
		kit:part("Sites", {
			size = Vector3.new(1.2, d, d),
			cframe = CFrame.new(0, lift - 0.6, 0) * centre,
			color = color,
			material = Enum.Material.Asphalt,
			collide = collide,
			shape = Enum.PartType.Cylinder,
			name = name,
		})
	end
	disc(diameter, 0, C.Asphalt, true, "Skidpad")
	disc(diameter - 30, 0.04, C.Marking, false, "SkidpadRing")
	disc(diameter - 32, 0.06, C.Asphalt, false, "SkidpadInner")
end

local function slalom(kit: Kit, block: Block)
	local base = frameOf(block)
	apron(kit, base, block.size)
	local cones = 10
	for index = 1, cones do
		local x = (index - (cones + 1) / 2) * (block.size.X / (cones + 1))
		part(
			kit,
			"Sites",
			base * CFrame.new(x, 1.2, 0),
			Vector3.new(1.6, 2.4, 1.6),
			Color3.fromRGB(255, 120, 20),
			Enum.Material.SmoothPlastic,
			false,
			"Cone"
		)
	end
end

local SITES: { [string]: (Kit, Block) -> () } = {
	HQ = headquarters,
	CityHall = cityHall,
	Substation = substation,
	GasStation = gasStation,
	RestStopLot = restLot,
	Skidpad = skidpad,
	Slalom = slalom,
}

-- Jobs that build every special block.
function Sites.jobs(kit: Kit, blocks: { Block }): { Job }
	local jobs: { Job } = {}
	for _, block in blocks do
		local build = SITES[block.kind]
		if build then
			table.insert(jobs, function()
				build(kit, block)
			end)
		end
	end
	return jobs
end

Sites.kinds = SITES

return Sites
