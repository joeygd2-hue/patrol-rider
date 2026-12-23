--!strict
--[[
	BayCamera — the camera of the customisation bay. One set shot per page,
	reached by a smooth move; dragging orbits, the wheel / pinch zooms, and
	picking another page leads back to its shot. No engine calls: `step`
	returns the pose and the controller writes it.

	Car space: ground under the car's centre is the origin, nose at -Z.
	Shot fields: yaw (degrees, 0 behind the car, 90 its right side, 180 in
	front), pitch (degrees up), distance (car lengths; studs with `near`),
	target (fractions of half width, height, half length), fov.

		local rig = BayCamera.new(def, spot)
		rig.shot("wheel"); rig.drag(dx, dy); rig.zoom(1)
		local cframe, fov = rig.step(dt)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Geometry = require(Shared.Vehicle.Parts.Geometry)

export type Shot = {
	yaw: number,
	pitch: number,
	distance: number,
	target: Vector3,
	fov: number,
	near: boolean?, -- distance in studs, target from `anchor`
	anchor: string?, -- "wheel" | "driver"
}

export type Rig = {
	shot: (name: string) -> (),
	drag: (dx: number, dy: number) -> (),
	zoom: (steps: number) -> (),
	snap: () -> (),
	step: (dt: number) -> (CFrame, number),
	getShot: () -> string,
}

local BayCamera = {}

-- Moves too slow -> raise SMOOTH (1/s). Drag too fast -> lower DRAG.
BayCamera.SMOOTH = 5.5
BayCamera.DRAG = 0.32 -- degrees per pixel
BayCamera.ZOOM_STEP = 0.1
BayCamera.ZOOM_MIN, BayCamera.ZOOM_MAX = 0.6, 1.45
BayCamera.PITCH_MIN, BayCamera.PITCH_MAX = 2, 68
-- Where the car sits on the screen, -1 left edge .. 1 right edge: the panel
-- covers the right, so the car moves left of centre.
BayCamera.SHIFT = -0.28
BayCamera.FLOOR = 0.9 -- lowest eye height over the floor
-- The middle bay of the workshop, from the ring: the eye stays between the
-- lifts, in front of the benches and inside the door (`top`: under the lamps).
BayCamera.ROOM = { x = 28, front = 38, back = 33, top = 17 }

BayCamera.SHOTS = {
	rear = { yaw = 5, pitch = 10, distance = 1.3, target = Vector3.new(0, 0.62, 0), fov = 55 },
	rear34 = { yaw = 42, pitch = 11, distance = 1.25, target = Vector3.new(0, 0.55, 0.1), fov = 52 },
	side = { yaw = 98, pitch = 7, distance = 1.45, target = Vector3.new(0, 0.55, 0), fov = 52 },
	front34 = { yaw = 146, pitch = 9, distance = 1.25, target = Vector3.new(0, 0.5, -0.1), fov = 52 },
	front = { yaw = 172, pitch = 9, distance = 0.8, target = Vector3.new(0, 0.45, -0.7), fov = 50 },
	engine = { yaw = 164, pitch = 38, distance = 0.62, target = Vector3.new(0, 0.66, -0.62), fov = 50 },
	exhaust = { yaw = 16, pitch = 8, distance = 0.55, target = Vector3.new(0, 0.38, 0.9), fov = 50 },
	trunk = { yaw = 12, pitch = 34, distance = 0.6, target = Vector3.new(0, 0.6, 0.75), fov = 50 },
	roof = { yaw = 150, pitch = 26, distance = 0.75, target = Vector3.new(0, 0.95, -0.05), fov = 50 },
	wheel = { yaw = 112, pitch = 5, distance = 7.5, target = Vector3.zero, fov = 48, near = true, anchor = "wheel" },
	cabin = { yaw = 0, pitch = 18, distance = 1.1, target = Vector3.zero, fov = 72, near = true, anchor = "driver" },
} :: { [string]: Shot }

-- Point a shot looks at, car space. Pure.
function BayCamera.target(def: VehicleCatalog.VehicleDef, shot: Shot): Vector3
	local spec = def.body
	if shot.anchor == "wheel" then
		return Vector3.new(spec.trackFront / 2, spec.wheelRadius, -spec.wheelbase / 2)
	elseif shot.anchor == "driver" then
		-- between the seats, so the whole dashboard is in the picture
		local g = Geometry.layout(spec)
		return Vector3.new(g.seatX * 0.35, g.H - g.roofT - 0.75, g.seatZ + 0.35)
	end
	local g = shot.target
	return Vector3.new(g.X * spec.width / 2, g.Y * spec.height, g.Z * spec.length / 2)
end

-- Unit vector from the target to the eye. Pure.
function BayCamera.direction(yaw: number, pitch: number): Vector3
	local y, p = math.rad(yaw), math.rad(pitch)
	return Vector3.new(math.sin(y) * math.cos(p), math.sin(p), math.cos(y) * math.cos(p))
end

-- Eye pose in car space, turned so the target sits at `shift` (-1..1) of the
-- half width. Pure.
function BayCamera.pose(
	target: Vector3,
	yaw: number,
	pitch: number,
	distance: number,
	fov: number,
	aspect: number,
	shift: number
): CFrame
	local eye = target + BayCamera.direction(yaw, pitch) * distance
	local room = BayCamera.ROOM
	eye = Vector3.new(
		math.clamp(eye.X, -room.x, room.x),
		math.clamp(eye.Y, BayCamera.FLOOR, room.top),
		math.clamp(eye.Z, -room.front, room.back)
	)
	local turn = math.atan(shift * math.tan(math.rad(fov) / 2) * aspect)
	return CFrame.lookAt(eye, target) * CFrame.Angles(0, turn, 0)
end

-- A rig for car `def` standing at `spot`; `aspect` returns width / height.
function BayCamera.new(def: VehicleCatalog.VehicleDef, spot: CFrame, aspect: () -> number): Rig
	local name = "rear"
	local goal = { yaw = 0, pitch = 0, distance = 0, fov = 55, target = Vector3.zero, base = 0 }
	local now = { yaw = 0, pitch = 0, distance = 0, fov = 55, target = Vector3.zero }
	local rig = {} :: any

	function rig.shot(wanted: string)
		local shot = BayCamera.SHOTS[wanted] or BayCamera.SHOTS.rear
		name = if BayCamera.SHOTS[wanted] then wanted else "rear"
		-- the short way round
		local delta = (shot.yaw - now.yaw + 180) % 360 - 180
		goal.yaw = now.yaw + delta
		goal.pitch = shot.pitch
		goal.base = if shot.near then shot.distance else shot.distance * def.body.length
		goal.distance = goal.base
		goal.fov = shot.fov
		goal.target = BayCamera.target(def, shot)
	end
	function rig.drag(dx: number, dy: number)
		local inside = name == "cabin"
		-- inside the car the view turns with the finger, outside the car does
		local sign = if inside then 0.5 else 1
		goal.yaw -= dx * BayCamera.DRAG * sign
		goal.pitch = math.clamp(
			goal.pitch + dy * BayCamera.DRAG * sign,
			if inside then -20 else BayCamera.PITCH_MIN,
			BayCamera.PITCH_MAX
		)
	end
	function rig.zoom(steps: number)
		local distance = goal.distance * (1 - steps * BayCamera.ZOOM_STEP)
		goal.distance = math.clamp(distance, goal.base * BayCamera.ZOOM_MIN, goal.base * BayCamera.ZOOM_MAX)
	end
	function rig.snap()
		now.yaw, now.pitch, now.distance = goal.yaw, goal.pitch, goal.distance
		now.fov, now.target = goal.fov, goal.target
	end
	function rig.getShot(): string
		return name
	end
	function rig.step(dt: number): (CFrame, number)
		local k = 1 - math.exp(-BayCamera.SMOOTH * math.max(dt, 0))
		now.yaw += (goal.yaw - now.yaw) * k
		now.pitch += (goal.pitch - now.pitch) * k
		now.distance += (goal.distance - now.distance) * k
		now.fov += (goal.fov - now.fov) * k
		now.target = now.target:Lerp(goal.target, k)
		local pose = BayCamera.pose(now.target, now.yaw, now.pitch, now.distance, now.fov, aspect(), BayCamera.SHIFT)
		return spot * pose, now.fov
	end
	rig.shot("rear")
	rig.snap()
	return rig :: Rig
end

return BayCamera
