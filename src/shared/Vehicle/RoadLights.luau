--!strict
--[[
	RoadLights — the light a car throws on the road at night: a white pool
	ahead (headlight SpotLights) and a red pool behind (one tail SpotLight,
	brighter and longer while braking). Client-built by
	EmergencyLightsController for the player's own car and the nearest few
	others; never replicated, never in the built model (VehicleBuilder stays
	at ~150 instances).

	Each light is a SpotLight on an Attachment parented to the chassis
	(research/05: on an attachment a SpotLight points along the attachment's
	facing, Face Front = its -Z). Lamp positions come from the named lamp
	parts in the `Lamps` model (HeadL/HeadR, TailL/TailR), so a Blender mesh
	car with the same lamp names gets the same lights.

	Costs per car (VehicleLooks.Lights.counts): own car 2 head (shadows) +
	1 tail = 6 instances; graphicsLow 1 + 1 without shadows; other cars 1 + 1
	without shadows.

	Also owns `lampStates` (which lamp parts are lit), shared with the lamp
	part animation. Look values: Config/VehicleLooks.Lights.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleLooks = require(Shared.Config.VehicleLooks)

local RoadLights = {}

local LIGHTS = VehicleLooks.Lights
RoadLights.BRAKE_DECEL = 14 -- studs/s^2 of deceleration that lights the brakes

export type Beam = VehicleLooks.Beam

export type Rig = {
	tier: string,
	head: { SpotLight },
	tail: SpotLight?,
	attachments: { Attachment },
	headOrigins: { Vector3 }, -- chassis space, one per head light
	tailOrigin: Vector3, -- chassis space
	tailHeight: number, -- tail lamp height above the road (studs)
	length: number, -- body length (studs)
	headKey: number, -- last applied low/high blend step
	braking: boolean?,
}

export type LampInput = {
	speed: number, -- signed forward speed, studs/s
	accel: number, -- forward acceleration, studs/s^2
	night: boolean,
	brakeInput: number?, -- local driver's brake pedal 0..1
	frame: { [string]: boolean },
	stage: number,
	-- the driver's turn signals, nil while they are off: they win over the
	-- hazard lamps of the light patterns
	signalL: boolean?,
	signalR: boolean?,
}

export type LampState = {
	headL: boolean,
	headR: boolean,
	tail: boolean,
	brake: boolean,
	reverse: boolean,
	indicatorL: boolean,
	indicatorR: boolean,
}

-- Which lamp parts are lit. `tail` also means "road lights on". Pure.
function RoadLights.lampStates(input: LampInput): LampState
	local moving = math.abs(input.speed) > 1
	local head = input.night or moving
	local frame = input.frame
	local headL, headR = head, head
	if input.stage >= 3 and (frame.HL or frame.HR) then
		-- headlamp wig-wag (the lamp parts only; the road beams stay steady)
		headL, headR = frame.HL == true, frame.HR == true
	end
	local decelerating = moving and input.accel * (if input.speed > 0 then 1 else -1) < -RoadLights.BRAKE_DECEL
	local signalled = input.signalL ~= nil or input.signalR ~= nil
	return {
		headL = headL,
		headR = headR,
		tail = head,
		brake = (input.brakeInput or 0) > 0.1 or decelerating,
		reverse = input.speed < -0.5,
		indicatorL = if signalled then input.signalL == true else frame.IL == true,
		indicatorR = if signalled then input.signalR == true else frame.IR == true,
	}
end

--------------------------------------------------------------------------
-- Footprint maths (pure; the spec checks the config with these)
--------------------------------------------------------------------------

export type Footprint = {
	near: number, -- ground distance from the lamp where the pool starts (negative: under/behind the lamp)
	far: number, -- ground distance where it ends (cone edge or Range)
	centre: number, -- where the cone axis meets the road
}

-- Pool on a flat road of a SpotLight `height` studs up, pointing `pitch`
-- degrees down, full cone `angle` degrees, `range` studs. Pure.
function RoadLights.footprint(height: number, pitch: number, angle: number, range: number): Footprint
	local half = math.rad(math.min(angle, 180) / 2)
	local p = math.rad(pitch)
	local reach = math.sqrt(math.max(range * range - height * height, 0))
	local upper = p - half -- depression of the cone's upper edge
	local far = if upper > 1e-6 then math.min(height / math.tan(upper), reach) else reach
	local lower = p + half
	local near = if lower < math.pi / 2 - 1e-6
		then height / math.tan(lower)
		else -math.min(height * math.tan(lower - math.pi / 2), reach)
	local centre = if p > 1e-6 then math.min(height / math.tan(p), reach) else reach
	return { near = near, far = far, centre = centre }
end

-- Lateral half width of that pool `x` studs along the road from the lamp
-- (0 outside the pool). Pure.
function RoadLights.halfWidthAt(height: number, pitch: number, angle: number, range: number, x: number): number
	local half = math.rad(math.min(angle, 180) / 2)
	local p = math.rad(pitch)
	local along = x * math.cos(p) + height * math.sin(p)
	if along <= 0 then
		return 0
	end
	local cone = (along / math.cos(half)) ^ 2 - x * x - height * height
	local sphere = range * range - x * x - height * height
	local w2 = math.min(cone, sphere)
	return if w2 > 0 then math.sqrt(w2) else 0
end

-- Tail beam for a lamp `height` studs up on a car `length` long. Pure.
function RoadLights.tailBeam(height: number, length: number, braking: boolean): Beam
	local tail = LIGHTS.tail
	local reach = (if braking then LIGHTS.brake.reach else tail.reach) * length
	local angle = math.min(tail.angle - math.max(height - tail.highLamp, 0) * tail.highNarrow, 180)
	return {
		angle = angle,
		range = math.min(if braking then LIGHTS.brake.range else tail.range, LIGHTS.maxRange),
		brightness = if braking then LIGHTS.brake.brightness else tail.brightness,
		pitch = math.min(angle / 2 + math.deg(math.atan(height / reach)), 90),
	}
end

-- Headlight beam at `mph`: the low beam blended into the high beam. Pure.
function RoadLights.headBeam(mph: number, tier: string): Beam
	if tier == "remote" then
		return LIGHTS.remoteHead
	end
	local head = LIGHTS.head
	local t = math.clamp((math.abs(mph) - head.highFromMph) / (head.highFullMph - head.highFromMph), 0, 1)
	local function mix(a: number, b: number): number
		return a + (b - a) * t
	end
	return {
		angle = mix(head.low.angle, head.high.angle),
		range = math.min(mix(head.low.range, head.high.range), LIGHTS.maxRange),
		brightness = mix(head.low.brightness, head.high.brightness),
		pitch = mix(head.low.pitch, head.high.pitch),
	}
end

-- Light instances a rig of `tier` creates (lights + attachments). Pure.
function RoadLights.instanceCount(tier: string): number
	local counts = LIGHTS.counts[tier]
	return if counts then (counts.head + counts.tail) * 2 else 0
end

--------------------------------------------------------------------------
-- Instances (client only)
--------------------------------------------------------------------------

local function setBeam(light: SpotLight, beam: Beam)
	light.Angle = math.min(beam.angle, 180)
	light.Range = math.min(beam.range, LIGHTS.maxRange)
	light.Brightness = beam.brightness
end

-- Points `attachment` (in chassis space) from `origin` down `pitch` degrees
-- towards `towards` (-1 forward, 1 backward along the chassis Z).
local function aim(attachment: Attachment, origin: Vector3, pitch: number, towards: number)
	local p = math.rad(pitch)
	local direction = Vector3.new(0, -math.sin(p), towards * math.cos(p))
	attachment.CFrame = CFrame.lookAt(origin, origin + direction)
end

local function newLight(root: BasePart, rig: Rig, name: string, colour: Color3, shadows: boolean): SpotLight
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.Parent = root
	local light = Instance.new("SpotLight")
	light.Name = "Light"
	light.Face = Enum.NormalId.Front
	light.Color = colour
	light.Shadows = shadows
	light.Enabled = false
	light.Parent = attachment
	table.insert(rig.attachments, attachment)
	return light
end

local function lampPoint(root: BasePart, lamps: Instance?, names: { string }): Vector3?
	if not lamps then
		return nil
	end
	local sum, n = Vector3.zero, 0
	for _, name in names do
		local part = lamps:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			sum += root.CFrame:PointToObjectSpace(part.CFrame.Position)
			n += 1
		end
	end
	return if n > 0 then sum / n else nil
end

-- Road height below the chassis centre (chassis space Y, negative).
local function roadY(model: Model, root: BasePart): number
	local id = model:GetAttribute(GameConfig.VehicleAttributes.VehicleId)
	local def = if type(id) == "string" then VehicleCatalog.get(id) else nil
	local ride = if def then def.body.rideHeight else LIGHTS.rideHeight
	return -root.Size.Y / 2 - ride
end

-- Height above the road of the world point `point` on `model`, taking the
-- car as resting level on its wheels. 0 without a chassis.
function RoadLights.heightAboveRoad(model: Model, point: Vector3): number
	local root = model.PrimaryPart
	if not root then
		return 0
	end
	return root.CFrame:PointToObjectSpace(point).Y - roadY(model, root)
end

-- Builds the road lights of `tier` ("local" | "localLow" | "remote") on
-- `model`'s chassis, all off. Nil when the model has no chassis.
function RoadLights.build(model: Model, tier: string): Rig?
	local root = model.PrimaryPart
	local counts = LIGHTS.counts[tier]
	if not root or not counts then
		return nil
	end
	local lamps = model:FindFirstChild(GameConfig.VehicleParts.Lamps)
	local half = root.Size / 2
	local floor = roadY(model, root)
	local rig: Rig = {
		tier = tier,
		head = {},
		tail = nil,
		attachments = {},
		headOrigins = {},
		tailOrigin = Vector3.zero,
		tailHeight = 1,
		length = root.Size.Z,
		headKey = -1,
		braking = nil,
	}
	local headColour = LIGHTS.head.color
	local front = Vector3.new(0, 0, -LIGHTS.head.forward)
	local headNames = if counts.head >= 2 then { { "HeadL" }, { "HeadR" } } else { { "HeadL", "HeadR" } }
	for index = 1, math.min(counts.head, #headNames) do
		local point = lampPoint(root, lamps, headNames[index])
			or Vector3.new(if counts.head >= 2 then (index * 2 - 3) * half.X * 0.6 else 0, floor + 2, -half.Z)
		table.insert(rig.head, newLight(root, rig, "HeadBeam", headColour, counts.shadows))
		table.insert(rig.headOrigins, point + front)
	end
	if counts.tail > 0 then
		local point = lampPoint(root, lamps, { "TailL", "TailR" }) or Vector3.new(0, floor + 2, half.Z)
		point += Vector3.new(0, 0, LIGHTS.tail.back)
		rig.tail = newLight(root, rig, "TailBeam", LIGHTS.tail.color, false)
		rig.tailOrigin = point
		rig.tailHeight = math.max(point.Y - floor, 0.3)
	end
	return rig
end

-- Shows the rig for this frame: `on` lights the beams (night and lamps on),
-- `braking` swaps the tail to the brake beam, `mph` picks low/high beam.
function RoadLights.apply(rig: Rig, on: boolean, braking: boolean, mph: number)
	local key = if rig.tier == "remote" then 0 else math.floor(math.clamp(math.abs(mph), 0, 200) / 5)
	if key ~= rig.headKey then
		rig.headKey = key
		local beam = RoadLights.headBeam(key * 5, rig.tier)
		for index, light in rig.head do
			setBeam(light, beam)
			aim(light.Parent :: Attachment, rig.headOrigins[index], beam.pitch, -1)
		end
	end
	for _, light in rig.head do
		light.Enabled = on
	end
	local tail = rig.tail
	if tail then
		if braking ~= rig.braking then
			rig.braking = braking
			local beam = RoadLights.tailBeam(rig.tailHeight, rig.length, braking)
			setBeam(tail, beam)
			aim(tail.Parent :: Attachment, rig.tailOrigin, beam.pitch, 1)
		end
		tail.Enabled = on
	end
end

-- Removes every instance the rig created. Never yields.
function RoadLights.destroy(rig: Rig)
	for _, attachment in rig.attachments do
		attachment:Destroy()
	end
	table.clear(rig.attachments)
	table.clear(rig.head)
	rig.tail = nil
end

return RoadLights
