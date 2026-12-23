--!strict
--[[
	Mixer — the client's audio graph (Config/AudioMix has the picture and the
	numbers). Owned by AudioController; other modules go through it.

	  buses        AudioFader "Bus_<name>"; gain = user volume x LEVEL_DB x ducks
	  world        engine / effects / siren buses and the 3D listener mix here;
	               it feeds master directly and through the reverb send
	  master       -> AudioCompressor "Glue" -> AudioLimiter "Limiter" -> output
	  3D groups    AudioPlayers -> AudioFader (gain) [-> AudioFilter] ->
	               AudioEmitter on a part, heard by our AudioListener on the
	               camera (AudioMix.INTERACTION_GROUP)

	Does not yield. Instances are created once (graph) or per group (on
	approach), never per frame.
]]

local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local AudioMath = require(Shared.Audio.AudioMath)
local AudioMix = require(Shared.Config.AudioMix)

local Mixer = {}

export type Group = {
	bus: string,
	part: BasePart,
	gain: AudioFader,
	filter: AudioFilter?,
	emitter: AudioEmitter,
	head: Wire, -- from the gain to what follows
	tone: AudioEqualizer?,
	volume: number,
	instances: { Instance },
	destroyed: boolean,
}

local root: Folder? = nil
local faders: { [string]: AudioFader } = {}
local world: AudioFader? = nil
local reverbSend: AudioFader? = nil
local reverb: AudioReverb? = nil
local listener: AudioListener? = nil
local listenerWire: Wire? = nil
local userVolume: { [string]: number } = {}
local duckSources: { [string]: boolean } = {}
local manualDuck: { [string]: { [string]: number? } } = {} -- source -> bus -> factor
local duckValue: { [string]: number } = {}
local groups: { [string]: { [Group]: boolean } } = {}
local zone = "open"
local sendValue = 0
local sendIdle = 0
local cabins: { [string]: AudioFilter } = {} -- "engine" / "outside"
local cabinTarget, cabinValue = 0, 0

for _, bus in AudioMix.BUSES do
	userVolume[bus] = AudioMix.DEFAULT_USER_VOLUME
	duckValue[bus] = 1
	groups[bus] = {}
end

local function wire(source: Instance, target: Instance, parent: Instance, targetName: string?): Wire
	local w = Instance.new("Wire")
	w.SourceInstance = source
	w.TargetInstance = target
	if targetName then
		w.TargetName = targetName
	end
	w.Parent = parent
	return w
end

-- The duck factor a bus is heading for: the product of every active source.
local function duckTarget(bus: string): number
	local factor = 1
	for source, active in duckSources do
		if active then
			local entry = AudioMix.DUCK[source]
			if entry and entry[bus] then
				factor *= entry[bus]
			end
		end
	end
	for _, buses in manualDuck do
		local value = buses[bus]
		if value then
			factor *= value
		end
	end
	return factor
end

-- Effective gain of a bus (user volume x mix level x duck), without master.
function Mixer.busGain(bus: string): number
	return (userVolume[bus] or 1) * AudioMath.dbToGain(AudioMix.LEVEL_DB[bus] or 0) * (duckValue[bus] or 1)
end

local function groupGain(group: Group): number
	local gain = group.volume * Mixer.busGain(group.bus)
	if not AudioMix.OWN_LISTENER then
		gain *= Mixer.busGain("master") -- the default listener bypasses our master bus
	end
	return gain
end

local function applyBus(bus: string)
	local fader = faders[bus]
	if fader then
		fader.Volume = Mixer.busGain(bus)
	end
	for group in groups[bus] or {} do
		group.gain.Volume = groupGain(group)
	end
	if bus == "master" and not AudioMix.OWN_LISTENER then
		for other, set in groups do
			if other ~= "master" then
				for group in set do
					group.gain.Volume = groupGain(group)
				end
			end
		end
	end
end

local function attachListener()
	local current = listener
	local camera = Workspace.CurrentCamera
	if not current or not camera or not AudioMix.OWN_LISTENER then
		return
	end
	if current.Parent ~= camera then
		current.Parent = camera
	end
end

-- Builds the graph once (idempotent) and returns the root folder.
function Mixer.root(): Folder
	local existing = root
	if existing and existing.Parent then
		return existing
	end
	local container = Instance.new("Folder")
	container.Name = "PatrolriderAudio"
	local output = Instance.new("AudioDeviceOutput")
	output.Name = "Output"
	output.Parent = container
	local limiter = Instance.new("AudioLimiter")
	limiter.Name = "Limiter"
	limiter.MaxLevel = AudioMix.LIMITER.maxLevel
	limiter.Release = AudioMix.LIMITER.release
	limiter.Parent = container
	local glue = Instance.new("AudioCompressor")
	glue.Name = "Glue"
	glue.Threshold = AudioMix.COMPRESSOR.threshold
	glue.Ratio = AudioMix.COMPRESSOR.ratio
	glue.Attack = AudioMix.COMPRESSOR.attack
	glue.Release = AudioMix.COMPRESSOR.release
	glue.MakeupGain = AudioMix.COMPRESSOR.makeupGain
	glue.Parent = container
	local master = Instance.new("AudioFader")
	master.Name = "Bus_master"
	master.Parent = container
	wire(master, glue, container)
	wire(glue, limiter, container)
	wire(limiter, output, container)
	faders.master = master

	local worldFader = Instance.new("AudioFader")
	worldFader.Name = "World"
	worldFader.Parent = container
	wire(worldFader, master, container)
	world = worldFader
	local send = Instance.new("AudioFader")
	send.Name = "ReverbSend"
	send.Volume = 0
	send.Parent = container
	local room = Instance.new("AudioReverb")
	room.Name = "Reverb"
	room.DryLevel = -80 -- wet only: the dry signal already reaches master
	room.WetLevel = 0
	room.Bypass = true
	room.Parent = container
	wire(worldFader, send, container)
	wire(send, room, container)
	wire(room, master, container)
	reverbSend = send
	reverb = room
	for _, path in { "engine", "outside" } do
		local shelf = Instance.new("AudioFilter")
		shelf.Name = "Cabin_" .. path
		shelf.FilterType = Enum.AudioFilterType.HighShelf
		shelf.Frequency = AudioMix.CABIN.hz
		shelf.Gain = 0
		shelf.Bypass = true
		shelf.Parent = container
		wire(shelf, worldFader, container)
		cabins[path] = shelf
	end

	for _, bus in AudioMix.BUSES do
		if bus ~= "master" then
			local fader = Instance.new("AudioFader")
			fader.Name = "Bus_" .. bus
			fader.Parent = container
			local into: Instance = if not AudioMix.WORLD_BUSES[bus] then master else cabins[bus] or cabins.outside
			wire(fader, into, container)
			faders[bus] = fader
		end
	end
	if AudioMix.OWN_LISTENER then
		local ear = Instance.new("AudioListener")
		ear.Name = "PatrolriderListener"
		ear.AudioInteractionGroup = AudioMix.INTERACTION_GROUP
		listener = ear
		listenerWire = wire(ear, cabins.outside, container)
		attachListener()
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(attachListener)
	end
	container.Parent = SoundService
	root = container
	for _, bus in AudioMix.BUSES do
		applyBus(bus)
	end
	return container
end

-- The fader a 2D source of `bus` should be wired into (nil for unknown buses).
function Mixer.busInput(bus: string): AudioFader?
	Mixer.root()
	return faders[bus]
end

-- True for a bus the mixer knows.
function Mixer.hasBus(bus: string): boolean
	return userVolume[bus] ~= nil
end

-- User volume (0..1) of a bus.
function Mixer.setUserVolume(bus: string, volume: number)
	if userVolume[bus] == nil or volume ~= volume then
		return
	end
	userVolume[bus] = math.clamp(volume, 0, 1)
	if root then
		applyBus(bus)
	end
end

function Mixer.getUserVolume(bus: string): number
	return userVolume[bus] or 0
end

-- Turns a ducking source from AudioMix.DUCK on or off.
function Mixer.setDuckSource(source: string, active: boolean)
	duckSources[source] = active
end

-- A free-form duck: `source` scales `bus` by `factor` (1 removes it).
function Mixer.duck(source: string, bus: string, factor: number)
	local buses = manualDuck[source]
	if not buses then
		buses = {}
		manualDuck[source] = buses
	end
	if factor >= 1 then
		buses[bus] = nil
	else
		buses[bus] = math.clamp(factor, 0, 1)
	end
end

-- Current eased duck factor of a bus (tests, mix sheet).
function Mixer.duckValue(bus: string): number
	return duckValue[bus] or 1
end

-- A 3D emitter group on `part` for `bus`. `kind` picks the distance bounds
-- (AudioMix.EMITTER_BOUNDS); `lowpass` adds an air-absorption filter.
function Mixer.newGroup(part: BasePart, bus: string, kind: string, lowpass: boolean?): Group
	Mixer.root()
	local busName = if groups[bus] then bus else "effects"
	local gain = Instance.new("AudioFader")
	gain.Name = "Gain_" .. kind
	local emitter = Instance.new("AudioEmitter")
	emitter.Name = "Emitter_" .. kind
	local bounds = AudioMix.EMITTER_BOUNDS[kind] or AudioMix.EMITTER_BOUNDS.effects
	emitter.DistanceAttenuationMode = Enum.DistanceAttenuationMode.InverseTapered
	emitter.DistanceAttenuationBounds = NumberRange.new(bounds[1], bounds[2])
	if AudioMix.OWN_LISTENER then
		emitter.AudioInteractionGroup = AudioMix.INTERACTION_GROUP
	end
	local instances: { Instance } = { gain, emitter }
	local head: Wire
	local filter: AudioFilter? = nil
	gain.Parent = part
	emitter.Parent = part
	if lowpass then
		local f = Instance.new("AudioFilter")
		f.Name = "Air_" .. kind
		f.FilterType = Enum.AudioFilterType.Lowpass12dB
		f.Frequency = AudioMix.AIR.nearHz
		f.Parent = part
		table.insert(instances, f)
		head = wire(gain, f, part)
		table.insert(instances, head)
		table.insert(instances, wire(f, emitter, part))
		filter = f
	else
		head = wire(gain, emitter, part)
		table.insert(instances, head)
	end
	local group: Group = {
		bus = busName,
		part = part,
		gain = gain,
		filter = filter,
		emitter = emitter,
		head = head,
		tone = nil,
		volume = 1,
		instances = instances,
		destroyed = false,
	}
	groups[busName][group] = true
	gain.Volume = groupGain(group)
	return group
end

-- Sets a group's own volume (multiplied by its bus gain).
function Mixer.setGroupVolume(group: Group, volume: number)
	if group.destroyed then
		return
	end
	group.volume = math.clamp(volume, 0, 10)
	group.gain.Volume = groupGain(group)
end

-- Tone of a group in decibels, low / mid / high. The equaliser is only made for
-- a group that needs one.
function Mixer.setGroupTone(group: Group, low: number, mid: number, high: number)
	if group.destroyed then
		return
	end
	local tone = group.tone
	if not tone then
		if low == 0 and mid == 0 and high == 0 then
			return
		end
		local made = Instance.new("AudioEqualizer")
		made.Name = "Tone"
		made.Parent = group.part
		local after = wire(made, group.head.TargetInstance :: Instance, group.part)
		group.head.TargetInstance = made
		table.insert(group.instances, made)
		table.insert(group.instances, after)
		group.tone = made
		tone = made
	end
	local eq = tone :: AudioEqualizer
	eq.LowGain, eq.MidGain, eq.HighGain = low, mid, high
end

-- Destroys a group and everything wired into it that lives on its part.
function Mixer.destroyGroup(group: Group)
	if group.destroyed then
		return
	end
	group.destroyed = true
	groups[group.bus][group] = nil
	for index = #group.instances, 1, -1 do
		group.instances[index]:Destroy()
	end
end

-- Number of live 3D groups (tests, budgets).
function Mixer.groupCount(): number
	local count = 0
	for _, set in groups do
		for _ in set do
			count += 1
		end
	end
	return count
end

-- Selects a reverb preset (AudioMix.REVERB); the send eases toward it in step.
function Mixer.setZone(name: string)
	if AudioMix.REVERB[name] == nil or name == zone then
		return
	end
	zone = name
	local preset = AudioMix.REVERB[name]
	local room = reverb
	if room and preset.send > 0 then
		room.DecayTime = preset.decay
		room.EarlyDelayTime = preset.early
		room.LateDelayTime = preset.late
		room.Density = preset.density
		room.Diffusion = preset.diffusion
		room.HighCutFrequency = preset.highCut
		room.LowShelfGain = preset.lowShelfGain
		room.Bypass = false
		sendIdle = 0
	end
end

function Mixer.getZone(): string
	return zone
end

-- 0..1: how far the reverb send has eased toward the current zone (wind and
-- tyre muffling read this).
function Mixer.zoneAmount(): number
	local target = AudioMix.REVERB[zone].send
	if target <= 0 then
		return 0
	end
	return math.clamp(sendValue / target, 0, 1)
end

-- Heard from inside the car (cockpit view) or from outside.
function Mixer.setCabin(inside: boolean)
	cabinTarget = if inside then 1 else 0
end

local function stepCabin(dt: number)
	if cabinValue == cabinTarget then
		return
	end
	local value = cabinValue + (cabinTarget - cabinValue) * (1 - math.exp(-AudioMix.CABIN.rate * dt))
	cabinValue = if math.abs(value - cabinTarget) < 1e-3 then cabinTarget else value
	for path, shelf in cabins do
		shelf.Gain = cabinValue * (if path == "engine" then AudioMix.CABIN.engine else AudioMix.CABIN.outside)
		shelf.Bypass = cabinValue == 0
	end
end

-- Eases ducks, the cabin and the reverb send. `dt` seconds; does not yield.
function Mixer.step(dt: number)
	for bus, current in duckValue do
		local target = duckTarget(bus)
		if current ~= target then
			local rate = if target < current then AudioMix.DUCK_ATTACK else AudioMix.DUCK_RELEASE
			local nextValue = current + (target - current) * (1 - math.exp(-rate * dt))
			if math.abs(nextValue - target) < 1e-3 then
				nextValue = target
			end
			duckValue[bus] = nextValue
			if root then
				applyBus(bus)
			end
		end
	end
	stepCabin(dt)
	local target = AudioMix.REVERB[zone].send
	if sendValue ~= target then
		sendValue += (target - sendValue) * (1 - math.exp(-AudioMix.REVERB_FADE * dt))
		if math.abs(sendValue - target) < 1e-3 then
			sendValue = target
		end
		local send = reverbSend
		if send then
			send.Volume = sendValue
		end
	end
	local room = reverb
	if room and sendValue <= 0 and not room.Bypass then
		sendIdle += dt
		if sendIdle > 2 then
			room.Bypass = true -- no CPU for the reverb on open road
		end
	end
end

-- The listener this mixer created (nil with OWN_LISTENER = false).
function Mixer.listener(): AudioListener?
	return listener
end

-- Internal handles for tests.
function Mixer.debug(): { world: AudioFader?, send: AudioFader?, reverb: AudioReverb?, listenerWire: Wire? }
	return { world = world, send = reverbSend, reverb = reverb, listenerWire = listenerWire }
end

return Mixer
