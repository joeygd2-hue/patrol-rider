--!strict
--[[
	SuspectEffectsController — what the fleeing car itself shows of its moves:
	tyre smoke and squeal while it brakes, swerves or loses control. The HUD
	names the move (PursuitUiController), the car confirms it.

	Follows the suspect of the pursuit this player is attached to: the move
	comes from PursuitController (server packets), the pose from
	TrafficController. One invisible anchored part carries two emitters and
	one sound, so nothing is parented to the pooled traffic models.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Types = require(Shared.Types)
local AudioController = require(script.Parent.AudioController)
local DispatchController = require(script.Parent.DispatchController)
local PursuitController = require(script.Parent.PursuitController)
local TrafficController = require(script.Parent.TrafficController)

local SuspectEffectsController = { Priority = 76 }

-- How much each move works the tyres, 0..1.
SuspectEffectsController.MOVES = {
	brake = { smoke = 1, squeal = 1 },
	slip = { smoke = 1, squeal = 1 },
	swipe = { smoke = 0.6, squeal = 0.8 },
	exit = { smoke = 0.5, squeal = 0.8 },
	juke = { smoke = 0.35, squeal = 0.6 },
	cut = { smoke = 0.25, squeal = 0.5 },
} :: { [string]: { smoke: number, squeal: number } }

local TEXTURE = "rbxasset://textures/particles/smoke_main.dds"
local RATE = 55 -- particles per second and wheel at full smoke
local REAR = 5.5 -- studs from the car's middle to the rear axle
local TRACK = 2.6 -- studs from the centre line to a rear wheel
local MIN_SPEED = 25 -- studs/s: a slow car neither smokes nor squeals
local FADE = 9 -- 1/s
local SOUND = "tire_skid"

local rig: Part? = nil
local emitters: { ParticleEmitter } = {}
local sound: AudioController.LoopHandle? = nil
local squeal = 0

-- Smoke and squeal (0..1) the suspect shows for this HUD state. Pure.
function SuspectEffectsController.effort(hud: Types.PursuitHud?, speed: number): (number, number)
	if not hud or not hud.moveNow or not hud.move or speed < MIN_SPEED then
		return 0, 0
	end
	local move = SuspectEffectsController.MOVES[hud.move]
	if not move then
		return 0, 0
	end
	return move.smoke, move.squeal
end

local function smoke(parent: Part, x: number): ParticleEmitter
	local at = Instance.new("Attachment")
	at.Position = Vector3.new(x, 0.4, REAR)
	at.Parent = parent
	local particles = Instance.new("ParticleEmitter")
	particles.Name = "TyreSmoke"
	particles.Texture = TEXTURE
	particles.Color = ColorSequence.new(Color3.fromRGB(214, 214, 218))
	particles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.6), NumberSequenceKeypoint.new(1, 8) })
	particles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(0.3, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	particles.Lifetime = NumberRange.new(0.7, 1.3)
	particles.Speed = NumberRange.new(2, 6)
	particles.SpreadAngle = Vector2.new(35, 35)
	particles.Rotation = NumberRange.new(0, 360)
	particles.RotSpeed = NumberRange.new(-60, 60)
	particles.Drag = 2
	particles.Acceleration = Vector3.new(0, 3, 0)
	particles.LightInfluence = 1
	particles.Rate = 0
	particles.Parent = at
	return particles
end

local function build(): Part
	local part = Instance.new("Part")
	part.Name = "SuspectEffects"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(1, 1, 1)
	emitters = { smoke(part, -TRACK), smoke(part, TRACK) }
	part.Parent = workspace
	rig = part
	sound = AudioController.attachLoop(part, SOUND, "effects")
	return part
end

local function clear()
	if rig then
		if sound then
			sound.destroy()
		end
		rig:Destroy()
		rig, sound, squeal = nil, nil, 0
		emitters = {}
	end
end

-- Per-frame driver. `dt` seconds; does not yield.
function SuspectEffectsController.step(dt: number)
	local hud = PursuitController.getTarget()
	local incident = if hud and hud.mode == "pursuit" then DispatchController.getActive() else nil
	local car = if incident and incident.suspectCarId then TrafficController.getCar(incident.suspectCarId) else nil
	if not car then
		clear()
		return
	end
	local part = rig or build()
	part.CFrame = car.cframe
	local smokeNow, squealNow = SuspectEffectsController.effort(hud, car.speed)
	for _, emitter in emitters do
		emitter.Rate = smokeNow * RATE
	end
	squeal += (squealNow - squeal) * (1 - math.exp(-FADE * dt))
	local loop = sound
	if loop and not loop.isNull then
		if squeal > 0.02 then
			loop.setVolume(squeal)
			loop.setPitch(0.9 + 0.2 * squeal)
			if not loop.isPlaying() then
				loop.play()
			end
		elseif loop.isPlaying() then
			loop.stop()
		end
	end
end

function SuspectEffectsController.Start(_self: any)
	RunService.PreRender:Connect(SuspectEffectsController.step)
end

return SuspectEffectsController
