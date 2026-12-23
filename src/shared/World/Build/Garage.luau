--!strict
--[[
	Garage — the two buildings of the start lot, the dealership and the
	workshop (Config/YardConfig `buildings`): what collides, what shines, the
	words on the fronts and the ring of the working outfitting bay. The
	buildings you see are the client's (World/Dressing/StagingYard): the solid
	boxes here are invisible.

		Garage.build(kit, building, at)    -- `at` = the building's own space
		Garage.bay(kit, at, anchor)        -- the ring; `anchor` carries the slot
		                                      by which client and server find it
		Garage.pylon(kit, at)              -- the dealership's sign by the lane
]]

local Kit = require(script.Parent.Kit)
local SiteKit = require(script.Parent.SiteKit)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Kit = Kit.Kit

local BAY = WorldConfig.Hub.bay
local SMOOTH, NEON = Enum.Material.SmoothPlastic, Enum.Material.Neon
local DARK = Color3.fromRGB(24, 26, 30)
local put = SiteKit.put

local Garage = {}

local function box(kit: Kit, name: string, cframe: CFrame, size: Vector3): BasePart
	return put(kit, name, cframe, size, DARK, SMOOTH, { collide = true, transparency = 1, shadow = false })
end

-- Letters floating a hair in front of the wall they belong to; `cframe` looks
-- at the reader.
local function letters(kit: Kit, cframe: CFrame, size: Vector2, text: string, color: Color3)
	local board = put(kit, "FrontLetters", cframe, Vector3.new(size.X, size.Y, 0.1), DARK, SMOOTH, {
		transparency = 1,
		shadow = false,
	})
	local gui = kit:text(board, Enum.NormalId.Front, text, color)
	gui.Brightness = 1
	gui.MaxDistance = 1500
	local label = gui:FindFirstChildOfClass("TextLabel")
	if label then
		label.FontFace = Font.fromName("Montserrat", Enum.FontWeight.Bold)
	end
end

local FRONT = CFrame.Angles(0, math.pi / 2, 0) -- a panel's front toward -X

function Garage.build(kit: Kit, building: YardConfig.Building, at: CFrame)
	for _, block in building.blocks do
		box(kit, block.name, at * CFrame.new(block.at), block.size)
	end
	-- a short slope up to the floor, so nobody drives against its edge
	local floor = building.blocks[1]
	local rise = floor.at.Y + floor.size.Y / 2
	box(
		kit,
		"FloorEdge",
		at * CFrame.new(-1.5, rise / 2 - 0.2, 0) * CFrame.Angles(0, 0, math.atan2(rise, 3)),
		Vector3.new(3, 0.4, floor.size.Z)
	)
	for _, strip in building.strips do
		local lamp = put(kit, "Downlight", at * CFrame.new(strip.at), strip.size, DARK, SMOOTH, {
			transparency = 1,
			shadow = false,
		})
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Bottom
		light.Color = building.light
		light.Brightness = strip.brightness
		light.Range = strip.range
		light.Angle = 150
		light.Shadows = false
		light.Enabled = true -- day and night
		light.Parent = lamp
	end
	for _, words in building.words do
		letters(kit, at * CFrame.new(words.at) * FRONT, words.size, words.text, words.color or YardConfig.letters)
	end
	local zone = put(kit, "BuildingAudioZone", at * CFrame.new(building.room.at), building.room.size, DARK, SMOOTH, {
		transparency = 1,
		shadow = false,
	})
	SiteKit.reverbZone({ zone }, "garage")
end

-- The car spot of the outfitting bay: thin lines round a tinted band.
function Garage.bay(kit: Kit, at: CFrame, anchor: BasePart)
	local spot = at * CFrame.new(BAY.ring, BAY.floor, 0)
	for index, disc in
		{
			{ radius = BAY.radius, color = BAY.ringColor, material = NEON },
			{ radius = BAY.radius - 0.35, color = BAY.floorColor:Lerp(BAY.ringColor, 0.35), material = SMOOTH },
			{ radius = BAY.radius - 2.2, color = BAY.ringColor, material = NEON },
			{ radius = BAY.radius - 2.4, color = BAY.floorColor, material = SMOOTH },
		}
	do
		put(
			kit,
			"NeonRing",
			spot * CFrame.new(0, index * 0.02 - 0.06, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(0.2, disc.radius * 2, disc.radius * 2),
			disc.color,
			disc.material,
			{ shadow = false, shape = Enum.PartType.Cylinder }
		)
	end
	-- nose (-Z) into the building
	SiteKit.slot(anchor, "BayCar", "BayCar", spot * CFrame.new(0, 0.1, 0) * CFrame.Angles(0, -math.pi / 2, 0))
	SiteKit.terminal(kit, at * CFrame.new(60, 0.2, 21) * CFrame.Angles(0, math.pi / 2, 0))
end

-- `at`: on the ground, X with the traffic; read from both directions.
function Garage.pylon(kit: Kit, at: CFrame)
	box(kit, "PylonBox", at * CFrame.new(0, 20, 0), Vector3.new(4.4, 40, 11))
	for _, side in { -1, 1 } do
		local face = at * CFrame.new(side * 1.2, 0, 0) * CFrame.Angles(0, -side * math.pi / 2, 0)
		letters(kit, face * CFrame.new(0, 33, 0), Vector2.new(8, 6), YardConfig.pylon.text, YardConfig.letters)
		letters(kit, face * CFrame.new(0, 28.6, 0), Vector2.new(8, 2.2), YardConfig.pylon.sub, YardConfig.letters)
	end
end

return Garage
