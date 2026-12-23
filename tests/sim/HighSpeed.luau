--[[
	HighSpeed — scenarios above 150 mph for the offline rig: road profiles made
	of real slabs (seams, facets, crests, banked curves), and lane-change /
	straight-line / braking measurements. Used by tools/vehicle/highspeed.luau
	and tests/specs/vehicle/HighSpeed.spec.luau.
]]

local HighSpeed = {}

-- The catalog tune of `id` geared and powered for `topSpeed` studs/s when the
-- car is slower, so every tune can be measured at the same speed.
function HighSpeed.fastSpec(env: any, id: string, topSpeed: number): any
	local ChassisSpec = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSpec")
	local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local spec = VehicleCatalog.get(id).chassis
	if spec.limits.topSpeed >= topSpeed then
		return spec
	end
	local copy = ChassisSpec.withGeometry(spec, table.clone(spec.geometry))
	local scale = topSpeed / spec.limits.topSpeed
	copy.limits.topSpeed = topSpeed
	for gear, ratio in copy.gearbox.ratios do
		copy.gearbox.ratios[gear] = ratio / scale
	end
	for _, point in copy.engine.curve do
		point[2] *= scale * scale * scale
	end
	ChassisSpec.derive(copy)
	return copy
end

-- Named straight roads. Each scene is long enough for 3 s at 420 studs/s.
function HighSpeed.profiles(RoadScene: any): { { name: string, scene: any } }
	local LENGTH = 2400
	local list = {}
	local function add(name: string, pieces: { any }, extend: number?)
		table.insert(list, { name = name, scene = RoadScene.slabs(pieces, extend) })
	end
	local function repeated(length: number, make: (index: number) -> any): { any }
		local pieces = { { length = 460 } }
		for index = 1, math.ceil(LENGTH / length) do
			local piece = make(index)
			piece.length = piece.length or length
			table.insert(pieces, piece)
		end
		return pieces
	end
	add(
		"flat slabs, no step",
		repeated(47, function()
			return {}
		end)
	)
	for _, step in { 0.02, 0.05, 0.15, 0.3 } do
		-- alternately up and down, like patched slabs
		add(
			string.format("seams %.2f", step),
			repeated(47, function(index)
				return { step = if index % 2 == 1 then step else -step }
			end)
		)
	end
	-- the river bridge of WorldConfig.Highway: 24 studs over a 700 smoothstep
	-- ramp, sampled every 60 studs, slabs extended like Roads (half 36 studs)
	local function smooth(x: number): number
		local c = math.clamp(x, 0, 1)
		return c * c * (3 - 2 * c)
	end
	local function elevation(s: number): number
		if s < 700 then
			return 24 * smooth(s / 700)
		elseif s < 1300 then
			return 24
		end
		return 24 * (1 - smooth((s - 1300) / 700))
	end
	for _, step in { 60, 20 } do
		local bridge = repeated(step, function(index)
			local s0, s1 = (index - 1) * step, index * step
			return { slope = (elevation(s1) - elevation(s0)) / step }
		end)
		add(string.format("bridge ramps, %d-stud facets", step), bridge, 3.16)
	end
	add("steep crest (8 % up, 8 % down)", {
		{ length = 460 },
		{ length = 60, slope = 0.04 },
		{ length = 200, slope = 0.08 },
		{ length = 60, slope = 0.04 },
		{ length = 60, slope = -0.04 },
		{ length = 200, slope = -0.08 },
		{ length = 60, slope = -0.04 },
		{ length = 1600 },
	}, 1)
	return list
end

-- Holds `speed` straight ahead over `scene` for `seconds`, hands off.
function HighSpeed.straight(
	env: any,
	VehicleRig: any,
	id: string,
	scene: any,
	speed: number,
	fps: number,
	seconds: number
): any
	local rig = VehicleRig.new(env, id, {
		fps = fps,
		scene = scene,
		spec = HighSpeed.fastSpec(env, id, speed * 1.03),
	})
	rig:setSpeed(speed)
	local body = rig.body
	local gravity = body.gravity
	local peak, sum, frames, contact, slowest, yawJitter = 0, 0, 0, 0, speed, 0
	rig:run(seconds, function(input, _, r)
		VehicleRig.holdSpeed(r, input, speed)
		local out = r.out
		if -body.pz > 360 then -- past the run-in: the downforce has settled
			-- load on the car: vertical force it got over its weight
			local load = out.fy / body.mass / gravity - 1
			peak = math.max(peak, math.abs(load))
			sum += load * load
			frames += 1
			contact += out.groundedWheels
			slowest = math.min(slowest, r:forwardSpeed())
			yawJitter = math.max(yawJitter, math.abs(r:yawRate()))
		end
		return not r:isFinite() or -body.pz > 2700
	end)
	return {
		peak = peak,
		rms = math.sqrt(sum / math.max(frames, 1)),
		contact = contact / math.max(frames * 4, 1),
		hull = body.hullContacts,
		lost = 1 - slowest / speed,
		yawJitter = yawJitter,
		finite = rig:isFinite(),
	}
end

--[[
	Flat-road handling at `speed`: a lane change of 14 studs driven like a good
	keyboard player (full key toward the lane, full counter key when the car
	would otherwise run past it, release when the sideways speed is gone;
	InputController's smoothing), then hands off.
	  laneTime       seconds until the car is 14 studs over (9 = never)
	  laneError      studs off the target lane one second after the release
	  yawOvershoot   first opposite yaw-rate swing after the release / peak yaw rate
	  settle         seconds from the release until |yaw rate| stays under 1 °/s
	  peakSlip       worst angle between the nose and the direction of travel
	  drift          sideways studs in 5 s hands-off after a 0.2 °/s yaw nudge
	  brake, brakeYaw  studs to stop from `speed` at full brake, heading change
	  tap            sideways speed (studs/s) left by a 0.1 s tap of the key
	  grip           steady sideways acceleration at full stick, real g
]]
function HighSpeed.handling(env: any, VehicleRig: any, id: string, speed: number, fps: number): any
	local spec = HighSpeed.fastSpec(env, id, speed * 1.03)
	local function new()
		local rig = VehicleRig.new(env, id, { fps = fps, spec = spec })
		rig:setSpeed(speed)
		return rig
	end
	local dt = 1 / fps
	local function keyboard(steer: number, key: number): number
		local rate = if key == 0 or key * steer < 0 then 14 else 9
		return steer + (key - steer) * (1 - math.exp(-rate * dt))
	end

	local rig = new()
	local body = rig.body
	local steer, key = 0, 1
	local laneTime, releaseAt = 9, nil :: number?
	local peakYaw, peakSlip, lastBig, opposite, peakAccel = 0, 0, 0, 0, 1
	local lastSide, errorAfter = 0, nil :: number?
	rig:run(6, function(input, time, r)
		VehicleRig.holdSpeed(r, input, speed)
		local offset, side = body.px, body.vx
		local accel = (side - lastSide) / dt
		lastSide = side
		peakAccel = math.max(peakAccel, math.abs(accel))
		if key == 1 and offset + side * 0.12 + side * side / (2 * peakAccel) >= 14 then
			key = -1
		elseif key == -1 and side + accel * 0.09 < 0 then
			key = 0
			releaseAt = time
		end
		steer = keyboard(steer, key)
		input.steer = steer
		if offset >= 13 and laneTime == 9 then
			laneTime = time
		end
		local yawRate = r:yawRate()
		peakSlip = math.max(peakSlip, math.abs(r:sideslip()))
		if releaseAt == nil then
			peakYaw = math.max(peakYaw, math.abs(yawRate))
		else
			opposite = math.max(opposite, -yawRate)
			if math.abs(yawRate) > math.rad(1) then
				lastBig = time
			end
			if errorAfter == nil and time > releaseAt + 1 then
				errorAfter = math.abs(offset - 14)
			end
		end
		return not r:isFinite()
	end)

	local straight = new()
	straight.body.wy = math.rad(0.2)
	straight:run(5, function(input, _, r)
		VehicleRig.holdSpeed(r, input, speed)
		return false
	end)

	local stop = new()
	local brake = stop:brakeFrom(speed)

	local tapped = new()
	local tapSteer = 0
	tapped:run(1.2, function(input, time, r)
		VehicleRig.holdSpeed(r, input, speed)
		tapSteer = keyboard(tapSteer, if time < 0.1 then 1 else 0)
		input.steer = tapSteer
		return false
	end)

	local turning = new()
	local accel = turning:skidpad(speed, 3)
	return {
		laneTime = laneTime,
		laneError = errorAfter or 99,
		yawOvershoot = opposite / math.max(peakYaw, 1e-6),
		settle = if releaseAt then math.max(0, lastBig - releaseAt) else 6,
		peakSlip = peakSlip,
		drift = math.abs(straight.body.px),
		brake = brake,
		brakeYaw = math.abs(stop:yaw()),
		tap = tapped.body.vx,
		grip = accel / (9.81 / 0.28),
	}
end

-- The collidable parts of the game's own expressway (World/Build/Expressway:
-- decks, walls, tunnels) as a RoadScene, plus the lane graph.
function HighSpeed.network(env: any, RoadScene: any): (any, any)
	local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
	local Expressway = env.require("ReplicatedStorage/Shared/World/Build/Expressway")
	local Kit = env.require("ReplicatedStorage/Shared/World/Build/Kit")
	local world = WorldData.get()
	local root = env.roblox.Instance.new("Folder")
	local kit = Kit.new(root)
	for _, job in Expressway.jobs(kit) do
		job()
	end
	local parts = {}
	for _, part in root:GetDescendants() do
		if part:IsA("BasePart") and part.CanCollide then
			table.insert(parts, part)
		end
	end
	return RoadScene.fromParts(parts), world.graph
end

-- The lane under a spot of a corridor, `fromS` studs along it with traffic
-- `way` (1 or -1), in lane `index` (1 = beside the median).
function HighSpeed.laneAt(
	env: any,
	graph: any,
	road: string,
	way: number,
	fromS: number,
	index: number
): (number, number)
	local Layout = env.require("ReplicatedStorage/Shared/World/Map/Layout")
	local r = Layout.roads[road]
	local p, d = Layout.pose(r, way, fromS, r.median + (index - 1) * r.laneWidth)
	local hit = graph:nearest(p, 20, d)
	return hit.laneId, hit.s
end

--[[
	Drives `seconds` from the spot `from` { road, way, s, lane } at `speed`, steering toward a point 0.55 s ahead on the lane (a calm
	driver, not a rail). Returns the same record as `straight` plus the worst
	distance from the lane centre.
]]
function HighSpeed.lap(
	env: any,
	VehicleRig: any,
	id: string,
	scene: any,
	graph: any,
	from: { any },
	speed: number,
	fps: number,
	seconds: number
): any
	local laneId, s = HighSpeed.laneAt(env, graph, from[1], from[2], from[3], from[4])
	local position, direction = graph:sample(laneId, s)
	local rig = VehicleRig.new(env, id, {
		fps = fps,
		scene = scene,
		above = position.Y + 12,
		x = position.X,
		z = position.Z,
		heading = math.atan2(-direction.X, -direction.Z),
		spec = HighSpeed.fastSpec(env, id, speed * 1.03),
	})
	rig:setSpeed(speed)
	local body = rig.body
	-- the road is looked up from just above the car (tunnels, overpasses)
	rig.ground = function(x: number, z: number)
		return scene:ground(x, z, body.py + 4)
	end
	local peak, sum, frames, contact, slowest, worstOff, yawJitter = 0, 0, 0, 0, speed, 0, 0
	local steer = 0
	rig:run(seconds, function(input, _, r)
		VehicleRig.holdSpeed(r, input, speed)
		local out = r.out
		if r.frames > 0 then
			local load = out.fy / body.mass / body.gravity - 1
			peak = math.max(peak, math.abs(load))
			sum += load * load
			frames += 1
			contact += out.groundedWheels
			slowest = math.min(slowest, r:forwardSpeed())
			yawJitter = math.max(yawJitter, math.abs(r:yawRate()))
		end
		laneId, s = graph:advance(laneId, s, math.max(0, r:forwardSpeed()) / fps)
		local here, along = graph:sample(laneId, s)
		local dx, dz = body.px - here.X, body.pz - here.Z
		-- keep the reference point beside the car
		s += dx * along.X + dz * along.Z
		local off = dx * -along.Z + dz * along.X
		worstOff = math.max(worstOff, math.abs(off))
		local aheadLane, aheadS = graph:advance(laneId, math.max(s, 0), speed * 0.55)
		local target = graph:sample(aheadLane, aheadS)
		-- the direction the car travels, not where its nose points
		local vx, vz = body.vx, body.vz
		local tx, tz = target.X - body.px, target.Z - body.pz
		local angle = math.atan2(vx * tz - vz * tx, vx * tx + vz * tz)
		local wanted = math.clamp(angle * 9, -1, 1)
		steer += (wanted - steer) * (1 - math.exp(-12 / fps))
		input.steer = steer
		return not r:isFinite() or worstOff > 60 or math.abs(r:sideslip()) > 1.2
	end)
	return {
		peak = peak,
		rms = math.sqrt(sum / math.max(frames, 1)),
		contact = contact / math.max(frames * 4, 1),
		hull = body.hullContacts,
		lost = 1 - slowest / speed,
		yawJitter = yawJitter,
		off = worstOff,
		time = rig.time,
		finite = rig:isFinite(),
	}
end

return HighSpeed
