--!strict
--[[
	CarEffects — speed sounds of the player's own car (Config/AudioMix.ROAD):
	wind, tyre roar, wet-road spray, tyre squeal and skid, suspension thumps
	and impacts. All 2D on the effects bus (the car is right behind the
	camera); loops are created once when the player sits, one-shots pooled.

	Inputs each step: DriveState (speed, slip, grounded, handbrake), the
	chassis' vertical speed (thumps), workspace attribute Wetness (0..1) and
	the reverb zone (tunnels: less wind, more roar). Does not yield.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMath = require(Shared.Audio.AudioMath)
local AudioMix = require(Shared.Config.AudioMix)
local Types = require(Shared.Types)

local AudioController = require(script.Parent.Parent.AudioController)

local CarEffects = {}

type Handle = AudioController.LoopHandle

export type Effects = {
	loops: { [string]: Handle },
	lastVertical: number?,
	wasGrounded: boolean,
	airSpeed: number,
	thumpCooldown: number,
	thumpIndex: number,
	levels: { [string]: number }, -- last volume per loop (tests, report)
}

local LOOPS = { "wind", "roar", "wet", "squeal", "skid" }

-- Loops for the local car (those not uploaded are skipped).
function CarEffects.new(): Effects
	local fx: Effects = {
		loops = {},
		lastVertical = nil,
		wasGrounded = true,
		airSpeed = 0,
		thumpCooldown = 0,
		thumpIndex = 1,
		levels = {},
	}
	for _, key in LOOPS do
		local config = (AudioMix.ROAD :: any)[key]
		local handle = AudioController.play2D(config.sound, "effects")
		if not handle.isNull then
			handle.setVolume(0)
			handle.play()
			fx.loops[key] = handle
		end
	end
	return fx
end

local function set(fx: Effects, key: string, volume: number, pitch: number)
	fx.levels[key] = volume
	local handle = fx.loops[key]
	if handle then
		handle.setVolume(volume)
		handle.setPitch(pitch)
	end
end

local function wetness(): number
	local value = Workspace:GetAttribute("Wetness")
	return if type(value) == "number" then math.clamp(value, 0, 1) else 0
end

-- A suspension thump at `strength` 0..1 (alternating samples).
local function thump(fx: Effects, strength: number)
	local config = AudioMix.ROAD.thump
	if fx.thumpCooldown > 0 or strength <= 0 then
		return
	end
	fx.thumpCooldown = config.cooldown
	local id = config.sounds[fx.thumpIndex]
	fx.thumpIndex = fx.thumpIndex % #config.sounds + 1
	AudioController.playOneShot(id, "effects", 0.35 + 0.65 * strength, 0.9 + 0.2 * (1 - strength))
end

--[[
	Advances the effects by `dt` seconds. `vertical` is the chassis' vertical
	speed in studs/s (nil when unknown).
]]
function CarEffects.step(fx: Effects, state: Types.DriveState, vertical: number?, dt: number)
	local road = AudioMix.ROAD
	local speed = math.abs(state.speed)
	local wet = wetness()
	local zone = AudioMix.REVERB[AudioController.getZone()]
	local muffle = (if zone then zone.muffle else 0) * AudioController.zoneAmount()
	local grounded = state.grounded

	local wind = road.wind
	local windShare = math.clamp(speed / wind.refSpeed, 0, 1.3)
	set(
		fx,
		"wind",
		AudioMath.speedCurve(speed, wind.refSpeed, wind.exponent, 1.3) * (1 - wind.tunnel * muffle),
		AudioMath.lerp(wind.pitchLow, wind.pitchHigh, math.min(windShare, 1))
	)

	local roar = road.roar
	local roarShare = math.clamp(speed / roar.refSpeed, 0, 1)
	local roarLevel = 0
	if grounded and speed > 1 then
		roarLevel = (roar.floor + (1 - roar.floor) * AudioMath.speedCurve(speed, roar.refSpeed, roar.exponent, 1.2))
			* (1 - roar.wetCut * wet)
			* (1 + roar.tunnelBoost * muffle)
	end
	set(fx, "roar", roarLevel, AudioMath.lerp(roar.pitchLow, roar.pitchHigh, roarShare))

	local spray = road.wet
	local wetLevel = if grounded then wet * AudioMath.speedCurve(speed, spray.refSpeed, spray.exponent, 1.2) else 0
	set(fx, "wet", wetLevel, AudioMath.lerp(spray.pitchLow, spray.pitchHigh, math.clamp(speed / spray.refSpeed, 0, 1)))

	local squeal = road.squeal
	local slip = math.clamp(state.slip, 0, 1)
	local squealLevel = 0
	if grounded and speed > 3 then
		squealLevel = AudioMath.smooth01((slip - squeal.slipStart) / (squeal.slipFull - squeal.slipStart))
			* (1 - squeal.wetCut * wet)
	end
	set(fx, "squeal", squealLevel, AudioMath.lerp(squeal.pitchLow, squeal.pitchHigh, slip) * (0.95 + 0.1 * roarShare))

	local skid = road.skid
	local skidLevel = 0
	if grounded and speed > 2 then
		local fromSlip = AudioMath.smooth01((slip - skid.slipStart) / (skid.slipFull - skid.slipStart))
		local fromBrake = if state.handbrake then skid.handbrake else 0
		skidLevel = math.max(fromSlip, fromBrake) * math.clamp(1 - speed / skid.maxSpeed, 0.3, 1)
	end
	set(fx, "skid", skidLevel, 0.9 + 0.2 * math.clamp(speed / skid.maxSpeed, 0, 1))

	-- suspension: landings and sudden upward jolts
	fx.thumpCooldown = math.max(0, fx.thumpCooldown - dt)
	local config = road.thump
	if vertical then
		if not grounded then
			fx.airSpeed = math.min(fx.airSpeed, vertical)
		end
		if grounded and not fx.wasGrounded then
			local fall = -fx.airSpeed
			thump(fx, math.clamp((fall - config.minJolt) / (config.fullJolt - config.minJolt), 0, 1))
			fx.airSpeed = 0
		elseif grounded and fx.lastVertical then
			local jolt = vertical - (fx.lastVertical :: number)
			if jolt > config.minJolt then
				thump(fx, math.clamp((jolt - config.minJolt) / (config.fullJolt - config.minJolt), 0.05, 1))
			end
		end
		fx.lastVertical = vertical
	end
	if grounded then
		fx.airSpeed = 0
	end
	fx.wasGrounded = grounded
end

-- An impact of the local car at `speed` studs/s (VehicleController.Impact).
function CarEffects.impact(speed: number)
	local config = AudioMix.ROAD.impact
	local id = config.light
	if speed >= config.heavyAt then
		id = config.heavy
	elseif speed >= config.mediumAt then
		id = config.medium
	end
	local volume = math.clamp(0.5 + speed / (config.heavyAt * 2), 0.5, 1)
	AudioController.playOneShot(id, "effects", volume, 0.95 + 0.1 * math.random())
end

-- Stops and destroys every loop.
function CarEffects.destroy(fx: Effects)
	for _, handle in fx.loops do
		handle.destroy()
	end
	table.clear(fx.loops)
end

return CarEffects
