--!strict
--[[
	Rain — streak particles around the camera (note 16) and road splashes.

	Two emitters: a dense near box (part LocalRain, emitter Rain) and a wide
	far box (LocalRainFar, off on graphicsLow), both moved ahead of the camera
	by its velocity (WorldConfig.Rain.lead) so a fast car drives into the
	streaks instead of past them. Streaks are soft dots stretched along their
	velocity (VelocityParallel with negative Squash), lit by nearby lights.
	Splashes (LocalSplash) scale with wetness. Everything is created on the
	first rain and kept.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local WorldConfig = require(Shared.Config.WorldConfig)

local RAIN = WorldConfig.Rain

local Rain = {}

local nearPart: Part? = nil
local farPart: Part? = nil
local nearEmitter: ParticleEmitter? = nil
local farEmitter: ParticleEmitter? = nil
local splashEmitter: ParticleEmitter? = nil
local lastCamera: Vector3? = nil
local splashRay = RaycastParams.new()
splashRay.FilterType = Enum.RaycastFilterType.Exclude
splashRay.IgnoreWater = true

-- Where the near and far emitter boxes go for a camera at `cameraCFrame`
-- moving at `velocity` (studs/s). Pure.
function Rain.placement(cameraCFrame: CFrame, velocity: Vector3): (Vector3, Vector3)
	local speed = velocity.Magnitude
	local lead = if speed > RAIN.maxLeadSpeed then velocity.Unit * RAIN.maxLeadSpeed else velocity
	local position = cameraCFrame.Position
	local ahead = position + lead * RAIN.lead
	local look = cameraCFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local near = Vector3.new(ahead.X, position.Y + RAIN.nearHeight, ahead.Z)
	local far = Vector3.new(ahead.X, position.Y + RAIN.farHeight, ahead.Z) + flat * RAIN.farAhead
	return near, far
end

local function emitterPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	part.CFrame = CFrame.new(0, 60, 0)
	return part
end

local function streaks(parent: Part): ParticleEmitter
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "Rain"
	particles.Texture = RAIN.texture
	particles.EmissionDirection = Enum.NormalId.Bottom
	particles.Orientation = Enum.ParticleOrientation.VelocityParallel
	particles.Speed = RAIN.speed
	particles.Lifetime = RAIN.lifetime
	particles.Size = NumberSequence.new(RAIN.size)
	particles.Squash = NumberSequence.new(RAIN.squash)
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, RAIN.transparency),
		NumberSequenceKeypoint.new(1, math.min(RAIN.transparency + 0.15, 1)),
	})
	particles.Color = ColorSequence.new(RAIN.color)
	particles.LightEmission = RAIN.lightEmission
	particles.LightInfluence = 1
	particles.SpreadAngle = Vector2.new(3, 3)
	particles.Acceleration = Vector3.new(0, -40, 0)
	particles.Rate = 0
	particles.Enabled = true
	particles.Parent = parent
	return particles
end

local function ensure(owner: { Add: (any, Instance) -> any })
	if nearEmitter and (nearEmitter :: ParticleEmitter).Parent then
		return
	end
	local near = emitterPart("LocalRain", RAIN.nearBox)
	nearEmitter = streaks(near)
	near.Parent = workspace
	nearPart = near
	owner:Add(near)

	local far = emitterPart("LocalRainFar", RAIN.farBox)
	farEmitter = streaks(far)
	far.Parent = workspace
	farPart = far
	owner:Add(far)

	local splashPart = emitterPart("LocalSplash", Vector3.new(120, 0.2, 120))
	local splash = Instance.new("ParticleEmitter")
	splash.Name = "Splash"
	splash.Texture = RAIN.splashTexture
	splash.Shape = Enum.ParticleEmitterShape.Box
	splash.EmissionDirection = Enum.NormalId.Top
	splash.Speed = NumberRange.new(2, 5)
	splash.Lifetime = NumberRange.new(0.2, 0.3)
	splash.Size = NumberSequence.new(0.4, 1.2)
	splash.Transparency = NumberSequence.new(0.5, 1)
	splash.Color = ColorSequence.new(Color3.fromRGB(200, 206, 214))
	splash.LightInfluence = 1
	splash.Rate = 0
	splash.Enabled = true
	splash.Parent = splashPart
	splashPart.Parent = workspace
	splashEmitter = splash
	owner:Add(splashPart)
end

-- Rates for rain amount `rain` (0..1): near, far.
function Rain.rates(rain: number, lowGraphics: boolean): (number, number)
	if lowGraphics then
		return math.floor(rain * RAIN.lowRate), 0
	end
	return math.floor(rain * RAIN.rate), math.floor(rain * RAIN.rate * RAIN.farShare)
end

-- One update: emitter rates from the shown preset (`look.rain`, `look.wind`)
-- and wetness, emitter placement from the camera. `owner` keeps the created
-- parts (a Trove).
function Rain.update(look: Environment.LightingPreset, dt: number, lowGraphics: boolean, owner: any)
	local wetness = workspace:GetAttribute("Wetness")
	local wet = if typeof(wetness) == "number" then wetness else 0
	if look.rain > 0.02 then
		ensure(owner)
		local nearRate, farRate = Rain.rates(look.rain, lowGraphics)
		local fall = Vector3.new(look.wind.X, -40, look.wind.Z)
		for _, pair in { { nearEmitter, nearRate }, { farEmitter, farRate } } do
			local emitter = pair[1] :: ParticleEmitter?
			if emitter then
				emitter.Rate = pair[2] :: number
				emitter.Acceleration = fall
			end
		end
		local splash = splashEmitter
		if splash then
			splash.Rate = if lowGraphics then 0 else math.floor(RAIN.splashRate * wet * look.rain)
		end
	else
		for _, emitter in { nearEmitter, farEmitter, splashEmitter } do
			if emitter then
				(emitter :: ParticleEmitter).Rate = 0
			end
		end
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local cframe = camera.CFrame
	local position = cframe.Position
	local previous = lastCamera or position
	lastCamera = position
	local velocity = (position - previous) / math.max(dt, 1e-3)
	local near, far = nearPart, farPart
	if near and far then
		local nearAt, farAt = Rain.placement(cframe, velocity)
		near.CFrame = CFrame.new(nearAt)
		far.CFrame = CFrame.new(farAt)
		local splashPart = splashEmitter and (splashEmitter :: ParticleEmitter).Parent
		if splashPart and splashPart:IsA("BasePart") then
			local hit = workspace:Raycast(position, Vector3.new(0, -200, 0), splashRay)
			local roadY = if hit then hit.Position.Y else position.Y - 6
			splashPart.CFrame = CFrame.new(nearAt.X, roadY + 0.2, nearAt.Z)
		end
	end
end

return Rain
