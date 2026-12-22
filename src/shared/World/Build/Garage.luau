--!strict
--[[
	Garage — the buildings of the motor pool yard (Config/YardConfig):

		Garage.build(kit, at, anchor)      -- ribbed garage, three open bays; the
		                                      middle one is the working outfitting bay
		Garage.showroom(kit, at)           -- glass showroom upstream
		Garage.carpark(kit, at)            -- open car park downstream

	`at(along, y, deep)` is a pose in the yard: +X with the traffic, +Z away
	from the road. The server builds floors, walls, roofs, lights and what
	collides, a little behind the modelled fronts (World/Dressing/StagingYard),
	so without the kit the same buildings stand there in plain walls.
]]

local Kit = require(script.Parent.Kit)
local SiteKit = require(script.Parent.SiteKit)
local Structures = require(script.Parent.Structures)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)
local YardConfig = require(script.Parent.Parent.Parent.Config.YardConfig)

type Kit = Kit.Kit
type At = (number, number, number) -> CFrame

local H = WorldConfig.Hub
local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local WHITE = Color3.fromRGB(236, 238, 240)
local put, nightNeon, slot = SiteKit.put, SiteKit.nightNeon, SiteKit.slot

local Garage = {}

-- A strip of light under a ceiling, on day and night.
local function strip(
	kit: Kit,
	cframe: CFrame,
	size: Vector3,
	light: { color: Color3, brightness: number, range: number, angle: number }
)
	local lamp =
		put(kit, "CeilingStrip", cframe, size, Color3.fromRGB(250, 246, 236), Enum.Material.Neon, { shadow = false })
	local surface = Instance.new("SurfaceLight")
	surface.Face = Enum.NormalId.Bottom
	surface.Color = light.color
	surface.Brightness = light.brightness
	surface.Range = light.range
	surface.Angle = light.angle
	surface.Shadows = false
	surface.Enabled = true
	surface.Parent = lamp
end

-- White letters on a dark board; `cframe` looks at the reader.
local function letters(kit: Kit, name: string, cframe: CFrame, size: Vector3, color: Color3, text: string)
	local board = put(kit, name, cframe, size, color, SMOOTH, { shadow = false })
	kit:text(board, Enum.NormalId.Front, text, WHITE)
end

-- The working outfitting bay: `at(x, y, z)` is the frame of its door (local -Z
-- outside), `anchor` carries the slot the client and server find it by.
local function outfittingBay(kit: Kit, at: At, anchor: BasePart)
	local B = H.bay
	local cx, front, back, width, height = 0, B.front, B.back, B.width, B.height
	local depth = back - front
	local cz = (front + back) / 2
	local wall = B.wall
	local floorColor = B.floorColor
	put(
		kit,
		"BayFloor",
		at(cx, 0.2, cz),
		Vector3.new(width - 4, 0.4, depth - 4),
		floorColor,
		Enum.Material.SmoothPlastic,
		{ collide = true, reflectance = 0.06, shadow = false }
	)
	put(
		kit,
		"BayWall",
		at(cx, height / 2, back - 1),
		Vector3.new(width, height, 2),
		wall,
		Enum.Material.CorrodedMetal,
		{ collide = true }
	)
	for _, side in { -1, 1 } do
		put(
			kit,
			"BayWall",
			at(cx + side * (width / 2 - 1), height / 2, cz),
			Vector3.new(2, height, depth),
			wall,
			Enum.Material.CorrodedMetal,
			{ collide = true }
		)
		-- door piers either side of the 60-stud door
		put(
			kit,
			"BayWall",
			at(cx + side * (width / 2 - 17.5), height / 2, front + 1),
			Vector3.new(35, height, 2),
			wall,
			Enum.Material.CorrodedMetal,
			{ collide = true }
		)
	end
	put(
		kit,
		"BayHeader",
		at(cx, 22, front + 1),
		Vector3.new(60, 12, 2),
		H.trim,
		Enum.Material.Metal,
		{ collide = true }
	)
	local roof = put(
		kit,
		"BayRoof",
		at(cx, height + 0.75, cz + 1),
		Vector3.new(width, 1.5, depth - 2),
		H.trim,
		Enum.Material.Metal,
		{ collide = true }
	)
	-- garage reverb inside the bay: the roof (upward probe) and an invisible
	-- box round the interior (camera inside it)
	local zone = put(
		kit,
		"BayAudioZone",
		at(cx, height / 2, cz),
		Vector3.new(width, height, depth),
		H.trim,
		Enum.Material.SmoothPlastic,
		{ collide = false, transparency = 1, shadow = false }
	)
	Structures.reverbZone({ roof, zone }, "garage")
	-- ceiling light grid (interior lighting, on day and night); the client's
	-- Dressing/Workshop hangs trusses, more lines and the fittings around it
	for index = 0, 4 do
		local lamp = put(
			kit,
			"BayCeilingLight",
			at(cx - 50 + index * 25, B.gridHeight, cz),
			Vector3.new(0.5, 0.3, depth - 12),
			H.interiorLight,
			Enum.Material.Neon,
			{ shadow = false }
		)
		if index % 2 == 0 then
			local light = Instance.new("SurfaceLight")
			light.Face = Enum.NormalId.Bottom
			light.Angle = B.lampAngle
			light.Range = B.lampRange
			light.Brightness = B.lampBrightness
			light.Color = H.interiorLight
			light.Shadows = false
			light.Enabled = true
			light.Parent = lamp
		end
	end
	for index = 0, 3 do
		put(
			kit,
			"BayCeilingLight",
			at(cx, B.gridHeight - 0.2, front + 20 + index * 30),
			Vector3.new(width - 12, 0.3, 0.5),
			H.interiorLight,
			Enum.Material.Neon,
			{ shadow = false }
		)
	end
	-- car spot: thin cyan lines round a tinted band, floor inside (lit day and night)
	local spot = at(cx, B.floor, B.ringZ)
	local tint = B.ringColor
	for index, disc in
		{
			{ radius = 17, color = tint, material = Enum.Material.Neon },
			{ radius = 16.6, color = floorColor:Lerp(tint, 0.42), material = Enum.Material.SmoothPlastic },
			{ radius = 13.9, color = tint, material = Enum.Material.Neon },
			{ radius = 13.7, color = floorColor, material = Enum.Material.SmoothPlastic },
		}
	do
		put(
			kit,
			"NeonRing",
			spot * CFrame.new(0, 0.08 + index * 0.02, 0) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(0.2, disc.radius * 2, disc.radius * 2),
			disc.color,
			disc.material,
			{ shadow = false, reflectance = if index % 2 == 0 then 0.06 else 0, shape = Enum.PartType.Cylinder }
		)
	end
	slot(anchor, "BayCar", "BayCar", spot * CFrame.new(0, 0.3, 0) * CFrame.Angles(0, math.pi, 0))
	-- two-post lifts either side
	for _, side in { -1, 1 } do
		local x = cx + side * B.liftX
		for _, dz in { -B.liftHalf, B.liftHalf } do
			put(
				kit,
				"LiftPost",
				at(x, 7.4, B.ringZ + dz),
				Vector3.new(1.6, 14, 1.6),
				Color3.fromRGB(220, 222, 226),
				Enum.Material.Metal,
				{ collide = true }
			)
		end
		put(
			kit,
			"LiftBeam",
			at(x, 14.6, B.ringZ),
			Vector3.new(1.4, 1, B.liftHalf * 2 + 2),
			Color3.fromRGB(220, 222, 226),
			Enum.Material.Metal
		)
	end
	-- tool cabinets along the back wall and the interior title
	for index = -1, 1 do
		put(
			kit,
			"ToolCabinet",
			at(cx + index * 30, 3.4, back - 4),
			Vector3.new(14, 6, 3),
			Color3.fromRGB(180, 40, 40),
			Enum.Material.Metal,
			{ collide = true }
		)
	end
	local title = put(
		kit,
		"BayTitle",
		at(cx, 11.4, back - 2.2), -- under the ceiling lamps, also seen from the far end of the yard
		Vector3.new(54, 5.6, 0.4),
		Color3.fromRGB(24, 26, 30),
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(title, Enum.NormalId.Front, "OUTFITTING BAY", Color3.fromRGB(120, 230, 255))
	SiteKit.terminal(kit, at(cx + 26, 0.4, cz + 14))
	-- guide lines from the forecourt into the bay (neon at night only)
	for _, dx in { -14, 14 } do
		nightNeon(kit, "FloorLine", at(cx + dx, 0.12, front - 11), Vector3.new(0.6, 0.2, 20), "hubBlue")
	end
end

-- One of the two side bays, open to the forecourt: floor, lift, tool chests,
-- three strips of light and the bay's name on the back wall.
local function sideBay(kit: Kit, at: At, index: number, name: string)
	local G = YardConfig.garage
	local side = if index == 1 then -1 else 1
	local middle = side * G.side.along
	local inner, outer = H.bay.width / 2, G.width / 2
	local width = outer - inner
	local cx = side * (inner + outer) / 2
	put(
		kit,
		"GarageFloor",
		at(cx, 0.2, G.sideDepth / 2),
		Vector3.new(width - 1, 0.4, G.sideDepth - 2),
		G.floor,
		SMOOTH,
		{ collide = true, reflectance = 0.06, shadow = false }
	)
	put(
		kit,
		"GarageBack",
		at(cx, G.height / 2, (G.sideDepth + H.bay.back) / 2),
		Vector3.new(width, G.height, H.bay.back - G.sideDepth),
		G.inside,
		METAL,
		{ collide = true }
	)
	put(
		kit,
		"GarageSide",
		at(side * (outer - 0.75), G.height / 2, G.sideDepth / 2),
		Vector3.new(1.5, G.height, G.sideDepth),
		G.dark,
		METAL,
		{ collide = true }
	)
	-- the front beside the opening
	local half = G.side.opening / 2 + 0.6
	for _, edges in { { middle - half, cx - width / 2 }, { middle + half, cx + width / 2 } } do
		local size = math.abs(edges[2] - edges[1])
		put(
			kit,
			"GarageFront",
			at((edges[1] + edges[2]) / 2, G.band / 2, 1.05),
			Vector3.new(size, G.band, 1.9),
			G.wall,
			METAL,
			{ collide = true }
		)
	end
	put(
		kit,
		"GarageFront",
		at(middle, (G.side.high + G.band) / 2 + 0.3, 1.05),
		Vector3.new(half * 2, G.band - G.side.high - 0.6, 1.9),
		G.wall,
		METAL,
		{ collide = true }
	)
	for _, z in { 23, 45, 67 } do
		strip(kit, at(middle, G.side.high + 3, z), Vector3.new(28, 0.3, 0.6), G.light)
	end
	letters(kit, "BayName", at(middle, 11, G.sideDepth - 0.2), Vector3.new(34, 4.6, 0.4), G.dark, name)
	for chest = -2, 2 do
		put(
			kit,
			"ToolChest",
			at(middle + chest * 9, 2.9, G.sideDepth - 2),
			Vector3.new(7, 5, 3),
			if chest % 2 == 0 then Color3.fromRGB(150, 26, 28) else Color3.fromRGB(40, 42, 46),
			METAL,
			{ collide = true, shadow = false }
		)
	end
	for _, post in { -1, 1 } do
		put(
			kit,
			"LiftPost",
			at(middle + post * 7, 6.9, 52),
			Vector3.new(0.9, 12.8, 1.2),
			Color3.fromRGB(150, 26, 28),
			METAL,
			{ collide = true }
		)
	end
end

-- The garage. `at(0, 0, 0)` = the middle of its front, on the asphalt.
function Garage.build(kit: Kit, at: At, anchor: BasePart)
	local G = YardConfig.garage
	outfittingBay(kit, at, anchor)
	for index, name in G.side.names do
		sideBay(kit, at, index, name)
	end
	-- the ribbed band over the doors, the name, one roof over everything
	put(
		kit,
		"GarageBand",
		at(0, (G.band + G.height) / 2, 1.05),
		Vector3.new(G.width, G.height - G.band, 1.9),
		G.wall,
		METAL,
		{ collide = true }
	)
	put(
		kit,
		"GarageRoof",
		at(0, G.height + 0.75, H.bay.back / 2),
		Vector3.new(G.width + 3, 1.5, H.bay.back + 3),
		G.roof,
		METAL,
		{ collide = true }
	)
	-- lamps under the roof edge wash down the ribs at night
	for along = -100, 100, 50 do
		SiteKit.flood(kit, at(along, G.height + 1.2, -7).Position, at(along, 8, 0).Position)
	end
	letters(kit, "GarageName", at(0, 30.2, -0.55), Vector3.new(112, 6.4, 0.4), G.dark, G.text)
	-- posts protecting the corners of the front
	for _, x in { -122, -70, -36, 36, 70, 122 } do
		put(
			kit,
			"Bollard",
			at(x, 1.6, -6),
			Vector3.new(0.7, 3.2, 0.7),
			H.trim,
			METAL,
			{ collide = true, shadow = false }
		)
	end
end

-- Pose in the showroom: x along its front (local +X = away from the road),
-- z into the building.
local function showroomAt(at: At): At
	local S = YardConfig.showroom
	local length = S.modules * 25
	local front = at(S.front, 0, S.from + length / 2) * CFrame.Angles(0, -math.pi / 2, 0)
	return function(x: number, y: number, z: number): CFrame
		return front * CFrame.new(x, y, z)
	end
end

function Garage.showroom(kit: Kit, at: At)
	local S = YardConfig.showroom
	local length = S.modules * 25
	local inside = showroomAt(at)
	local middle = S.depth / 2
	put(
		kit,
		"ShowFloor",
		inside(0, 0.2, middle),
		Vector3.new(length, 0.4, S.depth),
		S.floor,
		SMOOTH,
		{ collide = true, reflectance = 0.1, shadow = false }
	)
	put(
		kit,
		"ShowBack",
		inside(0, S.height / 2, S.depth),
		Vector3.new(length, S.height, 1),
		S.wall,
		SMOOTH,
		{ collide = true }
	)
	for _, side in { -1, 1 } do
		put(
			kit,
			"ShowSide",
			inside(side * (length / 2 - 0.5), S.height / 2, middle),
			Vector3.new(1, S.height, S.depth),
			S.wall,
			SMOOTH,
			{ collide = true }
		)
	end
	put(
		kit,
		"ShowRoof",
		inside(0, S.height + 0.6, middle),
		Vector3.new(length + 2, 1.2, S.depth + 2),
		YardConfig.garage.roof,
		METAL,
		{ collide = true }
	)
	-- nobody drives through the glass (the panes themselves are client pieces)
	put(
		kit,
		"ShowGlass",
		inside(0, 7, 0.6),
		Vector3.new(length, 14, 0.4),
		S.wall,
		SMOOTH,
		{ collide = true, transparency = 1, shadow = false }
	)
	for index = -1, 1 do
		strip(kit, inside(index * 46, S.height - 0.6, middle), Vector3.new(0.6, 0.25, S.depth - 10), S.light)
	end
	letters(kit, "ShowName", inside(0, 14.6, -0.6), Vector3.new(46, 2.4, 0.3), YardConfig.garage.dark, S.text)
end

function Garage.carpark(kit: Kit, at: At)
	local P = YardConfig.carpark
	local length = P.modules * 25
	local height = P.levels * 12
	local middle = P.from + length / 2
	local body = P.depth - P.facade
	put(
		kit,
		"CarParkBody",
		at(P.front + P.facade + body / 2 + 0.1, height / 2, middle),
		Vector3.new(body, height, length),
		P.wall,
		Enum.Material.Concrete,
		{ collide = true }
	)
	put(
		kit,
		"CarParkRoof",
		at(P.front + P.depth / 2, height + 0.5, middle),
		Vector3.new(P.depth + 0.6, 1, length + 0.6),
		P.roof,
		Enum.Material.Concrete,
		{ collide = true }
	)
	-- the solid parapet of the ground floor
	put(
		kit,
		"CarParkParapet",
		at(P.front + 0.05, 1.8, middle),
		Vector3.new(0.5, 3.5, length),
		P.roof,
		Enum.Material.Concrete,
		{ collide = true }
	)
end

return Garage
