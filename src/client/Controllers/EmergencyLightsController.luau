--!strict
--[[
	EmergencyLightsController — animates emergency lights and road lamps of
	every vehicle on this client (ARCHITECTURE §6.2: rendered client-side
	from attributes, never replicated per flash).

	Tracks models tagged PlayerVehicle (stage from the `LightStage`
	attribute) and models tagged `EmergencyLights` (AI police; stage 3 unless
	they set `LightStage`). Each frame it evaluates the car's pattern
	(Config/LightPatterns, set from the `LightPattern` attribute) at
	workspace:GetServerTimeNow() plus a per-vehicle phase, so every client
	shows the same flash. Light modules switch between Neon + OnColor and
	their dark lens; Vehicle/SpillLights adds short-range PointLights (two on
	the player's own car, one on others, a glow sprite each at night) that
	flash on nearby surfaces, only for the nearest vehicles and never with
	reduced flashing.
	Head, tail, brake and reverse lamps follow the car's velocity (and the
	local driver's brake input); the driver's turn signals follow the
	`TurnSignal` attribute, other hazards and the headlamp wig-wag come from
	the pattern. At night Vehicle/RoadLights adds the white pool ahead and the
	red pool behind: the full set on the player's own car, a cheaper one on
	the nearest few others. Look values: Config/VehicleLooks. Streaming-safe:
	models may appear, change (applyLoadout) or vanish at any time;
	per-vehicle state lives in a Trove.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local LightPatterns = require(Shared.Config.LightPatterns)
local Trove = require(Shared.Core.Trove)
local Units = require(Shared.Core.Units)
local VehicleLooks = require(Shared.Config.VehicleLooks)
local RoadLights = require(Shared.Vehicle.RoadLights)
local SpillLights = require(Shared.Vehicle.SpillLights)
local TurnSignal = require(Shared.Vehicle.TurnSignal)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local EmergencyLightsController = { Priority = 60 }

EmergencyLightsController.EMERGENCY_TAG = "EmergencyLights"
EmergencyLightsController.NEAR = 350 -- studs: full-rate updates
EmergencyLightsController.FAR = 900 -- studs: beyond this lights are left dark
EmergencyLightsController.FAR_INTERVAL = 4 -- frames between updates past NEAR
EmergencyLightsController.MAX_LIT_VEHICLES = VehicleLooks.Spill.maxLitVehicles -- vehicles that get spill lights
EmergencyLightsController.BRAKE_DECEL = RoadLights.BRAKE_DECEL
-- Set by tests (or a settings screen) to force reduced flashing on/off.
EmergencyLightsController.reducedOverride = nil :: boolean?

local Attr = GameConfig.VehicleAttributes

type Module = {
	part: BasePart,
	channel: string,
	on: Color3,
	alt: Color3,
	off: Color3,
	offMaterial: Enum.Material,
	side: string,
}
type Lamp = { part: BasePart, kind: string, name: string, on: Color3, off: Color3, offMaterial: Enum.Material }

type Tracked = {
	model: Model,
	trove: any,
	modules: { Module }?,
	lamps: { Lamp }?,
	state: { [BasePart]: number }, -- 0 off, 1 on (L colour), 2 on (alt colour)
	spill: SpillLights.Spill?,
	road: RoadLights.Rig?,
	isLocal: boolean,
	phase: number,
	lastSpeed: number,
	signal: string?, -- turn signal shown now, and since when
	signalAt: number,
	frame: number,
	emergency: boolean,
}

local tracked: { [Model]: Tracked } = {}
local frameCount = 0

export type LampInput = RoadLights.LampInput
export type LampState = RoadLights.LampState

-- Which road lamps are lit. Pure; never yields.
EmergencyLightsController.lampStates = RoadLights.lampStates

local function material(name: any, fallback: Enum.Material): Enum.Material
	if type(name) == "string" then
		local ok, value = pcall(function(): any
			return (Enum.Material :: any)[name]
		end)
		if ok and typeof(value) == "EnumItem" then
			return value :: Enum.Material
		end
	end
	return fallback
end

local function color(value: any, fallback: Color3): Color3
	return if typeof(value) == "Color3" then value else fallback
end

local function collect(entry: Tracked)
	local modules: { Module } = {}
	local lamps: { Lamp } = {}
	for _, d in entry.model:GetDescendants() do
		if d:IsA("BasePart") then
			local group = d:GetAttribute("Group")
			local kind = d:GetAttribute("LampKind")
			if type(group) == "string" then
				local side = (d:GetAttribute("Side") :: string?) or "L"
				local pos = (d:GetAttribute("Pos") :: string?) or side
				local index = (d:GetAttribute("Index") :: number?) or 1
				local on = color(d:GetAttribute("OnColor"), Color3.new(1, 1, 1))
				table.insert(modules, {
					part = d,
					channel = LightPatterns.channelOf(group, side, pos, index),
					on = on,
					alt = color(d:GetAttribute("AltColor"), on),
					off = color(d:GetAttribute("OffColor"), d.Color),
					offMaterial = Enum.Material.Glass,
					side = side,
				})
			elseif type(kind) == "string" then
				table.insert(lamps, {
					part = d,
					kind = kind,
					name = d.Name,
					on = color(d:GetAttribute("OnColor"), Color3.new(1, 1, 1)),
					off = color(d:GetAttribute("OffColor"), d.Color),
					offMaterial = material(d:GetAttribute("OffMaterial"), Enum.Material.SmoothPlastic),
				})
			end
		end
	end
	entry.modules = modules
	entry.lamps = lamps
	entry.state = {}
end

local function setPart(
	entry: Tracked,
	part: BasePart,
	value: number,
	on: Color3,
	alt: Color3,
	off: Color3,
	offMaterial: Enum.Material
)
	if entry.state[part] == value then
		return
	end
	entry.state[part] = value
	if value == 0 then
		part.Material = offMaterial
		part.Color = off
	else
		part.Material = Enum.Material.Neon
		part.Color = if value == 2 then alt else on
	end
end

local function destroySpill(entry: Tracked)
	if entry.spill then
		SpillLights.destroy(entry.spill)
		entry.spill = nil
	end
end

-- Builds, swaps or removes the road lights for `tier` (nil: none).
local function setRoad(entry: Tracked, tier: string?)
	local road = entry.road
	if road and road.tier == tier then
		return
	end
	if road then
		RoadLights.destroy(road)
		entry.road = nil
	end
	if tier then
		entry.road = RoadLights.build(entry.model, tier)
	end
end

local function ensureSpill(entry: Tracked): SpillLights.Spill?
	if entry.spill then
		return entry.spill
	end
	local modules = entry.modules
	if not modules then
		return nil
	end
	local hosts: { BasePart } = {}
	for _, side in { "L", "R" } do
		for _, m in modules do
			if string.sub(m.channel, 1, 1) == side or (m.channel == "C" and #hosts == 0) then
				table.insert(hosts, m.part)
				break
			end
		end
	end
	local count = VehicleLooks.Spill.lights[if entry.isLocal then "local" else "remote"] or 1
	entry.spill = SpillLights.build(hosts, count, function(host: BasePart): number
		return RoadLights.heightAboveRoad(entry.model, host.CFrame.Position)
	end)
	return entry.spill
end

local function reduced(): boolean
	if EmergencyLightsController.reducedOverride ~= nil then
		return EmergencyLightsController.reducedOverride
	end
	return ProfileController.getSetting("reducedFlashing") == true
end

local function stageOf(entry: Tracked): number
	local stage = entry.model:GetAttribute(Attr.LightStage)
	if type(stage) == "number" then
		return stage
	end
	return if entry.emergency then 3 else 0
end

local function isNight(): boolean
	local t = Lighting.ClockTime
	return t < 6.5 or t > 18.25
end

-- Updates one vehicle at server time `now` (seconds); `lit` allows spill lights.
function EmergencyLightsController.updateVehicle(
	entry: Tracked,
	now: number,
	dt: number,
	lit: boolean,
	brakeInput: number?
)
	if not entry.modules then
		collect(entry)
	end
	local stage = stageOf(entry)
	local isReduced = reduced()
	local pattern = LightPatterns.get(entry.model:GetAttribute("LightPattern") :: string?, stage, isReduced)
	local frame = LightPatterns.frameAt(pattern, now, entry.phase)

	local anyL, anyR = false, false
	local colorL, colorR = Color3.new(1, 0, 0), Color3.new(0, 0, 1)
	for _, m in entry.modules :: { Module } do
		local on, leftColour = LightPatterns.isLit(frame, m.channel)
		local value = if not on then 0 elseif leftColour then 1 else 2
		setPart(entry, m.part, value, m.on, m.alt, m.off, m.offMaterial)
		if on then
			local shown = if value == 2 then m.alt else m.on
			if string.sub(m.channel, 1, 1) == "L" or (m.channel == "C" and leftColour) then
				anyL, colorL = true, shown
			elseif string.sub(m.channel, 1, 1) == "R" or m.channel == "C" then
				anyR, colorR = true, shown
			end
		end
	end

	if lit and stage > 0 and not isReduced then
		local spill = ensureSpill(entry)
		if spill then
			SpillLights.apply(spill, anyL, colorL, anyR, colorR, isNight())
		end
	else
		destroySpill(entry)
	end

	local root = entry.model.PrimaryPart
	local speed = 0
	if root then
		local ok, velocity = pcall(function(): Vector3
			return root.AssemblyLinearVelocity
		end)
		if ok then
			speed = velocity:Dot(root.CFrame.LookVector)
		end
	end
	local accel = if dt > 0 then (speed - entry.lastSpeed) / dt else 0
	entry.lastSpeed = speed
	local signal = entry.model:GetAttribute(Attr.TurnSignal) :: string?
	if signal == "off" then
		signal = nil
	end
	if signal ~= entry.signal then
		entry.signal, entry.signalAt = signal, now
	end
	local signalL: boolean?, signalR: boolean? = nil, nil
	if signal then
		signalL, signalR = TurnSignal.lit(signal, now - entry.signalAt)
	end
	local lamps = EmergencyLightsController.lampStates({
		speed = speed,
		accel = accel,
		night = isNight(),
		brakeInput = brakeInput,
		frame = frame,
		stage = stage,
		signalL = signalL,
		signalR = signalR,
	})
	for _, lamp in entry.lamps :: { Lamp } do
		local kind, name = lamp.kind, lamp.name
		local on = false
		if kind == "head" then
			on = if string.sub(name, -1) == "R" then lamps.headR else lamps.headL
		elseif kind == "tail" then
			on = lamps.tail
		elseif kind == "brake" then
			on = lamps.brake
		elseif kind == "reverse" then
			on = lamps.reverse
		elseif kind == "indicator" then
			local last = string.sub(name, -1)
			on = if last == "R" then lamps.indicatorR else lamps.indicatorL
		end
		setPart(entry, lamp.part, if on then 1 else 0, lamp.on, lamp.on, lamp.off, lamp.offMaterial)
	end
	if entry.road then
		RoadLights.apply(entry.road, lamps.tail, lamps.brake, Units.toMph(speed))
	end
end

local function untrack(instance: Instance)
	local entry = tracked[instance :: Model]
	if entry then
		tracked[instance :: Model] = nil
		destroySpill(entry)
		setRoad(entry, nil)
		entry.trove:Clean()
	end
end

local function track(instance: Instance, emergency: boolean)
	if not instance:IsA("Model") or tracked[instance] then
		return
	end
	local trove = Trove.new()
	local key =
		tostring(instance:GetAttribute(Attr.OwnerUserId) or instance:GetAttribute(Attr.Plate) or instance:GetFullName())
	local entry: Tracked = {
		model = instance,
		trove = trove,
		modules = nil,
		lamps = nil,
		state = {},
		spill = nil,
		road = nil,
		isLocal = false,
		phase = LightPatterns.phaseFor(key),
		lastSpeed = 0,
		signal = nil,
		signalAt = 0,
		frame = 0,
		emergency = emergency,
	}
	tracked[instance] = entry
	-- loadout changes rebuild light modules: recollect lazily
	local function dirty(d: Instance)
		if d:IsA("BasePart") and (d:GetAttribute("Group") ~= nil or d:GetAttribute("LampKind") ~= nil) then
			destroySpill(entry)
			setRoad(entry, nil) -- lamp positions may have moved: rebuilt next frame
			entry.modules = nil
		end
	end
	trove:Add(instance.DescendantAdded:Connect(dirty))
	trove:Add(instance.DescendantRemoving:Connect(dirty))
end

-- Advances every tracked vehicle to server time `now` (seconds). Never yields.
function EmergencyLightsController.update(now: number, dt: number)
	frameCount += 1
	local cam = workspace.CurrentCamera
	local eye = if cam then cam.CFrame.Position else nil
	local localModel: Model? = nil
	local brakeInput: number? = nil
	local state = VehicleController.getState()
	if state then
		localModel, brakeInput = state.model, state.brake
	end
	-- nearest vehicles get spill lights
	local order: { { entry: Tracked, distance: number } } = {}
	for model, entry in tracked do
		local root = model.PrimaryPart
		if model.Parent == nil or root == nil then
			continue -- streamed out or not ready; keep tracking
		end
		local distance = if eye then (root.CFrame.Position - eye).Magnitude else 0
		table.insert(order, { entry = entry, distance = distance })
	end
	table.sort(
		order,
		function(a: { entry: Tracked, distance: number }, b: { entry: Tracked, distance: number }): boolean
			return a.distance < b.distance
		end
	)
	local night = isNight()
	local low = ProfileController.getSetting("graphicsLow") == true
	local lights = VehicleLooks.Lights
	local remoteLit = 0
	for rank, item in order do
		local entry = item.entry
		if item.distance > EmergencyLightsController.FAR then
			destroySpill(entry)
			setRoad(entry, nil)
			continue
		end
		local isLocal = entry.model == localModel
		if isLocal ~= entry.isLocal then
			entry.isLocal = isLocal
			destroySpill(entry) -- the own car gets more spill lights
		end
		-- road lights at night: the own car, then the nearest few others
		local tier: string? = nil
		if night and isLocal then
			tier = if low then "localLow" else "local"
		elseif night and remoteLit < lights.remoteMax and item.distance <= lights.remoteDistance then
			remoteLit += 1
			tier = "remote"
		end
		setRoad(entry, tier)
		entry.frame += 1
		local near = item.distance <= EmergencyLightsController.NEAR
		if near or entry.frame % EmergencyLightsController.FAR_INTERVAL == 0 then
			local step = if near then dt else dt * EmergencyLightsController.FAR_INTERVAL
			local lit = near and rank <= EmergencyLightsController.MAX_LIT_VEHICLES
			EmergencyLightsController.updateVehicle(
				entry,
				now,
				step,
				lit,
				if entry.model == localModel then brakeInput else nil
			)
		end
	end
end

-- The tracked entry for a model (tests and diagnostics).
function EmergencyLightsController.get(model: Model): Tracked?
	return tracked[model]
end

function EmergencyLightsController.Init(_self: any) end

function EmergencyLightsController.Start(_self: any)
	for _, entry in { { GameConfig.Tags.PlayerVehicle, false }, { EmergencyLightsController.EMERGENCY_TAG, true } } do
		local tag, emergency = entry[1] :: string, entry[2] :: boolean
		CollectionService:GetInstanceAddedSignal(tag):Connect(function(instance: Instance)
			track(instance, emergency)
		end)
		CollectionService:GetInstanceRemovedSignal(tag):Connect(untrack)
		for _, instance in CollectionService:GetTagged(tag) do
			track(instance, emergency)
		end
	end
	RunService.PreRender:Connect(function(dt: number)
		EmergencyLightsController.update(workspace:GetServerTimeNow(), dt)
	end)
end

return EmergencyLightsController
