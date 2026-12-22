--!strict
--[[
	BaySounds — what the garage lets the player hear before buying: a siren set
	or a horn for a moment, and the engine revved once with the parts and the
	exhaust voicing that are on the car now.

		local sounds = BaySounds.new(def)
		sounds.item("siren", itemId, style)
		sounds.siren(setId, style)
		sounds.rev(tuning, style)
		sounds.step(dt)      every frame
		sounds.stop()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Sirens = require(Shared.Config.Sirens)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Voicing = require(Shared.Audio.Voicing)

local Controllers = script.Parent.Parent:WaitForChild("Controllers")
local AudioController = require(Controllers.AudioController)
local EngineVoice = require(Controllers.Audio.EngineVoice)

local BaySounds = {}

BaySounds.SAMPLE_SECONDS = 3 -- siren and horn
-- The rev: { until second, throttle, rpm at the end as a share of idle..redline }
BaySounds.REV = {
	{ 0.35, 0, 0 },
	{ 0.95, 1, 0.97 },
	{ 1.45, 1, 1 }, -- held on the limiter
	{ 2.5, 0, 0.2 }, -- lets go: the overrun pops
	{ 2.85, 1, 0.75 },
	{ 4.2, 0, 0 },
}

type Style = { [string]: string }
export type Sounds = {
	item: (slot: string, itemId: string, style: Style) -> (),
	siren: (setId: string?, style: Style) -> (),
	rev: (tuning: { [string]: number }, style: Style) -> (),
	step: (dt: number) -> (),
	stop: () -> (),
	isRevving: () -> boolean,
}

-- Throttle and rpm share `t` seconds into the rev; nil when it is over. Pure.
function BaySounds.revAt(t: number): (number?, number)
	local from, start = 0, 0
	for _, phase in BaySounds.REV do
		if t < phase[1] then
			return phase[2], start + (phase[3] - start) * (t - from) / (phase[1] - from)
		end
		from, start = phase[1], phase[3]
	end
	return nil, 0
end

function BaySounds.new(def: VehicleCatalog.VehicleDef): Sounds
	local sample: AudioController.LoopHandle? = nil
	local tone: AudioEqualizer? = nil
	local left = 0
	local voice: EngineVoice.Voice? = nil
	local clock = 0
	local engine = def.chassis.engine
	local sounds = {} :: any

	function sounds.stop()
		if sample then
			sample.destroy()
			sample = nil
		end
		if tone then
			tone:Destroy()
			tone = nil
		end
		if voice then
			EngineVoice.destroy(voice)
			voice = nil
		end
	end

	local function play(sound: string?, pitch: number, low: number, high: number)
		sounds.stop()
		if not sound or not AudioController.isAvailable(sound) then
			return
		end
		local eq = Instance.new("AudioEqualizer")
		eq.Name = "SampleTone"
		eq.LowGain, eq.HighGain = low, high
		eq.Parent = AudioController.root()
		local wire = Instance.new("Wire")
		wire.SourceInstance = eq
		wire.TargetInstance = AudioController.busInput("siren") :: AudioFader
		wire.Parent = eq
		local handle = AudioController.play2D(sound, "siren", eq)
		handle.setPitch(pitch)
		handle.play()
		sample, tone, left = handle, eq, BaySounds.SAMPLE_SECONDS
	end

	function sounds.siren(setId: string?, style: Style)
		local sound, speed = Sirens.soundFor(setId, "wail")
		local voicing = Voicing.siren(style)
		play(sound, speed * voicing.speed, voicing.low, voicing.high)
	end

	function sounds.item(slot: string, itemId: string, style: Style)
		local item = Customization.getItem(itemId)
		local visual: { [string]: any } = if item and item.visual then item.visual else {}
		if slot == "siren" then
			sounds.siren(visual.siren, style)
		elseif slot == "horn" then
			play(Sirens.hornSound(visual.horn), 1, 0, 0)
		end
	end

	function sounds.rev(tuning: { [string]: number }, style: Style)
		sounds.stop()
		clock = 0
		voice = EngineVoice.new(
			def.id,
			def.audio,
			engine.idle,
			engine.redline,
			def.topSpeed,
			nil,
			tuning,
			Voicing.exhaust(style)
		)
	end

	function sounds.isRevving(): boolean
		return voice ~= nil
	end

	function sounds.step(dt: number)
		if sample then
			left -= dt
			if left <= 0 then
				sounds.stop()
			end
		end
		local running = voice
		if running then
			clock += dt
			local throttle, share = BaySounds.revAt(clock)
			if not throttle then
				sounds.stop()
				return
			end
			EngineVoice.setDrive(
				running,
				engine.idle + (engine.redline - engine.idle) * share,
				throttle,
				1,
				false,
				engine.redline
			)
			EngineVoice.step(running, dt)
		end
	end
	return sounds :: Sounds
end

return BaySounds
