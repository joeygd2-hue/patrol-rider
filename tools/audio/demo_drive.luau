-- Drives the game's EngineModel (from the built place) through a scripted run
-- and prints the mix of every frame as JSON for tools/audio/demo.py.
--   lune run tools/audio/demo_drive.luau <car id> <idle> <redline> <seconds in 1st> <stage 0..4>
-- Run: idle, floored launch in 1st, two upshifts at the redline, the limiter
-- in 3rd, then a long lift.

local process = require("@lune/process")
local serde = require("@lune/serde")
local stdio = require("@lune/stdio")
local Env = require("../../tests/harness/Env")

local id, idle, redline, first, stage =
	process.args[1],
	tonumber(process.args[2]),
	tonumber(process.args[3]),
	tonumber(process.args[4]),
	tonumber(process.args[5])

local env = Env.new({ side = "client" })
local EngineAudio = env.require("ReplicatedStorage/Shared/Config/EngineAudio")
local EngineModel = env.require("ReplicatedStorage/Shared/Audio/EngineModel")
local AudioManifest = env.require("ReplicatedStorage/Shared/Config/AudioManifest")

local _, profile = EngineAudio.resolve(id, nil)
local tune = EngineAudio.tune(profile, { exhaust = stage, turbo = stage, engine = stage })
local layers, ids = {}, {}
for _, layer in EngineAudio.LAYERS do
	local sound = EngineAudio.soundId(profile.bank, layer)
	table.insert(ids, sound)
	table.insert(layers, { kind = EngineAudio.LAYER_KIND[layer], ref = AudioManifest[sound].refRpm })
end

local RATE = 120
local state = EngineModel.new(idle, 7)
local frames = {}
local rpm, gear, shiftLeft, limiterLeft, time, lifted = idle, 1, 0, 0.8, 0, 0
while true do
	local dt = 1 / RATE
	time += dt
	local throttle, shifting = 0, false
	if time < 1.3 then
		rpm = idle
	elseif lifted > 0 then
		lifted += dt
		rpm = math.max(idle, rpm - (redline - idle) * 0.24 * dt)
	elseif shiftLeft > 0 then
		throttle, shifting = 1, true
		shiftLeft -= dt
		if shiftLeft <= 0 then
			rpm = redline * profile.shiftDrop
		end
	else
		throttle = 1
		local seconds = first * ({ 1, 1.25, 1.6 })[gear]
		rpm = math.min(redline, rpm + (redline - idle) / seconds * dt * (if gear == 1 then 1 else 0.45))
		if rpm >= redline then
			if gear < 3 then
				gear += 1
				shiftLeft = 0.17
			else
				limiterLeft -= dt
				if limiterLeft <= 0 then
					lifted = dt
				end
			end
		end
	end
	local mix = EngineModel.step(
		state,
		profile,
		layers,
		{ rpm = rpm, throttle = throttle, gear = gear, shifting = shifting, idle = idle, redline = redline },
		dt,
		tune.induction,
		tune.inductionLevel,
		tune
	)
	table.insert(frames, {
		gains = table.clone(mix.gains),
		pitches = table.clone(mix.pitches),
		level = mix.level,
		rpm = mix.rpm,
		load = mix.load,
		limiter = mix.limiter,
		inductionGain = mix.inductionGain,
		inductionPitch = mix.inductionPitch,
		events = table.clone(mix.events),
	})
	if lifted > 2.6 or time > 20 then
		break
	end
end
stdio.write(serde.encode("json", {
	id = id,
	profile = profile.id,
	bank = profile.bank,
	stage = stage,
	rate = RATE,
	ids = ids,
	tune = tune,
	limiterHz = profile.limiterHz,
	eqSplit = EngineAudio.EQ_SPLIT,
	popVolume = EngineAudio.POP_VOLUME,
	blowoffVolume = EngineAudio.TURBO.blowoffVolume,
	limiterDuty = EngineAudio.LIMITER.duty,
	frames = frames,
}))
