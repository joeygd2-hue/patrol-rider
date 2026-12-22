--!strict
--[[
	Hub — Meridian Highway Patrol headquarters (target 9; owner recordings 1
	and 2). Two blocks face each other across Meridian Avenue just south of
	Exit 1; the car deploys in the northbound lanes between them, facing the
	gateway arch and the on-ramp:

	  HQ (west):     headquarters building (lit glass lobby, facade window
	                 grid on the upper floors, blue crown band with the
	                 department sign, entrance canopy with floods, roof helipad
	                 and beacon), a closed fleet hall (the working bay is in
	                 the motor pool yard, World/Build/Garage), a forecourt with
	                 parking bays, flagpoles, tall thin LED lot lights, a
	                 driveway from the avenue, and the gateway arch over the
	                 avenue.
	  HQFleet (east): painted fleet lot, the showcase turntable (neon rim,
	                 floods, "FEATURED UNIT" board), the best-times board, the
	                 fleet carport, lot lights, the second GarageTerminal and a
	                 driveway.

	Props are left to client dressing: Attachments tagged
	`WorldConfig.Hub.slotTag` with attribute Slot = "ParkedCar" | "Turntable"
	| "BayCar" | "Leaderboard" | "Kiosk" | "Board" (see Hub.slots). Nothing
	here glows by day: outdoor neon uses the CatsEye
	night looks (WorldConfig.NightLooks hub*), floods are SignFlood
	SpotLights, lot lamps follow the StreetLight lens contract (culled).
]]

local Facades = require(script.Parent.Facades)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local SiteKit = require(script.Parent.SiteKit)
local GameConfig = require(script.Parent.Parent.Parent.Config.GameConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block

local C = WorldConfig.Colors
local H = WorldConfig.Hub
local ROAD_Y = WorldConfig.RoadY

local put, nightNeon, slot, flood = SiteKit.put, SiteKit.nightNeon, SiteKit.slot, SiteKit.flood

local Hub = {}

-- Slot kinds the client dressing may fill (attachment attribute "Slot").
Hub.slots = { "ParkedCar", "Turntable", "BayCar", "Leaderboard", "Kiosk", "Board" }

local function frameOf(block: Block): CFrame
	return CFrame.new(block.center.X, ROAD_Y, block.center.Z) * CFrame.Angles(0, block.rotation, 0)
end

-- Tall thin LED lot light: pole, short arm, housing and a StreetLight lens
-- (culled with the street lights, lit at dusk).
local function lotLight(kit: Kit, foot: Vector3, toward: Vector3)
	local height = 30
	put(
		kit,
		"LotLightPole",
		CFrame.new(foot + Vector3.new(0, height / 2, 0)),
		Vector3.new(0.6, height, 0.6),
		C.Metal,
		Enum.Material.Metal,
		{ collide = true, category = "StreetLights" }
	)
	local tip = foot + toward * 4 + Vector3.new(0, height, 0)
	local mid = (foot + Vector3.new(0, height, 0) + tip) / 2
	put(
		kit,
		"LotLightArm",
		CFrame.lookAt(mid, tip),
		Vector3.new(0.4, 0.4, 4),
		C.Metal,
		Enum.Material.Metal,
		{ category = "StreetLights" }
	)
	put(
		kit,
		"LampHousing",
		CFrame.lookAt(tip, tip + toward),
		Vector3.new(2.2, 0.5, 4),
		C.LampHousing,
		Enum.Material.Metal,
		{ category = "StreetLights", shadow = false }
	)
	local lensAt = tip - Vector3.new(0, 0.4, 0)
	local head = put(
		kit,
		"LampHead",
		CFrame.lookAt(lensAt, lensAt + toward),
		Vector3.new(2, 0.3, 3.6),
		C.LampOff,
		Enum.Material.SmoothPlastic,
		{ category = "StreetLights", shadow = false }
	)
	local look = WorldConfig.Lights.kinds.led
	local light = Instance.new("SpotLight")
	light.Face = Enum.NormalId.Bottom
	light.Angle = look.angle
	light.Range = look.range
	light.Brightness = look.brightness
	light.Color = look.light
	light.Shadows = false
	light.Enabled = false
	light.Parent = head
	head:SetAttribute("Lamp", "led")
	head:SetAttribute("RoadY", ROAD_Y)
	head:AddTag(GameConfig.Tags.StreetLight)
end

-- A flat ring (neon rim around a disc) lying on the ground at `centre`.
local function ring(kit: Kit, centre: CFrame, outer: number, inner: number, look: string?, discColor: Color3)
	local flat = CFrame.Angles(0, 0, math.pi / 2) -- cylinder axis (X) up
	local rim: BasePart
	if look then
		rim = nightNeon(
			kit,
			"NeonRing",
			centre * CFrame.new(0, 0.1, 0) * flat,
			Vector3.new(0.2, outer * 2, outer * 2),
			look
		)
	else
		rim = put(
			kit,
			"NeonRing",
			centre * CFrame.new(0, 0.1, 0) * flat,
			Vector3.new(0.2, outer * 2, outer * 2),
			Color3.fromRGB(60, 220, 255),
			Enum.Material.Neon,
			{ shadow = false }
		)
	end
	local rimPart = rim :: Part
	rimPart.Shape = Enum.PartType.Cylinder
	put(
		kit,
		"RingDisc",
		centre * CFrame.new(0, 0.12, 0) * flat,
		Vector3.new(0.22, inner * 2, inner * 2),
		discColor,
		Enum.Material.SmoothPlastic,
		{ shadow = false, reflectance = 0.08, shape = Enum.PartType.Cylinder }
	)
end

-- Driveway across the avenue sidewalk at world z `z`, `width` wide, from
-- the road edge (x `roadEdge`, rising toward -side) into the lot.
local function driveway(kit: Kit, z: number, width: number, side: number)
	local roadEdge = H.avenueX + side * 30
	local walkTop = ROAD_Y + 0.7 -- sidewalk top (Roads.cityRoad: top raised 0.7 above the road)
	local rise = walkTop - ROAD_Y + 0.1
	local outward = Vector3.new(side, 0, 0)
	local up = roadEdge - side * 2 -- ramp centre: 2 studs inside the road edge
	put(
		kit,
		"Driveway",
		CFrame.lookAt(Vector3.new(up, ROAD_Y + rise / 2, z), Vector3.new(up, ROAD_Y + rise / 2, z) - outward),
		Vector3.new(width, rise, 4),
		C.Concrete,
		Enum.Material.Concrete,
		{ className = "WedgePart", collide = true, shadow = false }
	)
	local walk = roadEdge + side * 5
	put(
		kit,
		"Driveway",
		CFrame.new(walk, walkTop + 0.1 - 0.15, z),
		Vector3.new(10, 0.3, width),
		C.Concrete,
		Enum.Material.Concrete,
		{ collide = true, shadow = false }
	)
	local down = roadEdge + side * 13
	put(
		kit,
		"Driveway",
		CFrame.lookAt(Vector3.new(down, ROAD_Y + rise / 2, z), Vector3.new(down, ROAD_Y + rise / 2, z) + outward),
		Vector3.new(width, rise, 6),
		C.Concrete,
		Enum.Material.Concrete,
		{ className = "WedgePart", collide = true, shadow = false }
	)
end

-- Paved apron whose top is at road height; returns it (dressing anchor).
local function apron(kit: Kit, base: CFrame, size: Vector3): BasePart
	local a = put(
		kit,
		"Apron",
		base * CFrame.new(0, -0.6, 0),
		Vector3.new(size.X, 1.2, size.Z),
		C.Asphalt,
		Enum.Material.Asphalt,
		{ collide = true, shadow = false }
	)
	a:AddTag(WorldConfig.Tags.RoadSurface)
	return a
end

local function paint(kit: Kit, cframe: CFrame, size: Vector3)
	local line = put(
		kit,
		"BayLine",
		cframe,
		size,
		C.Marking,
		Enum.Material.SmoothPlastic,
		{ category = "Markings", shadow = false }
	)
	line:AddTag(WorldConfig.Tags.RoadMarking)
end

-- The fleet hall north of the headquarters: a closed store with three roll
-- doors (the working bay is at the motor pool yard, World/Build/Garage).
local function fleetHall(kit: Kit, at: (number, number, number) -> CFrame)
	local F = H.fleetHall
	local cz = (F.front + F.back) / 2
	put(
		kit,
		"FleetHall",
		at(F.x, F.height / 2, cz),
		Vector3.new(F.width, F.height, F.back - F.front),
		F.wall,
		Enum.Material.Metal,
		{ collide = true }
	)
	put(
		kit,
		"FleetHallRoof",
		at(F.x, F.height + 0.75, cz),
		Vector3.new(F.width + 4, 1.5, F.back - F.front + 4),
		H.trim,
		Enum.Material.Metal,
		{ collide = true }
	)
	for index = -1, 1 do
		put(
			kit,
			"FleetHallDoor",
			at(F.x + index * 40, 8, F.front - 0.2),
			Vector3.new(30, 16, 0.6),
			H.trim,
			Enum.Material.DiamondPlate
		)
	end
	local sign = put(
		kit,
		"FleetHallSign",
		at(F.x, 22, F.front - 0.2),
		Vector3.new(48, 6, 0.6),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(sign, Enum.NormalId.Front, "FLEET STORE", Color3.new(1, 1, 1))
end

-- Headquarters building (west block, middle and south): returns the
-- canopy's centre for the character spawn.
local function headquarters(kit: Kit, at: (number, number, number) -> CFrame, block: Block): CFrame
	local x0, x1 = -80, 230
	local width, cx = x1 - x0, (x0 + x1) / 2
	local front, back = -50, 150
	local lobby, top = 16, 54
	local glassLine = front - 12
	local depth = back - front
	put(
		kit,
		"Headquarters",
		at(cx, lobby / 2, (front + back) / 2),
		Vector3.new(width, lobby, depth),
		H.wall,
		Enum.Material.Concrete,
		{ collide = true }
	)
	local upperDepth = back - glassLine
	put(
		kit,
		"Headquarters",
		at(cx, (lobby + top) / 2, (glassLine + back) / 2),
		Vector3.new(width, top - lobby, upperDepth),
		H.wall,
		Enum.Material.Concrete,
		{ collide = true }
	)
	-- upper floors: facade window grid on the front and both ends
	local rng = Rng.new(block.id * 977 + 13)
	Facades.addFaces(kit, at(cx, 0, (glassLine + back) / 2), width, upperDepth, lobby, top, {
		style = "ribbon",
		look = "facadeWhite",
		frame = H.wall,
		rng = rng,
		category = "Sites",
		faces = { 1, 2, 4 },
	})
	-- lobby: glass front, lit back wall, ceiling strips, desk
	put(
		kit,
		"LobbyGlass",
		at(cx, lobby / 2, glassLine + 0.4),
		Vector3.new(width - 4, lobby - 0.4, 0.4),
		H.glassColor,
		Enum.Material.Glass,
		{ transparency = H.glassTransparency, reflectance = 0.15, shadow = false }
	)
	for index = 0, 9 do
		put(
			kit,
			"Mullion",
			at(x0 + 2 + index * (width - 4) / 9, lobby / 2, glassLine + 0.4),
			Vector3.new(0.6, lobby, 0.8),
			H.trim,
			Enum.Material.Metal,
			{ shadow = false }
		)
	end
	nightNeon(kit, "LobbyWall", at(cx, lobby / 2, front - 0.2), Vector3.new(width - 8, lobby - 2, 0.3), "hubWhite")
	for index = 1, 3 do
		nightNeon(
			kit,
			"LobbyCeiling",
			at(cx, lobby - 0.3, front - index * 3),
			Vector3.new(width - 10, 0.3, 0.6),
			"hubWhite"
		)
	end
	put(
		kit,
		"ReceptionDesk",
		at(cx, 2, front - 5),
		Vector3.new(24, 4, 3),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ collide = true }
	)
	-- crown band with the department sign and a badge
	put(
		kit,
		"CrownBand",
		at(cx, top + 1.5, (glassLine + back) / 2),
		Vector3.new(width + 2, 3, upperDepth + 2),
		H.blue,
		Enum.Material.Metal,
		{ collide = true }
	)
	local sign = put(
		kit,
		"HeadquartersSign",
		at(cx + 10, top + 8, glassLine + 2),
		Vector3.new(190, 11, 1),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(sign, Enum.NormalId.Front, string.upper(GameConfig.Department), Color3.new(1, 1, 1))
	put(
		kit,
		"Badge",
		at(x0 + 24, top + 8, glassLine + 1.6) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(10, 10, 1.2),
		Color3.fromRGB(214, 178, 74),
		Enum.Material.Metal,
		{ shadow = false }
	)
	put(
		kit,
		"Badge",
		at(x0 + 24, top + 8, glassLine + 1.0) * CFrame.Angles(0, 0, math.pi / 4),
		Vector3.new(6.5, 6.5, 1.2),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	-- entrance canopy with floods (the character spawns under it)
	local canopyFront = glassLine - 30
	local ccx = cx
	put(
		kit,
		"Canopy",
		at(ccx, 15, (glassLine + canopyFront) / 2),
		Vector3.new(90, 1.2, 30),
		H.trim,
		Enum.Material.Metal,
		{ collide = true }
	)
	nightNeon(kit, "CanopyEdge", at(ccx, 15, canopyFront - 0.3), Vector3.new(90, 1.2, 0.4), "hubBlue")
	for _, side in { -1, 1 } do
		put(
			kit,
			"CanopyColumn",
			at(ccx + side * 42, 7.2, canopyFront + 2),
			Vector3.new(1.4, 14.4, 1.4),
			H.trim,
			Enum.Material.Metal,
			{ collide = true }
		)
		local at0 = at(ccx + side * 20, 14, (glassLine + canopyFront) / 2)
		flood(kit, at0.Position, (at0 * CFrame.new(0, -14, 0)).Position)
	end
	-- roof helipad with edge lights, an antenna and its beacon
	local pad = at(cx + 70, top + 3, (glassLine + back) / 2 + 20)
	local flat = CFrame.Angles(0, 0, math.pi / 2)
	put(
		kit,
		"Helipad",
		pad * CFrame.new(0, 0.3, 0) * flat,
		Vector3.new(0.6, 54, 54),
		Color3.fromRGB(52, 56, 62),
		Enum.Material.Concrete,
		{ collide = true, shape = Enum.PartType.Cylinder }
	)
	put(
		kit,
		"HelipadRing",
		pad * CFrame.new(0, 0.62, 0) * flat,
		Vector3.new(0.1, 46, 46),
		Color3.fromRGB(230, 230, 230),
		Enum.Material.SmoothPlastic,
		{ shape = Enum.PartType.Cylinder, shadow = false }
	)
	put(
		kit,
		"Helipad",
		pad * CFrame.new(0, 0.66, 0) * flat,
		Vector3.new(0.1, 43, 43),
		Color3.fromRGB(52, 56, 62),
		Enum.Material.Concrete,
		{ shape = Enum.PartType.Cylinder, shadow = false }
	)
	local mark = put(
		kit,
		"HelipadMark",
		pad * CFrame.new(0, 0.75, 0),
		Vector3.new(16, 0.1, 20),
		Color3.fromRGB(52, 56, 62),
		Enum.Material.Concrete,
		{ shadow = false }
	)
	kit:text(mark, Enum.NormalId.Top, "H", Color3.fromRGB(240, 240, 240))
	for index = 0, 7 do
		local angle = index * math.pi / 4
		nightNeon(
			kit,
			"HelipadLight",
			pad * CFrame.new(math.cos(angle) * 26, 1, math.sin(angle) * 26),
			Vector3.new(0.8, 0.6, 0.8),
			"signGreen"
		)
	end
	put(kit, "Antenna", at(x0 + 30, top + 3 + 18, back - 30), Vector3.new(0.8, 36, 0.8), C.Metal, Enum.Material.Metal)
	local beacon = put(
		kit,
		"Beacon",
		at(x0 + 30, top + 3 + 36.6, back - 30),
		Vector3.new(1.2, 1.2, 1.2),
		WorldConfig.Windows.beaconOff,
		Enum.Material.SmoothPlastic,
		{ shape = Enum.PartType.Ball, shadow = false }
	)
	beacon:AddTag(WorldConfig.Tags.Beacon)
	return at(ccx, 0, (glassLine + canopyFront) / 2)
end

-- West block: headquarters, fleet hall, forecourt, gateway arch.
function Hub.buildMain(kit: Kit, block: Block)
	local base = frameOf(block)
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local sx, sz = block.size.X, block.size.Z
	local anchor = apron(kit, base, Vector3.new(sx, 0, sz))
	fleetHall(kit, at)
	headquarters(kit, at, block)
	-- forecourt parking: one row of bays along the front of the building
	local bayWidth, bayDepth = 12, 22
	local rowZ = -sz / 2 + 14 + bayDepth / 2
	for index = 0, 22 do
		local x = -62 + index * bayWidth
		if x > 0 and x < 150 then
			continue -- the entrance walk stays clear
		end
		paint(kit, at(x, 0.04, rowZ), Vector3.new(0.5, 0.2, bayDepth))
		if index < 22 and (x + bayWidth <= 0 or x >= 150) then
			slot(anchor, "ParkedCar", "ParkedCar", at(x + bayWidth / 2, 0.2, rowZ) * CFrame.Angles(0, math.pi, 0))
		end
	end
	-- flagpoles beside the entrance walk
	local flagColors = { H.blue, Color3.fromRGB(232, 232, 228), Color3.fromRGB(214, 178, 74) }
	for index, color in flagColors do
		local x = 20 + index * 30
		put(
			kit,
			"Flagpole",
			at(x, 20, -sz / 2 + 12),
			Vector3.new(0.8, 40, 0.8),
			C.Metal,
			Enum.Material.Metal,
			{ collide = true }
		)
		put(
			kit,
			"Flag",
			at(x + 6, 36, -sz / 2 + 12),
			Vector3.new(11, 7, 0.3),
			color,
			Enum.Material.Fabric,
			{ shadow = false }
		)
	end
	-- tall thin LED lot lights
	for _, x in { -60, 20, 150, 220 } do
		lotLight(kit, at(x, 0, -sz / 2 + 4).Position, (at(0, 0, 1).Position - at(0, 0, 0).Position))
	end
	slot(anchor, "Kiosk", "Kiosk", at(-30, 0.2, -sz / 2 + 40))
	slot(anchor, "Board", "Board", at(200, 0.2, -sz / 2 + 40))
	-- driveway from the avenue to the fleet hall
	local bayDoor = at(-165, 0, 0).Position
	driveway(kit, bayDoor.Z, 60, -1)
	Hub.gateway(kit)
end

-- Gateway arch over Meridian Avenue at the hub's north end.
function Hub.gateway(kit: Kit)
	local z = H.gatewayZ
	local clear = H.gatewayClearance
	local beamY = ROAD_Y + clear + 3
	for _, side in { -1, 1 } do
		local x = H.avenueX + side * 46
		put(
			kit,
			"GatewayPylon",
			CFrame.new(x, ROAD_Y + (clear + 8) / 2, z),
			Vector3.new(6, clear + 8, 6),
			H.wall,
			Enum.Material.Concrete,
			{ collide = true }
		)
		nightNeon(
			kit,
			"GatewayStrip",
			CFrame.new(x - side * 3.1, ROAD_Y + (clear + 8) / 2, z),
			Vector3.new(0.3, clear + 4, 1.2),
			"hubBlue"
		)
	end
	put(
		kit,
		"GatewayBeam",
		CFrame.new(H.avenueX, beamY, z),
		Vector3.new(98, 6, 5),
		H.blue,
		Enum.Material.Metal,
		{ collide = false, shadow = true }
	)
	nightNeon(kit, "GatewayStrip", CFrame.new(H.avenueX, beamY - 3.1, z), Vector3.new(96, 0.3, 1.2), "hubBlue")
	-- south face (toward the deployed car): where the road goes; north face: who you are
	local south = put(
		kit,
		"GatewaySign",
		CFrame.lookAt(Vector3.new(H.avenueX, beamY, z + 2.7), Vector3.new(H.avenueX, beamY, z + 10)),
		Vector3.new(70, 4.4, 0.4),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(south, Enum.NormalId.Front, "BELTWAY  EXIT 1  >", Color3.new(1, 1, 1))
	local north = put(
		kit,
		"GatewaySign",
		CFrame.lookAt(Vector3.new(H.avenueX, beamY, z - 2.7), Vector3.new(H.avenueX, beamY, z - 10)),
		Vector3.new(70, 4.4, 0.4),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(north, Enum.NormalId.Front, string.upper(GameConfig.Department), Color3.new(1, 1, 1))
end

-- East block: fleet lot, showcase turntable, best-times board, carport.
function Hub.buildFleet(kit: Kit, block: Block)
	local base = frameOf(block)
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end
	local sx, sz = block.size.X, block.size.Z
	local anchor = apron(kit, base, Vector3.new(sx, 0, sz))
	-- showcase turntable near the avenue, toward the exit (local +X = north)
	local spot = at(120, 0, -sz / 2 + 55)
	put(
		kit,
		"TurntablePlinth",
		spot * CFrame.new(0, 0.6, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(1.2, 44, 44),
		Color3.fromRGB(28, 30, 34),
		Enum.Material.SmoothPlastic,
		{ collide = true, shape = Enum.PartType.Cylinder, reflectance = 0.1 }
	)
	ring(kit, spot * CFrame.new(0, 1.1, 0), 21, 19, "hubBlue", Color3.fromRGB(36, 38, 44))
	local disc = put(
		kit,
		"Turntable",
		spot * CFrame.new(0, 1.35, 0) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.2, 36, 36),
		Color3.fromRGB(44, 46, 52),
		Enum.Material.DiamondPlate,
		{ shape = Enum.PartType.Cylinder, shadow = false }
	)
	disc:AddTag("HubTurntable")
	slot(anchor, "Turntable", "Turntable", spot * CFrame.new(0, 1.5, 0) * CFrame.Angles(0, math.rad(-35), 0))
	local board = put(
		kit,
		"FeaturedBoard",
		spot * CFrame.new(0, 13, 26),
		Vector3.new(30, 5, 0.8),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(board, Enum.NormalId.Front, "FEATURED UNIT", Color3.new(1, 1, 1))
	for _, side in { -1, 1 } do
		put(
			kit,
			"BoardLeg",
			spot * CFrame.new(side * 13, 5.5, 26.6),
			Vector3.new(0.8, 11, 0.8),
			H.trim,
			Enum.Material.Metal,
			{ collide = true }
		)
		flood(kit, (spot * CFrame.new(side * 26, 1.5, -22)).Position, (spot * CFrame.new(0, 3, 0)).Position)
	end
	-- best-times board facing the avenue, turned toward the deploy lanes (south)
	local boardAt = at(10, 0, -sz / 2 + 30) * CFrame.Angles(0, 0.5, 0)
	put(
		kit,
		"LeaderboardFrame",
		boardAt * CFrame.new(0, 24, 0),
		Vector3.new(46, 24, 1.6),
		Color3.fromRGB(24, 26, 30),
		Enum.Material.Metal,
		{ collide = true }
	)
	local title = put(
		kit,
		"LeaderboardTitle",
		boardAt * CFrame.new(0, 33.5, -0.9),
		Vector3.new(44, 4, 0.2),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(title, Enum.NormalId.Front, "BEST PATROL TIMES", Color3.new(1, 1, 1))
	local screen = put(
		kit,
		"LeaderboardScreen",
		boardAt * CFrame.new(0, 22, -0.9),
		Vector3.new(44, 18, 0.2),
		Color3.fromRGB(14, 16, 20),
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	slot(screen, "Leaderboard", "Leaderboard", screen.CFrame * CFrame.new(0, 0, -0.1))
	nightNeon(kit, "LeaderboardTrim", boardAt * CFrame.new(0, 12.2, -0.9), Vector3.new(46, 0.4, 0.3), "hubBlue")
	for _, side in { -1, 1 } do
		put(
			kit,
			"BoardLeg",
			boardAt * CFrame.new(side * 18, 6, 0),
			Vector3.new(1.2, 12, 1.2),
			H.trim,
			Enum.Material.Metal,
			{ collide = true }
		)
	end
	SiteKit.terminal(kit, at(150, 0, -sz / 2 + 22))
	-- painted fleet bays: two rows back to back, the back row under a carport
	local bayWidth, bayDepth = 12, 22
	local rowA, rowB = 4 + bayDepth / 2, 4 + bayDepth * 1.5
	for index = 0, 24 do
		local x = -220 + index * bayWidth
		paint(kit, at(x, 0.04, rowA), Vector3.new(0.5, 0.2, bayDepth))
		paint(kit, at(x, 0.04, rowB), Vector3.new(0.5, 0.2, bayDepth))
		if index < 24 then
			slot(anchor, "ParkedCar", "ParkedCar", at(x + bayWidth / 2, 0.2, rowA))
			slot(anchor, "ParkedCar", "ParkedCar", at(x + bayWidth / 2, 0.2, rowB) * CFrame.Angles(0, math.pi, 0))
		end
	end
	paint(kit, at(-220 + 12 * bayWidth, 0.04, 4 + bayDepth), Vector3.new(24 * bayWidth, 0.2, 0.5))
	local carportZ = rowB + 2
	put(
		kit,
		"Carport",
		at(-76, 14, carportZ),
		Vector3.new(300, 1, 28),
		Color3.fromRGB(40, 48, 62),
		Enum.Material.Glass,
		{ collide = true, reflectance = 0.2 }
	)
	nightNeon(kit, "CarportEdge", at(-76, 14, carportZ - 14.2), Vector3.new(300, 1, 0.4), "hubWhite")
	for index = 0, 5 do
		put(
			kit,
			"CarportColumn",
			at(-220 + index * 57.6, 7, carportZ + 12),
			Vector3.new(1.2, 14, 1.2),
			H.trim,
			Enum.Material.Metal,
			{ collide = true }
		)
	end
	local fleetSign = put(
		kit,
		"FleetSign",
		at(-76, 17, carportZ - 13),
		Vector3.new(40, 5, 0.5),
		H.blue,
		Enum.Material.SmoothPlastic,
		{ shadow = false }
	)
	kit:text(fleetSign, Enum.NormalId.Front, "MHP FLEET", Color3.new(1, 1, 1))
	-- tall thin LED lot lights along the avenue side and the back
	local inward = at(0, 0, 1).Position - at(0, 0, 0).Position
	for _, x in { -200, -110, -20, 70, 200 } do
		lotLight(kit, at(x, 0, -sz / 2 + 4).Position, inward)
	end
	slot(anchor, "Kiosk", "Kiosk", at(200, 0.2, -sz / 2 + 22))
	slot(anchor, "Board", "Board", at(-150, 0.2, -sz / 2 + 30))
	local mid = at(0, 0, 0).Position
	driveway(kit, mid.Z - 60, 40, 1)
end

return Hub
