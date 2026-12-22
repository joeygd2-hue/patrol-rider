--!strict
--[[
	Structures — tunnel interiors and bridge detail for the Beltway (graphics
	note 14), called by Roads for each run of a tunnel / elevated road:

	  * tunnels: outer wall (concrete above a 6-stud CeramicTiles band), a 45°
	    chamfer in the upper outer corner, dark ceiling named `TunnelRoof`
	    (the client detects it to lift exposure), a roof block up to the
	    portal headwall (earth and portals: TunnelCover), and two
	    sodium lamp lines (chamfer + over the median) every 12 studs, every 6
	    in the 50-stud entrance zones; every 5th lamp (2nd in the ramps)
	    carries a PointLight and the tag TunnelLight for client culling;
	  * bridges: a fascia band under the outer deck edge, hammerhead caps on
	    river piers, and one landmark steel arch over the median of each river
	    crossing (hangers + two night up-lights tagged SignFlood).
]]

local AudioMix = require(script.Parent.Parent.Parent.Config.AudioMix)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan

export type Station = { s: number, light: boolean, ramp: boolean }

local C = WorldConfig.Colors
local T = WorldConfig.Tunnel
local BR = WorldConfig.Bridge
local HW = WorldConfig.Highway
local RIVER = WorldConfig.River

local Structures = {}

local function rightOf(a: Vector3, b: Vector3): Vector3
	local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
	if flat.Magnitude < 1e-6 then
		return Vector3.new(1, 0, 0)
	end
	return Vector3.new(-flat.Z, 0, flat.X).Unit
end

-- Lamp stations along a tunnel road of `roadLength` studs: every rampSpacing
-- inside the entrance zones at both ends, lampSpacing elsewhere; which ones
-- carry a PointLight. Pure.
function Structures.tunnelStations(roadLength: number): { Station }
	local stations: { Station } = {}
	local s = T.rampSpacing / 2
	local index, rampIndex = 0, 0
	while s < roadLength - 2 do
		local ramp = s < T.rampLength or s > roadLength - T.rampLength
		local light: boolean
		if ramp then
			rampIndex += 1
			light = rampIndex % T.rampLightEvery == 1
		else
			index += 1
			light = index % T.lightEvery == 1
		end
		table.insert(stations, { s = s, light = light, ramp = ramp })
		s += if ramp then T.rampSpacing else T.lampSpacing
	end
	return stations
end

-- Marks parts as an audio reverb zone for the client's Audio/Zones: tag
-- AudioMix.ZONE_TAG with the string attribute AudioMix.ZONE_ATTRIBUTE =
-- `preset` ("tunnel", "underpass", "garage"). Tunnel roofs, overpass decks
-- (Roads) and the hub's drive-in bay use it.
function Structures.reverbZone(parts: { BasePart }, preset: string)
	for _, part in parts do
		part:AddTag(AudioMix.ZONE_TAG)
		part:SetAttribute(AudioMix.ZONE_ATTRIBUTE, preset)
	end
end

-- One tunnel run a->b of a carriageway (`half` = half road width),
-- `travelled` = distance of `a` from the tunnel road's start, `stations` =
-- Structures.tunnelStations(road length).
function Structures.tunnelRun(
	kit: Kit,
	a: Vector3,
	b: Vector3,
	half: number,
	extend: number,
	travelled: number,
	stations: { Station }
)
	local width = half * 2
	kit:slab("Tunnels", a, b, 1.5, 24, {
		color = T.wallColor,
		material = Enum.Material.Concrete,
		collide = true,
		lateral = half + 0.75,
		raise = 22,
		extend = extend,
		name = "TunnelWall",
	})
	kit:slab("Tunnels", a, b, 0.2, T.tileHeight, {
		color = T.tileColor,
		material = Enum.Material.Metal,
		lateral = half - 0.1,
		raise = T.tileHeight,
		extend = extend,
		name = "TunnelTiles",
	})
	local roof = kit:slab("Tunnels", a, b, width + 3, 1.5, {
		color = T.ceilingColor,
		material = Enum.Material.Concrete,
		collide = true,
		lateral = 1.5,
		raise = 23.5,
		extend = extend,
		name = "TunnelRoof",
	})
	Structures.reverbZone(roof, "tunnel")
	-- inner wall: closes the tube towards the other carriageway, in front of
	-- the median barrier
	kit:slab("Tunnels", a, b, 1, 23, {
		color = T.tileColor,
		material = Enum.Material.Metal,
		collide = true,
		lateral = -half + HW.medianHalf - T.innerWall - 0.5,
		raise = 22,
		extend = extend,
		name = "TunnelInnerWall",
	})
	-- cars stop at the kerbs that the client puts in front of both walls
	-- (RoadKit), not a wheel's width inside them
	for _, lateral in
		{
			half - 0.2 - RoadKitConfig.tunnel.depth + 0.5,
			-half + HW.medianHalf - T.innerWall + RoadKitConfig.tunnel.depth - 0.5,
		}
	do
		kit:slab("Tunnels", a, b, 1, 21, {
			color = T.wallColor,
			material = Enum.Material.Concrete,
			collide = true,
			transparency = 1,
			lateral = lateral,
			raise = 20,
			extend = extend,
			name = "TunnelKerb",
		})
	end
	-- solid roof block over the bore up to the portal headwall's top: its end
	-- faces hide behind the headwalls and the Terrain earth (TunnelCover)
	-- covers it, so no slab floats over flat ground
	local hillTop = WorldConfig.TunnelCover.headwallHeight
	kit:slab("Tunnels", a, b, width + 6, hillTop - 23.5, {
		color = C.Rock,
		material = Enum.Material.Rock,
		collide = true,
		lateral = 3,
		raise = hillTop,
		extend = extend,
		shadow = true,
		name = "TunnelHill",
	})
	local delta = b - a
	local length = delta.Magnitude
	if length < 1e-6 then
		return
	end
	local direction = delta / length
	local right = rightOf(a, b)
	-- 45° chamfer across the upper outer corner: from the wall up to the roof
	local corner = (a + b) / 2 + right * (half - 1.4) + Vector3.new(0, 20.6, 0)
	kit:part("Tunnels", {
		size = Vector3.new(4.2, 0.8, length + extend * 2),
		cframe = CFrame.lookAt(corner, corner + delta) * CFrame.Angles(0, 0, math.rad(-45)),
		color = T.wallColor,
		material = Enum.Material.Concrete,
		name = "TunnelChamfer",
	})
	-- lamp lines: on the chamfer face and along the top of the inner wall; the
	-- real lights alternate between the two sides
	local lines = {
		{ lateral = half - 2.2, height = 19.9 },
		{ lateral = -half + HW.medianHalf - T.innerWall + 0.9, height = 21.2 },
	}
	local litCount = 0
	for _, station in stations do
		if station.light then
			litCount += 1
		end
		if station.s < travelled or station.s >= travelled + length then
			continue
		end
		local along = a + direction * (station.s - travelled)
		local lampLength = if station.ramp then T.rampLampLength else T.lampLength
		for lineIndex, line in lines do
			local p = along + right * line.lateral + Vector3.new(0, line.height, 0)
			local lamp = kit:part("TunnelLights", {
				size = Vector3.new(0.4, 0.3, lampLength),
				cframe = CFrame.lookAt(p, p + direction),
				color = T.lampColor,
				material = Enum.Material.Neon,
				name = "TunnelLamp",
			})
			if station.light and lineIndex == 1 + litCount % 2 then
				local light = Instance.new("PointLight")
				light.Range = T.lightRange
				light.Brightness = T.lightBrightness
				light.Color = T.lightColor
				light.Shadows = false
				light.Enabled = false -- the client enables the nearest few
				-- hangs off the wall, toward the road
				local hook = Instance.new("Attachment")
				hook.Name = "LightHook"
				hook.Position = Vector3.new(if lineIndex == 1 then -T.lightOff.X else T.lightOff.X, T.lightOff.Y, 0)
				hook.Parent = lamp
				light.Parent = hook
				lamp:AddTag(WorldConfig.Tags.TunnelLight)
			end
		end
	end
end

-- Long ribs up both walls of the tunnel run a->b (client decor).
function Structures.tunnelRibs(
	a: Vector3,
	b: Vector3,
	half: number,
	extend: number,
	emit: (string, CFrame, Vector3, number) -> ()
)
	local delta = b - a
	if delta.Magnitude < 1e-6 then
		return
	end
	local right = rightOf(a, b)
	local depth, height = T.ribSize.X, T.ribSize.Y
	local size = Vector3.new(depth, height, delta.Magnitude + extend * 2)
	local faces = { half - 0.2 - depth / 2, -half + HW.medianHalf - T.innerWall + depth / 2 }
	local y = T.ribEvery
	while y < T.tileHeight do
		for _, lateral in faces do
			local at = (a + b) / 2 + right * lateral + Vector3.new(0, y, 0)
			emit("TunnelRib", CFrame.lookAt(at, at + delta), size, 1)
		end
		y += T.ribEvery
	end
end

-- Fascia band under the outer edge of an elevated run's deck.
function Structures.fascia(kit: Kit, a: Vector3, b: Vector3, half: number, extend: number)
	kit:slab("Bridges", a, b, 0.6, BR.fasciaHeight + 1, {
		color = BR.fasciaColor,
		material = Enum.Material.Concrete,
		lateral = half + 0.3,
		raise = 1,
		extend = extend,
		name = "Fascia",
	})
end

-- Hammerhead cap on top of a river pier (`top` = underside of the deck),
-- its long side across the road.
function Structures.pierCap(kit: Kit, p: Vector3, top: number, direction: Vector3)
	local size = BR.capSize
	local at = Vector3.new(p.X, top - size.Y / 2, p.Z)
	local flat = Vector3.new(direction.X, 0, direction.Z)
	local look = if flat.Magnitude > 1e-6 then flat.Unit else Vector3.new(0, 0, -1)
	kit:part("Bridges", {
		size = Vector3.new(size.X, size.Y, size.Z),
		cframe = CFrame.lookAt(at, at + look),
		color = C.Concrete,
		material = Enum.Material.Concrete,
		collide = true,
		shadow = true,
		name = "PierCap",
	})
end

-- One landmark arch over the loop centre line at each river crossing: a
-- parabolic rib of `archSegments` slabs springing from the deck at the river
-- banks, vertical hangers, two up-lights. Returns a job per crossing.
function Structures.landmarkJobs(kit: Kit, plan: Plan): { () -> () }
	local jobs: { () -> () } = {}
	-- centre-line points of elevated Beltway roads over the river, grouped by crossing (north / south)
	local crossings: { [number]: { Vector3 } } = {}
	for _, road in plan.roads do
		if road.class ~= "Highway" or not road.elevated then
			continue
		end
		local half = road.width / 2
		for index = 2, #road.points do
			local p, q = road.points[index - 1], road.points[index]
			local mid = (p + q) / 2
			if math.abs(mid.X - RIVER.x) <= RIVER.halfWidth + 10 then
				local centre = mid - rightOf(p, q) * half
				local key = if centre.Z < 0 then 1 else 2
				crossings[key] = crossings[key] or {}
				table.insert(crossings[key], centre)
			end
		end
	end
	for key, points in crossings do
		table.insert(jobs, function()
			local west, east = points[1], points[1]
			for _, p in points do
				if p.X < west.X then
					west = p
				end
				if p.X > east.X then
					east = p
				end
			end
			local span = east - west
			if span.Magnitude < 60 then
				return
			end
			local color = BR.archColors[key] or BR.archColors[1]
			local segments = BR.archSegments
			local function archPoint(t: number): Vector3
				local base = west + span * t
				return base + Vector3.new(0, BR.archHeight * 4 * t * (1 - t), 0)
			end
			local rib: { BasePart } = {}
			for index = 1, segments do
				local p0, p1 = archPoint((index - 1) / segments), archPoint(index / segments)
				local mid = (p0 + p1) / 2
				table.insert(
					rib,
					kit:part("Bridges", {
						size = Vector3.new(2, 2.6, (p1 - p0).Magnitude + 0.6),
						cframe = CFrame.lookAt(mid, p1),
						color = color,
						material = Enum.Material.Metal,
						shadow = true,
						name = "ArchRib",
					})
				)
			end
			local length = span.Magnitude
			local s = BR.hangerEvery
			while s < length - BR.hangerEvery / 2 do
				local t = s / length
				local top = archPoint(t)
				local base = west + span * t
				local height = top.Y - base.Y - 4
				if height > 3 then
					kit:part("Bridges", {
						size = Vector3.new(0.35, height, 0.35),
						cframe = CFrame.new(base.X, base.Y + 3 + height / 2, base.Z),
						color = color,
						material = Enum.Material.Metal,
						name = "ArchHanger",
					})
				end
				s += BR.hangerEvery
			end
			for _, foot in { west, east } do
				local at = foot + Vector3.new(0, 3.4, 0)
				local fixture = kit:part("Bridges", {
					size = Vector3.new(1, 0.6, 1),
					cframe = CFrame.lookAt(at, at + span),
					color = C.LampHousing,
					material = Enum.Material.Metal,
					name = "ArchUplight",
				})
				local light = Instance.new("SpotLight")
				light.Face = Enum.NormalId.Top
				light.Angle = 40
				light.Range = 60
				light.Brightness = 2
				light.Color = Color3.fromRGB(235, 240, 255)
				light.Shadows = false
				light.Enabled = false
				light.Parent = fixture
				fixture:AddTag(WorldConfig.Tags.SignFlood)
			end
		end)
	end
	return jobs
end

return Structures
