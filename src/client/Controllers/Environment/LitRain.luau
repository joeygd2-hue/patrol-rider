--!strict
--[[
	LitRain — rain that reads at night where the light is (Studio
	2026-12-22 shot 04: no rain visible from the chase camera at night).

	The camera rain (Rain.luau) is lit by the scene, which at night leaves
	it nearly invisible. These emitters are self-lit (LightInfluence 0,
	Brightness) and placed only where light falls:

	  * LocalRainLit: a box in the local car's headlight pool, ahead of the
	    car's nose, led by the car's velocity; streaks start `head.height`
	    above the car and end at the road;
	  * LampRain (pool of `lamp.count`): one box under each of the nearest
	    street lamps ahead of the camera, in the lamp's light colour,
	    streak lifetime sized so they fall from the lamp head to the road.

	Night + rain only (WorldConfig.LitRain); graphicsLow uses fewer.
	Everything is created on first use and kept (pooled).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldConfig = require(ReplicatedStorage:WaitForChild("Shared").Config.WorldConfig)

local LIT = WorldConfig.LitRain
local LIGHTS = WorldConfig.Lights

export type LampSpot = { position: Vector3, roadY: number, kind: string }

type Slot = { part: Part, emitter: ParticleEmitter }

local LitRain = {}

local head: Slot? = nil
local lampSlots: { Slot } = {}
local chosen: { LampSpot } = {} -- scratch
local distances: { [LampSpot]: number } = {}
local lampTimer = math.huge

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
	part.CFrame = CFrame.new(0, -300, 0) -- above FallenPartsDestroyHeight
	return part
end

local function newSlot(name: string, size: Vector3, owner: any): Slot
	local part = emitterPart(name, size)
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "Rain"
	particles.Texture = WorldConfig.Rain.texture
	particles.EmissionDirection = Enum.NormalId.Bottom
	particles.Orientation = Enum.ParticleOrientation.VelocityParallel
	particles.Size = NumberSequence.new(LIT.size)
	particles.Squash = NumberSequence.new(LIT.squash)
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, LIT.transparency),
		NumberSequenceKeypoint.new(1, math.min(LIT.transparency + 0.2, 1)),
	})
	particles.LightInfluence = 0 -- self-lit: it stands for rain inside a light
	particles.LightEmission = LIT.lightEmission
	particles.SpreadAngle = Vector2.new(2, 2)
	particles.Rate = 0
	particles.Enabled = true
	particles.Parent = part
	part.Parent = workspace
	owner:Add(part)
	return { part = part, emitter = particles }
end

-- Lifetime range for streaks falling `height` studs at `speed`. Pure.
function LitRain.lifetime(height: number, speed: NumberRange): NumberRange
	local h = math.max(height, 1)
	return NumberRange.new(h / speed.Max, h / speed.Min)
end

-- Centre of the headlight-pool box for a car at `pivot` moving at
-- `velocity` (studs/s). Pure.
function LitRain.headPlacement(pivot: CFrame, velocity: Vector3): Vector3
	local look = pivot.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1)
	local centre = pivot.Position + flat * LIT.head.ahead + Vector3.new(velocity.X, 0, velocity.Z) * LIT.head.lead
	return Vector3.new(centre.X, pivot.Position.Y + LIT.head.height, centre.Z)
end

-- Up to `count` lamps within `range` of `origin` and not behind the camera
-- (`look`), nearest first, into `out`. Pure apart from `out`.
function LitRain.pickLamps(
	lamps: { LampSpot },
	origin: Vector3,
	look: Vector3,
	count: number,
	range: number,
	out: { LampSpot }
): { LampSpot }
	table.clear(out)
	table.clear(distances)
	if count <= 0 then
		return out
	end
	for _, lamp in lamps do
		local offset = lamp.position - origin
		local distance = offset.Magnitude
		if distance <= range and offset:Dot(look) > -10 then
			distances[lamp] = distance
			table.insert(out, lamp)
		end
	end
	table.sort(out, function(a: LampSpot, b: LampSpot): boolean
		return distances[a] < distances[b]
	end)
	for index = #out, count + 1, -1 do
		out[index] = nil
	end
	return out
end

local function updateHead(rain: number, low: boolean, wind: Vector3, car: Model?, owner: any)
	local slot = head
	if rain <= 0.02 or car == nil then
		if slot then
			slot.emitter.Rate = 0
		end
		return
	end
	if not slot then
		slot = newSlot("LocalRainLit", LIT.head.box, owner)
		head = slot
	end
	local s = slot :: Slot
	local pivot = (car :: Model):GetPivot()
	local root = (car :: Model).PrimaryPart
	local velocity = if root then root.AssemblyLinearVelocity else Vector3.zero
	local centre = LitRain.headPlacement(pivot, velocity)
	local look = pivot.LookVector
	s.part.CFrame = CFrame.lookAt(centre, centre + Vector3.new(look.X, 0, look.Z))
	local e = s.emitter
	e.Speed = LIT.head.speed
	e.Lifetime = LitRain.lifetime(LIT.head.height + 1, LIT.head.speed)
	e.Color = ColorSequence.new(LIT.head.color)
	e.Brightness = LIT.head.brightness
	e.Acceleration = Vector3.new(wind.X, 0, wind.Z)
	e.Rate = math.floor(rain * (if low then LIT.head.lowRate else LIT.head.rate))
end

local function updateLamps(rain: number, low: boolean, wind: Vector3, lamps: { LampSpot }, owner: any)
	local count = if rain <= 0.02 then 0 elseif low then LIT.lamp.lowCount else LIT.lamp.count
	local camera = workspace.CurrentCamera
	if camera and count > 0 then
		local cframe = camera.CFrame
		LitRain.pickLamps(lamps, cframe.Position, cframe.LookVector, count, LIT.lamp.range, chosen)
	else
		table.clear(chosen)
	end
	while #lampSlots < #chosen do
		table.insert(lampSlots, newSlot("LampRain", LIT.lamp.box, owner))
	end
	for index, slot in lampSlots do
		local lamp = chosen[index]
		if not lamp then
			slot.emitter.Rate = 0
			continue
		end
		local top = lamp.position.Y - 1.5 -- just under the lens
		slot.part.CFrame = CFrame.new(lamp.position.X, top, lamp.position.Z)
		local kind = LIGHTS.kinds[lamp.kind] or LIGHTS.kinds.sodium
		local e = slot.emitter
		e.Speed = LIT.lamp.speed
		e.Lifetime = LitRain.lifetime(top - lamp.roadY, LIT.lamp.speed)
		e.Color = ColorSequence.new(kind.light)
		e.Brightness = LIT.lamp.brightness
		e.Acceleration = Vector3.new(wind.X, 0, wind.Z)
		e.Rate = math.floor(rain * LIT.lamp.rate)
	end
end

-- One update. `rain` 0..1 (the shown preset's rain), `night` from the
-- clock, `lamps` the street lamps (EnvironmentController lamps), `car` the
-- local player's driven car or nil. `owner` keeps created parts (a Trove).
function LitRain.update(
	rain: number,
	wind: Vector3,
	dt: number,
	lowGraphics: boolean,
	night: boolean,
	lamps: { LampSpot },
	car: Model?,
	owner: any
)
	local amount = if night then rain else 0
	updateHead(amount, lowGraphics, wind, car, owner)
	lampTimer += dt
	if lampTimer >= LIT.lamp.interval or (amount <= 0.02 and #chosen > 0) then
		lampTimer = 0
		updateLamps(amount, lowGraphics, wind, lamps, owner)
	end
end

-- Emitters currently emitting (tests and the debug overlay): head, lamps.
function LitRain.active(): (boolean, number)
	local lampCount = 0
	for _, slot in lampSlots do
		if slot.emitter.Rate > 0 then
			lampCount += 1
		end
	end
	return head ~= nil and (head :: Slot).emitter.Rate > 0, lampCount
end

return LitRain
