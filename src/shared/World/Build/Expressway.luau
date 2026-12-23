--!strict
--[[
	Expressway — server geometry of the road network (World/Map/Layout): the
	decks under the wheels, outer walls, median, piers, the covered stretches
	with their portals, the suspension bridge, land and sea. Paint, lamps'
	housings, rails, cladding, signs and the skyline are the client's
	(Build/Decor, World/Dressing) or World/Props.

		Expressway.jobs(kit)   -- closures for WorldBuilder, at most
		                          BootBudget.roadJobLength studs of road each

	A deck's top runs exactly through the road's points: whoever drives there
	feels its joints, so slabs reach past a joint only as far as the bend needs
	(RoadMath.jointReach).
]]

local Decks = require(script.Parent.Parent.Map.Decks)
local Kit = require(script.Parent.Kit)
local Land = require(script.Parent.Parent.Map.Land)
local Layout = require(script.Parent.Parent.Map.Layout)
local NoiseWalls = require(script.Parent.Parent.Map.NoiseWalls)
local Noses = require(script.Parent.Parent.Map.Noses)
local RoadMath = require(script.Parent.RoadMath)
local SiteKit = require(script.Parent.SiteKit)
local AudioMix = require(script.Parent.Parent.Parent.Config.AudioMix)
local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Road = Layout.Road
type Run = RoadMath.Run
type Job = () -> ...any

local C = WorldConfig.Colors
local X = WorldConfig.Expressway
local T = WorldConfig.Tunnel
local F = WorldConfig.Furniture
local ASPHALT, CONCRETE, METAL = Enum.Material.Asphalt, Enum.Material.Concrete, Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local SURFACE = WorldConfig.Tags.RoadSurface
local JOB = WorldConfig.BootBudget.roadJobLength
local KERB = RoadKitConfig.tunnel.depth
local TOWER = RoadKitConfig.tower

local Expressway = {}

local function runsOf(points: { Vector3 }): { Run }
	local runs: { Run } = {}
	for index = 2, #points do
		if (points[index] - points[index - 1]).Magnitude > 0.05 then
			table.insert(runs, { a = points[index - 1], b = points[index] })
		end
	end
	return runs
end

-- A run whose road lies low stands on a solid bank down to the ground.
local function depthOf(run: Run, deck: number): number
	local top = math.max(run.a.Y, run.b.Y)
	return if top < X.elevatedFrom then top + 1 else deck
end

-- Calls fn(run, reach) for every run, cut into jobs of about JOB studs.
-- `closed` = the points come back to where they began.
local function each(
	jobs: { Job },
	points: { Vector3 },
	half: number,
	limit: number,
	closed: boolean,
	fn: (Run, number) -> ()
)
	local runs = runsOf(points)
	local first, last = runs[1], runs[#runs]
	local reach = RoadMath.jointReach(
		runs,
		half,
		limit,
		if closed then last.b - last.a else first.b - first.a,
		if closed then first.b - first.a else last.b - last.a
	)
	local index = 1
	while index <= #runs do
		local from, length = index, 0
		while index <= #runs and length < JOB do
			length += (runs[index].b - runs[index].a).Magnitude
			index += 1
		end
		local to = index - 1
		table.insert(jobs, function()
			for k = from, to do
				fn(runs[k], reach[k])
			end
		end)
	end
end

local function tag(parts: { BasePart }, name: string)
	for _, part in parts do
		part:AddTag(name)
	end
end

local function deck(kit: Kit, run: Run, width: number, lateral: number, extend: number, sink: number)
	local depth = depthOf(run, X.girder)
	tag(
		kit:slab("Roads", run.a, run.b, width, depth, {
			color = C.Asphalt,
			material = ASPHALT,
			collide = true,
			lateral = lateral,
			raise = -sink,
			extend = extend,
			shadow = true,
			name = "Deck",
		}),
		SURFACE
	)
end

-- Stretches of a road by width: { from, to }.
local function widths(road: Road): { { number } }
	if road.zone <= 0 then
		return { { 0, road.length } }
	end
	return { { 0, road.zone }, { road.zone, road.length - road.zone }, { road.length - road.zone, road.length } }
end

local function deckJobs(kit: Kit, jobs: { Job })
	for _, road in Layout.list do
		for _, part in widths(road) do
			local half = Layout.half(road, (part[1] + part[2]) / 2)
			local points = Layout.line(road, part[1], part[2], 0)
			each(jobs, points, half, half * 0.12 + 1, road.closed, function(run: Run, reach: number)
				deck(kit, run, half * 2, 0, reach, 0)
			end)
		end
	end
	for _, strip in Layout.strips do
		local width = strip.left + strip.right
		local lateral = (strip.right - strip.left) / 2
		each(jobs, strip.points, width / 2, width * 0.12, false, function(run: Run, reach: number)
			-- a hair lower: where it overlaps the road, the road's top shows
			deck(kit, run, width, lateral, reach, 0.02)
		end)
	end
end

local function wallJobs(kit: Kit, jobs: { Job })
	for _, wall in Layout.walls do
		local side = if wall.side < 0 then -1 else 1 -- away from the road
		each(jobs, wall.points, X.wallThick, 0.6, false, function(run: Run, reach: number)
			kit:slab("Walls", run.a, run.b, X.wallThick, X.wall + depthOf(run, X.girder), {
				color = X.wallColor,
				material = CONCRETE,
				collide = true,
				lateral = side * X.wallThick / 2,
				raise = X.wall - 0.06, -- under the modelled wall's top
				extend = reach,
				shadow = true,
				name = "OuterWall",
			})
		end)
	end
end

-- Noise walls as they show far away: the louvred part and the leaning top,
-- with the clear band open between them.
local function noiseJobs(kit: Kit, jobs: { Job })
	local N = RoadKitConfig.noise
	for _, wall in NoiseWalls.list() do
		local way = wall.way
		local points = Layout.line(wall.road, wall.from, wall.to, way * (Layout.half(wall.road, wall.from) + N.out))
		each(jobs, points, 0.2, 0.1, false, function(run: Run, reach: number)
			local a, b = run.a, run.b
			kit:slab("NoiseWalls", a, b, 0.2, N.low, {
				color = N.color,
				material = Enum.Material.Metal,
				collide = true,
				lateral = way * 0.05,
				raise = N.foot + N.low,
				extend = reach,
				shadow = true,
				name = "NoisePanel",
			})
			local middle = (a + b) / 2
			-- +X away from the road
			local at = CFrame.lookAt(middle, middle + (b - a) * way) * CFrame.new(N.top.out, N.foot + N.top.up, 0)
			kit:part("NoiseWalls", {
				size = Vector3.new(0.16, N.top.length, (b - a).Magnitude + reach * 2),
				cframe = at * CFrame.Angles(0, 0, -N.top.lean),
				color = N.color,
				material = Enum.Material.Metal,
				collide = false,
				shadow = false,
				name = "NoiseTop",
			})
		end)
	end
end

-- Crash barrels where a road splits: what stops a car there (the clients
-- draw them).
local function noseJob(kit: Kit)
	for _, nose in Noses.list() do
		kit:part("Barriers", {
			size = Vector3.new(5.6, 5, 9),
			cframe = CFrame.lookAt(nose.at, nose.at + nose.direction) * CFrame.new(0, 2.5, 2),
			color = X.wallColor,
			material = CONCRETE,
			collide = true,
			transparency = 1,
			name = "RampNose",
		})
	end
end

-- Tunnel stretches of a road; on a ring the last and the first may be one.
function Expressway.tunnels(road: Road): { { number } }
	local list: { { number } } = {}
	for _, tunnel in road.tunnels do
		table.insert(list, { tunnel[1], tunnel[2] })
	end
	local first, last = list[1], list[#list]
	if road.closed and #list > 1 and first[1] < 30 and last[2] > road.length - 30 then
		table.remove(list, 1)
		last[2] = road.length + first[2]
	end
	return list
end

local function medianJobs(kit: Kit, jobs: { Job })
	for _, road in Layout.list do
		local points = Layout.line(road, 0, road.length, 0)
		each(jobs, points, F.barrierStemHalf, 0.4, road.closed, function(run: Run, reach: number)
			kit:slab("Barriers", run.a, run.b, F.barrierStemHalf * 2, F.barrierHeight + 0.5, {
				color = X.wallColor,
				material = CONCRETE,
				collide = true,
				raise = F.barrierHeight,
				extend = reach,
				shadow = true,
				name = "BarrierStem",
			})
		end)
	end
end

local function portal(kit: Kit, at: CFrame, half: number, name: string)
	-- `at`: on the road at the mouth, looking out of the tunnel. The blocks
	-- stand inside the modelled mouth (RoadKit), whose front is a little nearer.
	local top, high = X.tunnelHeight, 26.8
	local back = 2.5 - RoadKitConfig.portal.out
	local function block(kind: string, x: number, y: number, size: Vector3, z: number?)
		kit:part("Tunnels", {
			size = size,
			cframe = at * CFrame.new(x, y, z or 0),
			color = X.portalColor,
			material = CONCRETE,
			collide = true,
			shadow = true,
			name = kind,
		})
	end
	block("PortalHead", 0, (top + high) / 2, Vector3.new(half * 2 + 25, high - top, 4.4), back)
	for _, side in { -1, 1 } do
		block("PortalSide", side * (half + 6.75), (top - 9) / 2, Vector3.new(11.5, top + 9, 4.4), back)
	end
	local plate = kit:part("Tunnels", {
		size = Vector3.new(55.6, 3.9, 0.1),
		cframe = at * CFrame.new(0, RoadKitConfig.portal.board, -RoadKitConfig.portal.out - 0.36),
		color = RoadKitConfig.portal.boardColor,
		material = SMOOTH,
		name = "TunnelName",
	})
	kit:text(plate, Enum.NormalId.Front, string.upper(name), Color3.new(1, 1, 1))
end

local function tunnelJobs(kit: Kit, jobs: { Job })
	for _, road in Layout.list do
		for index, span in Expressway.tunnels(road) do
			local half = Layout.half(road, span[1])
			local points = Layout.line(road, span[1], span[2], 0)
			local top = X.tunnelHeight
			local function slab(
				run: Run,
				name: string,
				width: number,
				height: number,
				raise: number,
				more: any
			): { BasePart }
				return kit:slab("Tunnels", run.a, run.b, width, height, {
					color = more.color,
					material = more.material or CONCRETE,
					collide = true,
					lateral = more.lateral or 0,
					raise = raise,
					extend = more.extend,
					shadow = more.shadow,
					transparency = more.transparency,
					name = name,
				})
			end
			each(jobs, points, half, half * 0.12 + 1, false, function(run: Run, reach: number)
				local low = math.max(run.a.Y, run.b.Y) + 1
				local lid = top + 0.5 -- above the modelled ceiling
				for _, side in { -1, 1 } do
					-- lined face in front of the road's own low wall
					slab(run, "TunnelWall", 2, lid + low, lid, {
						color = T.tileColor,
						material = METAL,
						lateral = side * (half + 0.7),
						extend = reach,
					})
				end
				slab(run, "TunnelInnerWall", 1.6, lid + 1, lid, { color = T.tileColor, material = METAL, extend = 0.3 })
				-- the modelled cladding stands in front of both walls: cars stop at its kerb
				for _, side in { -1, 1 } do
					for _, lateral in { half - 0.3 - KERB / 2, 0.8 + KERB / 2 } do
						slab(run, "TunnelKerb", KERB, 6, 5, {
							color = T.tileColor,
							lateral = side * lateral,
							extend = reach,
							transparency = 1,
						})
					end
				end
				local roof = slab(run, "TunnelRoof", half * 2 + 5, 1.5, lid + 1.5, {
					color = T.ceilingColor,
					extend = reach,
				})
				for _, part in roof do
					part:AddTag(AudioMix.ZONE_TAG)
					part:SetAttribute(AudioMix.ZONE_ATTRIBUTE, "tunnel")
				end
				slab(run, "TunnelCover", half * 2 + 9, 7, lid + 8.4, {
					color = C.Grass,
					material = Enum.Material.Grass,
					extend = reach,
					shadow = true,
				})
				slab(run, "TunnelFlank", 3, lid + 6 + low, lid + 6, {
					color = X.portalColor,
					lateral = half + 3.3,
					extend = reach,
				})
				slab(run, "TunnelFlank", 3, lid + 6 + low, lid + 6, {
					color = X.portalColor,
					lateral = -half - 3.3,
					extend = reach,
				})
			end)
			table.insert(jobs, function()
				local name = X.tunnelNames[road.name][index]
				local a, inward = Layout.at(road, span[1], 0)
				local b, outward = Layout.at(road, span[2], 0)
				portal(kit, CFrame.lookAt(a, a - inward), half, name)
				portal(kit, CFrame.lookAt(b, b + outward), half, name)
			end)
			-- lamps that light: one a tube every `lightEvery` studs, left and
			-- right in turn; the client adds the dashes of the lamp lines
			local count = math.floor((span[2] - span[1]) / X.tunnelLight)
			for first = 1, count, 20 do
				table.insert(jobs, function()
					for k = first, math.min(count, first + 19) do
						local s = span[1] + (k - 0.5) * X.tunnelLight
						for _, way in { -1, 1 } do
							local outer = k % 2 == 0
							local lateral = if outer then half - 1.06 else 1.56
							local p, direction = Layout.at(road, s, way * lateral)
							p += Vector3.new(0, X.tunnelLamp, 0)
							local lamp = kit:part("TunnelLights", {
								size = Vector3.new(0.4, 0.3, T.lampLength),
								cframe = CFrame.lookAt(p, p + direction),
								color = T.lampColor,
								material = Enum.Material.Neon,
								transparency = 1, -- the light alone: the clients draw the lamp lines
								name = "TunnelLamp",
							})
							local light = Instance.new("PointLight")
							light.Range = T.lightRange
							light.Brightness = T.lightBrightness
							light.Color = T.lightColor
							light.Shadows = false
							light.Enabled = false -- the client enables the nearest few
							local hook = Instance.new("Attachment")
							hook.Name = "LightHook"
							local toRoad = way * (if outer then -1 else 1)
							hook.Position = Vector3.new(toRoad * T.lightOff.X, T.lightOff.Y, 0)
							hook.Parent = lamp
							light.Parent = hook
							lamp:AddTag(WorldConfig.Tags.TunnelLight)
						end
					end
				end)
			end
		end
	end
end

export type Pier = { foot: Vector3, direction: Vector3, half: number }

-- Where piers stand: { foot = middle of the deck above, half = half its width }.
-- None under the bridge's hung deck, none on a road below. Pure.
function Expressway.piers(): { Pier }
	local list: { Pier } = {}
	local hung = X.bridge
	local function try(at: (s: number) -> (Vector3, Vector3, number, boolean), length: number)
		local count = math.floor(length / X.pierSpacing)
		for index = 1, count do
			local middle = (index - 0.5) * length / count
			for _, shift in { 0, 20, -20, 40, -40 } do
				local p, direction, half, free = at(middle + shift)
				if not free or p.Y < X.elevatedFrom then
					break
				elseif not Decks.near(p.X, p.Z, X.pier / 2 + 3, p.Y) then
					table.insert(list, { foot = p, direction = direction, half = half })
					break
				end
			end
		end
	end
	for _, road in Layout.list do
		try(function(s: number): (Vector3, Vector3, number, boolean)
			local p, direction = Layout.at(road, s, 0)
			local free = not Layout.inTunnel(road, s)
			if road.name == hung.road and s > hung.anchors[1] and s < hung.anchors[2] then
				free = false
			end
			return p, direction, Layout.half(road, s), free
		end, road.length)
	end
	for _, strip in Layout.strips do
		if strip.kind ~= "ramp" then
			continue
		end
		local stations: { number } = { 0 }
		for index = 2, #strip.points do
			stations[index] = stations[index - 1] + (strip.points[index] - strip.points[index - 1]).Magnitude
		end
		try(function(s: number): (Vector3, Vector3, number, boolean)
			local index = 1
			while index < #stations - 1 and stations[index + 1] < s do
				index += 1
			end
			local a, b = strip.points[index], strip.points[index + 1]
			local p = a:Lerp(b, math.clamp((s - stations[index]) / (stations[index + 1] - stations[index]), 0, 1))
			return p + RoadMath.rightOf(a, b) * (strip.right - strip.left) / 2,
				(b - a).Unit,
				(strip.left + strip.right) / 2,
				true
		end, stations[#stations])
	end
	return list
end

-- Sizes of a pier: its head (under the girder), across and along the road,
-- and its one column. The modelled pieces are stretched to them.
function Expressway.pierLook(pier: Pier): { width: number, height: number, deep: number, shaft: number }
	local wide = pier.half > 20
	return {
		width = pier.half * 1.7,
		height = RoadKitConfig.pier.height * (if wide then 1.6 else 1),
		deep = 9,
		shaft = if wide then 14.4 else 9,
	}
end

local function pierJobs(kit: Kit, jobs: { Job })
	local piers: { Pier }? = nil
	local function all(): { Pier }
		local found = piers or Expressway.piers()
		piers = found
		return found
	end
	-- (the list is made by the first job, not while the boot frame plans)
	local BATCHES = 24
	for batch = 1, BATCHES do
		table.insert(jobs, function()
			local list = all()
			for index = batch, #list, BATCHES do
				local pier = list[index]
				local p = pier.foot
				local top = p.Y - X.girder + 0.5
				local bottom = if Land.water(p.X, p.Z) then X.seaY - 6 else -1
				local flat = Vector3.new(pier.direction.X, 0, pier.direction.Z).Unit
				local look = Expressway.pierLook(pier)
				local cap = look.height * 0.3 -- the straight part of the modelled head
				kit:part("Piers", {
					size = Vector3.new(look.width - 0.4, cap, look.deep - 0.4),
					cframe = CFrame.lookAt(
						Vector3.new(p.X, top - cap / 2, p.Z),
						Vector3.new(p.X, top - cap / 2, p.Z) + flat
					),
					color = X.pierColor,
					material = CONCRETE,
					collide = true,
					shadow = true,
					name = "PierCap",
				})
				local height = top - cap - bottom
				if height > 1 then
					local middle = Vector3.new(p.X, bottom + height / 2, p.Z)
					kit:part("Piers", {
						size = Vector3.new(look.shaft - 0.4, height, look.deep - 0.4),
						cframe = CFrame.lookAt(middle, middle + flat),
						color = X.pierColor,
						material = CONCRETE,
						collide = true,
						shadow = true,
						name = "PierShaft",
					})
				end
			end
		end)
	end
end

export type Tower = { at: CFrame, stretch: Vector3 }

-- The bridge's towers: level frames on the road's middle, and how far the
-- modelled tower is stretched to fit. Pure.
function Expressway.towers(): { Tower }
	local B = X.bridge
	local road = Layout.roads[B.road]
	local list: { Tower } = {}
	for _, s in B.towers do
		local p, direction = Layout.at(road, s, 0)
		local lateral = Layout.half(road, s) + 5 + B.leg.X / 2
		table.insert(list, {
			at = CFrame.lookAt(p, p + Vector3.new(direction.X, 0, direction.Z)),
			stretch = Vector3.new(lateral / TOWER.leg, (B.top - p.Y) / TOWER.top, 1),
		})
	end
	return list
end

-- The suspension bridge: towers, main cables, hangers, anchorages. A model
-- that never streams out: it is seen from half the map.
local function bridgeJob(kit: Kit)
	local B = X.bridge
	local road = Layout.roads[B.road]
	local half = Layout.half(road, B.towers[1]) + 5
	local model = Instance.new("Model")
	model.Name = "HarborBridge"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local function part(name: string, size: Vector3, cframe: CFrame, color: Color3, collide: boolean?)
		return kit:part("Bridge", {
			size = size,
			cframe = cframe,
			color = color,
			material = METAL,
			collide = collide,
			shadow = true,
			name = name,
			parent = model,
		})
	end
	local function rod(name: string, a: Vector3, b: Vector3, thick: number)
		part(
			name,
			Vector3.new(thick, thick, (b - a).Magnitude + thick * 0.5),
			CFrame.lookAt((a + b) / 2, b),
			B.cableColor
		)
	end
	-- towers
	local function level(s: number): CFrame
		local p, direction = Layout.at(road, s, 0)
		return CFrame.lookAt(p, p + Vector3.new(direction.X, 0, direction.Z))
	end
	for _, s in B.towers do
		local at = level(s)
		local y = at.Position.Y
		local bottom = X.seaY - 8
		for _, side in { -1, 1 } do
			local height = B.top - bottom
			part(
				"BridgeTower",
				Vector3.new(B.leg.X, height, B.leg.Z),
				at * CFrame.new(side * (half + B.leg.X / 2), bottom + height / 2 - y, 0),
				B.color,
				true
			)
			local beacon = part(
				"BridgeBeacon",
				Vector3.new(2, 2, 2),
				at * CFrame.new(side * (half + B.leg.X / 2), B.top + 1 - y, 0),
				WorldConfig.Windows.beaconOff
			)
			beacon.Material = SMOOTH
			beacon:AddTag(WorldConfig.Tags.Beacon)
		end
		local stretch = (B.top - y) / TOWER.top
		for index, beam in TOWER.beams do
			part(
				"BridgeBeam",
				Vector3.new(half * 2 + 2, TOWER.beamHeights[index] * stretch, 8),
				at * CFrame.new(0, beam * stretch, 0),
				B.color,
				true
			)
		end
	end
	-- main cables: a parabola between the towers, straight to the anchorages
	local function cable(s: number): number
		local a, b = B.towers[1], B.towers[2]
		if s >= a and s <= b then
			local x = (s - (a + b) / 2) / ((b - a) / 2)
			local low = (Layout.at(road, (a + b) / 2, 0)).Y + B.sag
			return low + (B.top - low) * x * x
		end
		local anchor = if s < a then B.anchors[1] else B.anchors[2]
		local tower = if s < a then a else b
		local foot = (Layout.at(road, anchor, 0)).Y + 4
		return foot + (B.top - foot) * math.clamp((s - anchor) / (tower - anchor), 0, 1)
	end
	local stops: { number } = {}
	for index = 0, 4 do
		table.insert(stops, B.anchors[1] + (B.towers[1] - B.anchors[1]) * index / 4)
	end
	for index = 1, 26 do
		table.insert(stops, B.towers[1] + (B.towers[2] - B.towers[1]) * index / 26)
	end
	for index = 1, 4 do
		table.insert(stops, B.towers[2] + (B.anchors[2] - B.towers[2]) * index / 4)
	end
	local lateral = half + B.leg.X / 2
	for _, side in { -1, 1 } do
		local previous: Vector3? = nil
		for _, s in stops do
			local p = (Layout.at(road, s, side * lateral))
			local point = Vector3.new(p.X, cable(s), p.Z)
			if previous then
				rod("BridgeCable", previous, point, 2.2)
			end
			previous = point
		end
		local count = math.floor((B.anchors[2] - B.anchors[1]) / B.hangers)
		for index = 1, count - 1 do
			local s = B.anchors[1] + index * B.hangers
			local p = (Layout.at(road, s, side * lateral))
			local top = cable(s)
			if top - p.Y > 6 and math.abs(s - B.towers[1]) > 20 and math.abs(s - B.towers[2]) > 20 then
				rod("BridgeHanger", Vector3.new(p.X, p.Y - 3, p.Z), Vector3.new(p.X, top, p.Z), 0.5)
			end
		end
	end
	-- the stiffening girder under the hung deck, wide enough for the hangers
	for _, run in runsOf(Layout.line(road, B.anchors[1], B.anchors[2], 0)) do
		for _, piece in
			kit:slab("Bridge", run.a, run.b, lateral * 2 + 2, 7, {
				color = B.color,
				material = METAL,
				raise = -X.girder + 0.4,
				extend = 0.6,
				shadow = true,
				name = "BridgeGirder",
			})
		do
			piece.Parent = model
		end
	end
	-- anchorages: the cables end in blocks beside the deck, which stand under it
	for _, s in B.anchors do
		local at = level(s)
		local y = at.Position.Y
		part(
			"BridgeAnchorage",
			Vector3.new(lateral * 2 + 24, y - 6, 96),
			at * CFrame.new(0, -y / 2 - 4, 0),
			X.pierColor,
			true
		).Material =
			CONCRETE
		for _, side in { -1, 1 } do
			part(
				"BridgeAnchorage",
				Vector3.new(12, 14, 60),
				at * CFrame.new(side * (lateral + 5), -1, 0),
				X.pierColor,
				true
			).Material =
				CONCRETE
		end
	end
	-- lit from below at night
	for _, s in B.towers do
		local at = level(s)
		for _, side in { -1, 1 } do
			local x = side * (half - 3)
			SiteKit.flood(
				kit,
				(at * CFrame.new(x, -4, -30)).Position,
				(at * CFrame.new(side * lateral, 90, 0)).Position
			)
		end
	end
	model.Parent = kit.root
end

-- Land and sea: persistent, or the horizon would open up.
local function groundJobs(kit: Kit, jobs: { Job })
	local model: Model? = nil
	local tiles = Land.tiles()
	for first = 1, #tiles, 150 do
		table.insert(jobs, function()
			local parent = model
			if not parent then
				local made = Instance.new("Model")
				made.Name = "Ground"
				made.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
				made.Parent = kit.root
				model = made
				parent = made
			end
			for index = first, math.min(#tiles, first + 149) do
				local tile = tiles[index]
				local top = if tile.water then X.seaY else 0
				local part = kit:part("Ground", {
					size = Vector3.new(tile.x1 - tile.x0, 8, tile.z1 - tile.z0),
					cframe = CFrame.new((tile.x0 + tile.x1) / 2, top - 4, (tile.z0 + tile.z1) / 2),
					color = if tile.water then X.seaColor else X.groundColor,
					material = if tile.water then SMOOTH else CONCRETE,
					collide = true,
					reflectance = if tile.water then X.seaReflectance else nil,
					name = if tile.water then "Sea" else "GroundTile",
					parent = parent,
				})
				if not tile.water then
					part:AddTag(WorldConfig.Tags.Ground)
				end
			end
		end)
	end
end

-- The block the start lot stands on.
local function podium(kit: Kit)
	local lot = Layout.lot
	local top = lot.centre.Y - 1.1
	local middle = Vector3.new(lot.centre.X, top / 2 - 0.5, lot.centre.Z)
	kit:part("Roads", {
		size = Vector3.new(lot.length, top + 1, lot.depth),
		cframe = CFrame.lookAt(middle, middle + lot.right),
		color = X.pierColor,
		material = CONCRETE,
		collide = true,
		shadow = true,
		name = "LotPodium",
	})
end

function Expressway.jobs(kit: Kit): { Job }
	local jobs: { Job } = {}
	groundJobs(kit, jobs)
	table.insert(jobs, function()
		podium(kit)
	end)
	deckJobs(kit, jobs)
	wallJobs(kit, jobs)
	medianJobs(kit, jobs)
	noiseJobs(kit, jobs)
	table.insert(jobs, function()
		noseJob(kit)
	end)
	tunnelJobs(kit, jobs)
	pierJobs(kit, jobs)
	table.insert(jobs, function()
		bridgeJob(kit)
	end)
	return jobs
end

return Expressway
