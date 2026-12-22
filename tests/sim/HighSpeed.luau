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
		local pieces = { { length = 160 } }
		for index = 1, math.ceil(LENGTH / length) do
			local piece = make(index)
			piece.length = piece.length or length
			table.insert(pieces, piece)
		end
		return pieces
	end
	add("flat slabs, no step", repeated(47, function()
		return {}
	end))
	for _, step in { 0.02, 0.05, 0.15, 0.3 } do
		-- alternately up and down, like patched slabs
		add(string.format("seams %.2f", step), repeated(47, function(index)
			return { step = if index % 2 == 1 then step else -step }
		end))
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
		{ length = 300 },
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
	local length = 0
	rig:run(seconds, function(input, _, r)
		VehicleRig.holdSpeed(r, input, speed)
		local out = r.out
		if r.frames > 0 then
			-- load on the car: vertical force it got over its weight
			local load = out.fy / body.mass / gravity - 1
			peak = math.max(peak, math.abs(load))
			sum += load * load
			frames += 1
			contact += out.groundedWheels
			slowest = math.min(slowest, r:forwardSpeed())
			yawJitter = math.max(yawJitter, math.abs(r:yawRate()))
		end
		length = -body.pz
		return not r:isFinite() or length > 2400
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
	Flat-road handling at `speed`: a lane change driven like a keyboard player
	(full key toward the next lane, counter key, release; InputController's
	smoothing), then hands off. Lane = 14 studs.
	  laneTime       seconds until 14 studs to the side were gained (or 9)
	  laneOvershoot  sideways studs gained from the release until the car is straight
	  yawOvershoot   first opposite yaw-rate swing after release / peak yaw rate
	  settle         seconds from release until |yaw rate| stays below 1 °/s
	  drift          sideways studs in 5 s hands-off with a 0.2 °/s yaw nudge
	  brake, brakeYaw  studs to stop from `speed` at full brake, heading change
]]
function HighSpeed.handling(env: any, VehicleRig: any, id: string, speed: number, fps: number): any
	local spec = HighSpeed.fastSpec(env, id, speed * 1.03)
	local function new()
		local rig = VehicleRig.new(env, id, { fps = fps, spec = spec })
		rig:setSpeed(speed)
		return rig
	end
	local rig = new()
	local body = rig.body
	local dt = 1 / fps
	local steer = 0
	local key = 1
	local laneTime, releaseAt = 9, nil :: number?
	local peakYaw, peakSlip, lastBig, releaseX = 0, 0, 0, 0
	local opposite = 0
	rig:run(6, function(input, time, r)
		VehicleRig.holdSpeed(r, input, speed)
		local offset = body.px
		local side = body.vx
		-- the player steers in, then counters when the car would coast to the lane
		if key == 1 and offset + side * 0.18 > 7 then
			key = -1
		elseif key == -1 and side < speed * 0.012 then
			key = 0
			releaseAt = time
			releaseX = offset
		end
		local rate = if key == 0 or key * steer < 0 then 14 else 9
		steer += (key - steer) * (1 - math.exp(-rate * dt))
		input.steer = steer
		if offset >= 14 and laneTime == 9 then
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
		end
		return not r:isFinite()
	end)
	local settle = if releaseAt then math.max(0, lastBig - releaseAt) else 6

	local straight = new()
	straight.body.wy = math.rad(0.2)
	straight:run(5, function(input, _, r)
		VehicleRig.holdSpeed(r, input, speed)
		return false
	end)

	local stop = new()
	local brake = stop:brakeFrom(speed)
	return {
		laneTime = laneTime,
		laneOvershoot = body.px - releaseX,
		yawOvershoot = opposite / math.max(peakYaw, 1e-6),
		settle = settle,
		peakSlip = peakSlip,
		drift = math.abs(straight.body.px),
		brake = brake,
		brakeYaw = math.abs(stop:yaw()),
	}
end

-- The collidable road parts of the real game world (roads, barriers, bridge
-- decks), built by World/Build/Roads, as a RoadScene, plus the lane graph.
function HighSpeed.beltway(env: any, RoadScene: any): (any, any)
	local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
	local Roads = env.require("ReplicatedStorage/Shared/World/Build/Roads")
	local Kit = env.require("ReplicatedStorage/Shared/World/Build/Kit")
	local world = WorldData.get()
	local root = env.roblox.Instance.new("Folder")
	local kit = Kit.new(root)
	for _, job in Roads.jobs(kit, world.plan) do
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

-- A Beltway lane: `index` (1 = fast lane) of the clockwise carriageway, start
-- of the loop.
function HighSpeed.beltwayLane(graph: any, index: number): number
	for id, lane in graph.plan.lanes do
		if lane.class == "Highway" then
			return id + index - 1
		end
	end
	error("no highway lane")
end

--[[
	Drives `seconds` along the Beltway from `fromS` studs after the loop start
	at `speed`, steering toward a point 0.55 s ahead on the lane (a calm
	driver, not a rail). Returns the same record as `straight` plus the worst
	distance from the lane centre.
]]
function HighSpeed.lap(
	env: any,
	VehicleRig: any,
	id: string,
	scene: any,
	graph: any,
	fromS: number,
	speed: number,
	fps: number,
	seconds: number
): any
	local laneId, s = HighSpeed.beltwayLane(graph, 2), 0
	laneId, s = graph:advance(laneId, s, fromS)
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
