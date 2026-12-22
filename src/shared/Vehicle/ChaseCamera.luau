--!strict
--[[
	ChaseCamera — pure framing maths for the chase camera (CameraController
	uses it every frame; specs use it to check the owner-recording targets).

	Config/VehicleLooks.Camera holds keys by speed (mph): eye distance behind
	the car centre, eye height above the road, pitch and vertical FOV, framed
	for the reference body (the Sentinel). `frame` interpolates the keys and
	scales them to another body: the gap behind the rear bumper and the eye's
	height above the roof scale with the car's width, so every car takes about
	the same share of the view.

	Screen maths (pinhole camera, Roblox FieldOfView is vertical):
	  share of view width = W / (2 * depth * aspect * tan(fov / 2))
	  where depth is the rear face's distance along the view axis.
	Graphics library note 28 (camera, FOV and speed feel).
]]

local VehicleLooks = require(script.Parent.Parent.Config.VehicleLooks)

export type Body = { width: number, length: number, height: number, rideHeight: number }
export type Framing = {
	distance: number, -- eye behind the car centre, horizontal (studs)
	height: number, -- eye above the road (studs)
	pitch: number, -- radians below horizontal
	fov: number, -- vertical field of view (degrees)
}

local ChaseCamera = {}

local CAMERA = VehicleLooks.Camera

-- The reference key interpolated at `mph` (linear; flat outside the keys).
-- `set`: the keys to read, the far chase view's by default. Pure.
function ChaseCamera.key(mph: number, set: { VehicleLooks.ChaseKey }?): VehicleLooks.ChaseKey
	local keys = set or CAMERA.chase
	local first, last = keys[1], keys[#keys]
	if mph <= first.mph then
		return first
	elseif mph >= last.mph then
		return last
	end
	for index = 2, #keys do
		local b = keys[index]
		if mph <= b.mph then
			local a = keys[index - 1]
			local t = (mph - a.mph) / (b.mph - a.mph)
			return {
				mph = mph,
				distance = a.distance + (b.distance - a.distance) * t,
				height = a.height + (b.height - a.height) * t,
				pitch = a.pitch + (b.pitch - a.pitch) * t,
				fov = a.fov + (b.fov - a.fov) * t,
			}
		end
	end
	return last
end

-- Camera framing for `body` at `mph`. Pure; never yields.
function ChaseCamera.frame(body: Body, mph: number, set: { VehicleLooks.ChaseKey }?): Framing
	local ref = CAMERA.reference
	local key = ChaseCamera.key(math.abs(mph), set)
	local scale = body.width / ref.width
	return {
		distance = body.length / 2 + (key.distance - ref.length / 2) * scale,
		height = body.height + (key.height - ref.height) * scale,
		pitch = math.rad(key.pitch),
		fov = key.fov,
	}
end

-- Flat unit direction the camera looks along: the car's nose, and in a held
-- slide (`drift` 0..1) mostly the way it travels, so the road ahead stays in
-- the middle and the car is seen at its angle. Pure.
function ChaseCamera.direction(forward: Vector3, velocity: Vector3, drift: number): Vector3
	local travel = Vector3.new(velocity.X, 0, velocity.Z)
	if drift <= 0 or travel.Magnitude < 10 or travel:Dot(forward) <= 0 then
		return forward
	end
	local share = CAMERA.driftFollow * math.min(drift, 1)
	return (forward * (1 - share) + travel.Unit * share).Unit
end

-- Camera CFrame for a car whose chassis centre is at `position` (its height
-- above the road is `centreHeight`), looking along the flat unit vector
-- `direction`. Pure.
function ChaseCamera.pose(position: Vector3, centreHeight: number, direction: Vector3, framing: Framing): CFrame
	local up = Vector3.yAxis
	local eye = position - direction * framing.distance + up * (framing.height - centreHeight)
	local look = direction * math.cos(framing.pitch) - up * math.sin(framing.pitch)
	return CFrame.lookAt(eye, eye + look)
end

-- Screen row (0 top .. 1 bottom) of a point `behind` studs behind the car
-- centre at `y` studs above the road, on the car's centre line. Pure.
function ChaseCamera.screenY(framing: Framing, behind: number, y: number): number
	local along = framing.distance - behind
	local drop = framing.height - y
	local p = framing.pitch
	local forward = along * math.cos(p) + drop * math.sin(p)
	local down = -along * math.sin(p) + drop * math.cos(p)
	return 0.5 + down / forward / (2 * math.tan(math.rad(framing.fov) / 2))
end

-- Screen row of the horizon (0 top .. 1 bottom). Pure.
function ChaseCamera.horizon(framing: Framing): number
	return 0.5 - math.tan(framing.pitch) / (2 * math.tan(math.rad(framing.fov) / 2))
end

-- Distance behind the car centre where the view ray through screen row `y`
-- meets the road (math.huge at or above the horizon). Pure.
function ChaseCamera.groundBehind(framing: Framing, y: number): number
	local below = math.atan((y - 0.5) * 2 * math.tan(math.rad(framing.fov) / 2))
	local depression = framing.pitch + below
	if depression <= 0 then
		return math.huge
	end
	return framing.distance - framing.height / math.tan(depression)
end

-- Car width as a share of the view width at `aspect` (width / height;
-- default the owner recording's). Pure.
function ChaseCamera.viewShare(body: Body, framing: Framing, aspect: number?): number
	local y = body.height * CAMERA.shareHeight
	local p = framing.pitch
	local depth = (framing.distance - body.length / 2) * math.cos(p) + (framing.height - y) * math.sin(p)
	local halfWidth = (aspect or CAMERA.referenceAspect) * math.tan(math.rad(framing.fov) / 2)
	return body.width / (2 * depth * halfWidth)
end

return ChaseCamera
