--!strict
--[[
	TunnelCover — earth over each Beltway tunnel and a built face at each
	portal (first-run problem 6: "a slab floating over flat ground", "a plain
	rectangle portal").

	  * Terrain (when a Terrain is given): along every run of a tunnel road a
	    cap over the bore (to `capHeight` above the road), a full-height side
	    mass `sideWidth` beyond the outer wall and a slope falling to the
	    ground over `slopeRun`; at each portal the cap steps down to the
	    headwall and earth wedges run out along the approach behind the wing
	    wall. Any fill whose box would come within `clearance` of a lane that
	    is not in the tunnel is dropped (Studio: look for gaps there).
	  * Parts: per carriageway portal a concrete headwall over the bore, an
	    outer pilaster, half a centre pier on the median line, a proud coping,
	    a name plate (SurfaceGui, the tunnel's name) and a flared wing wall.

	`TunnelCover.layout(plan)` is pure (specs check coverage and clearance);
	`TunnelCover.jobs` builds it.
]]

local Geometry = require(script.Parent.Parent.Plan.Geometry)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan
type Road = PlanTypes.Road
export type Job = () -> ()

local TC = WorldConfig.TunnelCover
local HW = WorldConfig.Highway
local UP = Vector3.new(0, 1, 0)

export type Fill = { shape: "Block" | "Wedge", cframe: CFrame, size: Vector3, name: string, material: Enum.Material }
export type Portal = {
	point: Vector3, -- road centre line at the portal
	outward: Vector3, -- unit, out of the tunnel along the road
	right: Vector3, -- unit, toward the carriageway's outer wall
	half: number,
	name: string,
	roadId: number,
}
export type Layout = {
	fills: { Fill },
	dropped: number,
	portals: { Portal },
	runs: { { a: Vector3, b: Vector3, half: number } },
}

local TunnelCover = {}

local function rightOf(direction: Vector3): Vector3
	return Vector3.new(-direction.Z, 0, direction.X).Unit
end

-- Straight-ish runs of a polyline: a new run starts when a point strays more
-- than 3 studs from the chord or the run passes 400 studs.
local function runsOf(points: { Vector3 }): { { a: Vector3, b: Vector3 } }
	local runs: { { a: Vector3, b: Vector3 } } = {}
	local start = 1
	while start < #points do
		local finish = start + 1
		while finish < #points do
			local a, c = points[start], points[finish + 1]
			local chord = Vector3.new(c.X - a.X, 0, c.Z - a.Z)
			if chord.Magnitude > 400 then
				break
			end
			local ok = true
			local dir = chord.Unit
			for index = start + 1, finish do
				local p = points[index] - a
				local flat = Vector3.new(p.X, 0, p.Z)
				if (flat - dir * flat:Dot(dir)).Magnitude > 3 then
					ok = false
					break
				end
			end
			if not ok then
				break
			end
			finish += 1
		end
		table.insert(runs, { a = points[start], b = points[finish] })
		start = finish
	end
	return runs
end

-- The configured tunnel nearest to a road (by the loop centre line).
local function tunnelName(road: Road, path: any): string
	local mid = road.points[math.max(1, math.floor(#road.points / 2))]
	local best, bestDistance = "Tunnel", math.huge
	for _, tunnel in HW.tunnels do
		local x, z = Geometry.pathAt(path, (tunnel.s0 + tunnel.s1) / 2)
		local distance = (Vector3.new(x, mid.Y, z) - mid).Magnitude
		if distance < bestDistance then
			best, bestDistance = tunnel.name, distance
		end
	end
	return best
end

-- A fill frame: centre on the run at `along` (0..1 of a->b, or studs past
-- an end when `past` is given), `lateral` to the right, `y` height.
local function at(a: Vector3, direction: Vector3, right: Vector3, along: number, lateral: number, y: number): Vector3
	return Vector3.new(a.X, 0, a.Z) + direction * along + right * lateral + Vector3.new(0, y, 0)
end

-- Every fill and portal for `plan`. Pure.
function TunnelCover.layout(plan: Plan): Layout
	local layout: Layout = { fills = {}, dropped = 0, portals = {}, runs = {} }
	local path = Geometry.roundedRectangle(HW.halfX, HW.halfZ, HW.cornerRadius)
	local candidates: { Fill } = {}
	local tunnelLanes: { [number]: boolean } = {}
	local cap, side, slope = TC.capHeight, TC.sideWidth, TC.slopeRun
	local function add(shape: "Block" | "Wedge", cframe: CFrame, size: Vector3, name: string, material: Enum.Material?)
		table.insert(candidates, {
			shape = shape,
			cframe = cframe,
			size = size,
			name = name,
			material = material or TC.material,
		})
	end
	for _, road in plan.roads do
		if not road.tunnel or #road.points < 2 then
			continue
		end
		for _, laneId in road.laneIds do
			tunnelLanes[laneId] = true
		end
		local half = road.width / 2
		local name = tunnelName(road, path)
		local runs = runsOf(road.points)
		for index, run in runs do
			local a, b = run.a, run.b
			local flat = Vector3.new(b.X - a.X, 0, b.Z - a.Z)
			local length = flat.Magnitude
			if length < 1 then
				continue
			end
			table.insert(layout.runs, { a = a, b = b, half = half })
			local direction = flat / length
			local right = rightOf(direction)
			local roadY = (a.Y + b.Y) / 2
			local reach = half + side + slope
			-- overlap neighbouring runs on the outside of bends; never past a portal
			local grow = reach * 0.12
			local s0 = if index == 1 then 0 else -grow
			local s1 = if index == #runs then length else length + grow
			local firstPortal, lastPortal = index == 1, index == #runs
			local capInset0 = if firstPortal then 30 else 0
			local capInset1 = if lastPortal then 30 else 0
			local function frame(along: number, lateral: number, y: number, facing: Vector3): CFrame
				local centre = at(a, direction, right, along, lateral, y)
				return CFrame.lookAt(centre, centre + facing)
			end
			local low, mid = roadY + 26, roadY + TC.headwallHeight
			local top = roadY + cap
			-- lower cap band over the whole bore (headwall height)
			add(
				"Block",
				frame((s0 + s1) / 2, (side - 0) / 2, (low + mid) / 2, direction),
				Vector3.new(half * 2 + side, mid - low, s1 - s0),
				"CapLow"
			)
			-- upper cap, stepped back from the portals by a slope
			local u0, u1 = s0 + capInset0, s1 - capInset1
			add(
				"Block",
				frame((u0 + u1) / 2, side / 2, (mid + top) / 2, direction),
				Vector3.new(half * 2 + side, top - mid, u1 - u0),
				"CapHigh"
			)
			if firstPortal then
				-- rises into the tunnel: high face toward +direction
				add(
					"Wedge",
					frame(capInset0 / 2, side / 2, (mid + top) / 2, -direction),
					Vector3.new(half * 2 + side, top - mid, capInset0),
					"CapSlope"
				)
			end
			if lastPortal then
				add(
					"Wedge",
					frame(length - capInset1 / 2, side / 2, (mid + top) / 2, direction),
					Vector3.new(half * 2 + side, top - mid, capInset1),
					"CapSlope"
				)
			end
			-- full-height side mass beyond the outer wall, then the slope
			-- (4 studs clear of the wall's inside face: voxels round outward)
			add(
				"Block",
				frame((s0 + s1) / 2, half + 4 + (side - 4) / 2, (top - 4) / 2, direction),
				Vector3.new(side - 4, top + 4, s1 - s0),
				"SideMass"
			)
			add(
				"Wedge",
				frame((s0 + s1) / 2, half + side + slope / 2, (top - 4) / 2, right),
				Vector3.new(s1 - s0, top + 4, slope),
				"SideSlope"
			)
		end
		-- portals at both ends of the road
		local first, last = runs[1], runs[#runs]
		local startDir = Vector3.new(first.b.X - first.a.X, 0, first.b.Z - first.a.Z).Unit
		local endDir = Vector3.new(last.b.X - last.a.X, 0, last.b.Z - last.a.Z).Unit
		for _, portal in
			{
				{ point = first.a, outward = -startDir, right = rightOf(startDir) },
				{ point = last.b, outward = endDir, right = rightOf(endDir) },
			}
		do
			table.insert(layout.portals, {
				point = portal.point,
				outward = portal.outward,
				right = portal.right,
				half = half,
				name = name,
				roadId = road.id,
			})
			-- approach earth on the outer side, falling away from the portal
			local p, o, r = portal.point, portal.outward, portal.right
			local roadY = p.Y
			local top = roadY + cap
			local function wedge(lateral0: number, lateral1: number, height: number, run: number, label: string)
				local centre = Vector3.new(p.X, 0, p.Z)
					+ o * (run / 2)
					+ r * ((lateral0 + lateral1) / 2)
					+ UP * ((height - 4) / 2)
				add(
					"Wedge",
					CFrame.lookAt(centre, centre + o),
					Vector3.new(lateral1 - lateral0, height + 4, run),
					label
				)
			end
			wedge(half + 40, half + side, top, TC.portalRun, "PortalEarth")
			wedge(half + side, half + side + slope * 0.6, top * 0.55, TC.portalRun * 0.8, "PortalEarth")
			-- earth behind the wing wall
			local w = (o * math.cos(TC.wingAngle) + r * math.sin(TC.wingAngle)).Unit
			local wr = rightOf(w)
			if wr:Dot(r) < 0 then
				wr = -wr
			end
			local wingFoot = Vector3.new(p.X, 0, p.Z) + r * (half + 6)
			local centre = wingFoot + w * (TC.wingLength / 2) + wr * 17 + UP * ((roadY + TC.headwallHeight - 4) / 2)
			add(
				"Wedge",
				CFrame.lookAt(centre, centre + w),
				Vector3.new(30, roadY + TC.headwallHeight + 4, TC.wingLength),
				"WingEarth"
			)
		end
	end

	-- drop fills that come near a lane outside the tunnels (spatial hash)
	local CELL = 64
	local cells: { [number]: { Vector3 } } = {}
	-- only lanes near a tunnel matter: boxes around each run, grown by `near`
	local near = TC.portalRun + TC.sideWidth + TC.slopeRun + 200
	local boxes: { { number } } = {}
	for _, run in layout.runs do
		table.insert(boxes, {
			math.min(run.a.X, run.b.X) - near,
			math.max(run.a.X, run.b.X) + near,
			math.min(run.a.Z, run.b.Z) - near,
			math.max(run.a.Z, run.b.Z) + near,
		})
	end
	local function nearTunnel(p: Vector3): boolean
		for _, box in boxes do
			if p.X >= box[1] and p.X <= box[2] and p.Z >= box[3] and p.Z <= box[4] then
				return true
			end
		end
		return false
	end
	for _, lane in plan.lanes do
		if tunnelLanes[lane.id] then
			continue
		end
		for index = 2, #lane.points do
			local a, b = lane.points[index - 1], lane.points[index]
			-- skip segments whose box misses every tunnel box
			local hit = false
			for _, box in boxes do
				if
					math.max(a.X, b.X) >= box[1]
					and math.min(a.X, b.X) <= box[2]
					and math.max(a.Z, b.Z) >= box[3]
					and math.min(a.Z, b.Z) <= box[4]
				then
					hit = true
					break
				end
			end
			if not hit then
				continue
			end
			local steps = math.max(1, math.ceil((b - a).Magnitude / 8))
			for step = 0, steps do
				local p = a + (b - a) * (step / steps)
				if nearTunnel(p) then
					local key = math.floor(p.X / CELL) * 100000 + math.floor(p.Z / CELL)
					cells[key] = cells[key] or {}
					table.insert(cells[key], p)
				end
			end
		end
	end
	for _, fill in candidates do
		local half = fill.size / 2 + Vector3.new(TC.clearance, TC.clearance, TC.clearance)
		local centre = fill.cframe.Position
		local reach = Vector3.new(half.X, 0, half.Z).Magnitude
		local blocked = false
		for cx = math.floor((centre.X - reach) / CELL), math.floor((centre.X + reach) / CELL) do
			for cz = math.floor((centre.Z - reach) / CELL), math.floor((centre.Z + reach) / CELL) do
				for _, p in cells[cx * 100000 + cz] or {} do
					local q = fill.cframe:PointToObjectSpace(p)
					if math.abs(q.X) < half.X and math.abs(q.Y) < half.Y and math.abs(q.Z) < half.Z then
						blocked = true
						break
					end
				end
				if blocked then
					break
				end
			end
			if blocked then
				break
			end
		end
		if blocked then
			layout.dropped += 1
		else
			table.insert(layout.fills, fill)
		end
	end
	return layout
end

local function portalParts(kit: Kit, portal: Portal)
	local p, o, r, half = portal.point, portal.outward, portal.right, portal.half
	local roadY = p.Y
	local top = roadY + TC.headwallHeight
	local function part(
		name: string,
		lateral0: number,
		lateral1: number,
		y0: number,
		y1: number,
		d0: number,
		d1: number,
		color: Color3?,
		collide: boolean?
	): BasePart
		local centre = Vector3.new(p.X, 0, p.Z)
			+ r * ((lateral0 + lateral1) / 2)
			+ o * ((d0 + d1) / 2)
			+ UP * ((y0 + y1) / 2)
		local cframe = CFrame.lookAt(centre, centre + o)
		return kit:part("Tunnels", {
			size = Vector3.new(lateral1 - lateral0, y1 - y0, d1 - d0),
			cframe = cframe,
			color = color or TC.color,
			material = Enum.Material.Concrete,
			collide = if collide == nil then true else collide,
			shadow = true,
			name = name,
		})
	end
	local depth = TC.headwallDepth
	part("PortalHeadwall", -half, half + 6, roadY + 22, top, 0, depth)
	part("PortalPilaster", half + 1.5, half + 6, roadY - 1, top, 0, depth + 1)
	part("PortalPier", -half, -half + 2, roadY - 1, roadY + 22, 0, depth + 1)
	part("PortalCoping", -half - 0.5, half + 7, top, top + 1.5, -0.5, depth + 1)
	local plate = part(
		"PortalNamePlate",
		-half + HW.medianHalf + 8,
		half - 8,
		roadY + 25,
		roadY + 30.5,
		depth,
		depth + 0.3,
		TC.plateColor,
		false
	)
	kit:text(plate, Enum.NormalId.Front, string.upper(portal.name), Color3.new(1, 1, 1))
	-- flared wing wall on the outer side, full height at the portal
	local w = (o * math.cos(TC.wingAngle) + r * math.sin(TC.wingAngle)).Unit
	local foot = Vector3.new(p.X, 0, p.Z) + r * (half + 6)
	local centre = foot + w * (TC.wingLength / 2) + UP * ((roadY - 1 + top) / 2)
	kit:part("Tunnels", {
		className = "WedgePart",
		size = Vector3.new(2.5, top - roadY + 1, TC.wingLength),
		cframe = CFrame.lookAt(centre, centre + w),
		color = TC.color,
		material = Enum.Material.Concrete,
		collide = true,
		shadow = true,
		name = "PortalWing",
	})
end

-- Jobs: the portal parts, then (with a Terrain) the earth fills. Does not
-- yield.
function TunnelCover.jobs(kit: Kit, plan: Plan, terrain: Terrain?): { Job }
	local jobs: { Job } = {}
	-- the layout is computed by the first job, not at construction (boot)
	local layout: Layout? = nil
	local function get(): Layout
		if not layout then
			layout = TunnelCover.layout(plan)
		end
		return layout :: Layout
	end
	table.insert(jobs, function()
		for _, portal in get().portals do
			portalParts(kit, portal)
		end
	end)
	local ground = terrain
	if ground then
		table.insert(jobs, function()
			for _, fill in get().fills do
				if fill.shape == "Wedge" then
					ground:FillWedge(fill.cframe, fill.size, fill.material)
				else
					ground:FillBlock(fill.cframe, fill.size, fill.material)
				end
			end
		end)
	end
	return jobs
end

return TunnelCover
