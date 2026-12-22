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
	their dark lens; at most two PointLights per vehicle spill colour onto the
	road (with a glow sprite each at night), only for the nearest vehicles and
	never with reduced flashing.
	Head, tail, brake and reverse lamps follow the car's velocity (and the
	local driver's brake input); hazards and headlamp wig-wag come from the
	pattern. Streaming-safe: models may appear, change (applyLoadout) or
	vanish at any time; per-vehicle state lives in a Trove.
]]

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local LightPatterns = require(Shared.Config.LightPatterns)
local Trove = require(Shared.Core.Trove)
local ProfileController = require(script.Parent.ProfileController)
local VehicleController = require(script.Parent.VehicleController)

local EmergencyLightsController = { Priority = 60 }

EmergencyLightsController.EMERGENCY_TAG = "EmergencyLights"
EmergencyLightsController.NEAR = 350 -- studs: full-rate updates
EmergencyLightsController.FAR = 900 -- studs: beyond this lights are left dark
EmergencyLightsController.FAR_INTERVAL = 4 -- frames between updates past NEAR
EmergencyLightsController.MAX_LIT_VEHICLES = 6 -- vehicles that get spill lights
EmergencyLightsController.SPILL_RANGE = 24
EmergencyLightsController.SPILL_BRIGHTNESS = 3
EmergencyLightsController.GLOW_SIZE = 3 -- studs, night glow sprites
EmergencyLightsController.BRAKE_DECEL = 14 -- studs/s^2 of deceleration that lights the brakes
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
	spill: { PointLight }?,
	glow: { BillboardGui }?,
	phase: number,
	lastSpeed: number,
	frame: number,
	emergency: boolean,
}

local tracked: { [Model]: Tracked } = {}
local frameCount = 0

export type LampInput = {
	speed: number, -- signed forward speed, studs/s
	accel: number, -- forward acceleration, studs/s^2
	night: boolean,
	brakeInput: number?, -- local driver's brake pedal 0..1
	frame: { [string]: boolean },
	stage: number,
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

-- Which road lamps are lit. Pure; never yields.
function EmergencyLightsController.lampStates(input: LampInput): LampState
	local moving = math.abs(input.speed) > 1
	local head = input.night or moving
	local frame = input.frame
	local headL, headR = head, head
	if input.stage >= 3 and (frame.HL or frame.HR) then
		-- headlamp wig-wag
		headL, headR = frame.HL == true, frame.HR == true
	end
	local decelerating = moving
		and input.accel * (if input.speed > 0 then 1 else -1) < -EmergencyLightsController.BRAKE_DECEL
	return {
		headL = headL,
		headR = headR,
		tail = head,
		brake = (input.brakeInput or 0) > 0.1 or decelerating,
		reverse = input.speed < -0.5,
		indicatorL = frame.IL == true,
		indicatorR = frame.IR == true,
	}
end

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
		for _, light in entry.spill do
			light:Destroy()
		end
		entry.spill = nil
	end
	if entry.glow then
		for _, sprite in entry.glow do
			sprite:Destroy()
		end
		entry.glow = nil
	end
end

-- Night glow sprite on a light module (graphics library note 19): a
-- built-in soft dot, self-lit, sized in studs; bloom does the rest.
local function newGlow(host: BasePart): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "Glow"
	gui.Size = UDim2.fromScale(EmergencyLightsController.GLOW_SIZE, EmergencyLightsController.GLOW_SIZE)
	gui.LightInfluence = 0
	gui.AlwaysOnTop = false
	gui.MaxDistance = 1500
	gui.Enabled = false
	local image = Instance.new("ImageLabel")
	image.Name = "Dot"
	image.Size = UDim2.fromScale(1, 1)
	image.BackgroundTransparency = 1
	image.Image = "rbxasset://textures/glow.png"
	image.ImageTransparency = 0.25
	image.Parent = gui
	gui.Parent = host
	return gui
end

local function ensureSpill(entry: Tracked): { PointLight }?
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
	if #hosts == 0 then
		return nil
	end
	local lights: { PointLight } = {}
	local glows: { BillboardGui } = {}
	for _, host in hosts do
		table.insert(glows, newGlow(host))
		local light = Instance.new("PointLight")
		light.Name = "SpillLight"
		light.Range = EmergencyLightsController.SPILL_RANGE
		light.Brightness = EmergencyLightsController.SPILL_BRIGHTNESS
		light.Shadows = false
		light.Enabled = false
		light.Parent = host
		table.insert(lights, light)
	end
	entry.spill = lights
	entry.glow = glows
	return lights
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
			spill[1].Enabled = anyL or (#spill == 1 and anyR)
			spill[1].Color = if anyL then colorL else colorR
			if spill[2] then
				spill[2].Enabled = anyR
				spill[2].Color = colorR
			end
			local glow = entry.glow
			if glow then
				local night = isNight()
				for i, sprite in glow do
					local light = spill[i]
					sprite.Enabled = night and light ~= nil and light.Enabled
					local dot = sprite:FindFirstChild("Dot")
					if dot and dot:IsA("ImageLabel") and light then
						dot.ImageColor3 = light.Color
					end
				end
			end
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
	local lamps = EmergencyLightsController.lampStates({
		speed = speed,
		accel = accel,
		night = isNight(),
		brakeInput = brakeInput,
		frame = frame,
		stage = stage,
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
end

local function untrack(instance: Instance)
	local entry = tracked[instance :: Model]
	if entry then
		tracked[instance :: Model] = nil
		destroySpill(entry)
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
		glow = nil,
		phase = LightPatterns.phaseFor(key),
		lastSpeed = 0,
		frame = 0,
		emergency = emergency,
	}
	tracked[instance] = entry
	-- loadout changes rebuild light modules: recollect lazily
	local function dirty(d: Instance)
		if d:IsA("BasePart") and (d:GetAttribute("Group") ~= nil or d:GetAttribute("LampKind") ~= nil) then
			destroySpill(entry)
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
	for rank, item in order do
		local entry = item.entry
		if item.distance > EmergencyLightsController.FAR then
			destroySpill(entry)
			continue
		end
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
