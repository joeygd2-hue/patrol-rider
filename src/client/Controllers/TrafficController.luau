--!strict
--[[
	TrafficController — renders the server-simulated traffic locally.

	  * Keeps a Types.TrafficCarView per car from TrafficInit / Spawn /
	    Despawn / Flags (reliable) and TrafficSnapshot (unreliable buffers,
	    Traffic/TrafficCodec), tolerant of loss and reordering: each car keeps
	    its newest state by server time.
	  * Dead reckoning along the lane (speed + acceleration, capped
	    extrapolation) with a smoothly decaying correction offset; orientation
	    follows the lane and the lateral motion of lane changes.
	  * Pooled CivilianBuilder models in a local Workspace.Traffic folder,
	    assigned to the nearest cars (distance culling, low-graphics cap),
	    anchored and moved in bulk (workspace:BulkMoveTo) with their
	    AssemblyLinearVelocity set so the local car collides plausibly. Lamps
	    are driven only when the model has the named parts. Near cars whose
	    body type has a mesh pack swap to it (CarMesh/TrafficMeshes).
	  * Detects overlap with the local vehicle and reports ReportContact.

	API (docs/ARCHITECTURE.md §6.3): getCar, getCars, CarAdded, CarRemoved.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CivilianBuilder = require(Shared.Vehicle.CivilianBuilder)
local GameConfig = require(Shared.Config.GameConfig)
local Net = require(Shared.Core.Net)
local Signal = require(Shared.Core.Signal)
local TrafficCheck = require(Shared.Traffic.TrafficCheck)
local TrafficCodec = require(Shared.Traffic.TrafficCodec)
local TrafficConfig = require(Shared.Config.TrafficConfig)
local Types = require(Shared.Types)
local WorldData = require(Shared.World.WorldData)
local TrafficMeshes = require(script.Parent.Parent.CarMesh.TrafficMeshes)
local ProfileController = require(script.Parent.ProfileController)
local SkyView = require(script.Parent:WaitForChild("Environment"):WaitForChild("SkyView"))
local VehicleController = require(script.Parent.VehicleController)

local CLIENT = TrafficConfig.Client

type View = Types.TrafficCarView

type Render = {
	key: string,
	model: Model,
	parts: { BasePart },
	offsets: { CFrame },
	root: BasePart?,
	lamps: { [string]: { BasePart } },
	lampState: { [string]: boolean },
	simple: TrafficMeshes.Variant, -- the part-built car
	mesh: TrafficMeshes.Variant?, -- its mesh version, made when first needed
	isMesh: boolean, -- parts/offsets/lamps are the mesh version's
}

type State = {
	view: View,
	hasSnapshot: boolean,
	time: number, -- server time of the newest state
	laneId: number,
	s: number,
	lateral: number,
	speed: number,
	accel: number,
	lateralVelocity: number,
	flags: number,
	offset: Vector3, -- correction blended out over CorrectionTime
	rotation: CFrame, -- smoothed orientation (no translation)
	render: Render?,
	length: number,
	width: number,
	lastContact: number,
}

local TrafficController = {
	Priority = 60,
	CarAdded = Signal.new() :: Signal.Signal<View>,
	CarRemoved = Signal.new() :: Signal.Signal<number>,
}

local states: { [number]: State } = {}
local list: { View } = {}
local listIndex: { [number]: number } = {}
local pool: { [string]: { Render } } = {}
local folder: Folder? = nil
local cullTimer = 0
local graph: any = nil
local stats = { snapshots = 0, stale = 0, created = 0 }

local function getGraph(): any
	if not graph then
		graph = WorldData.get().graph
	end
	return graph
end

local function getFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local existing = workspace:FindFirstChild(GameConfig.Folders.Traffic)
	if existing and existing:IsA("Folder") then
		folder = existing
		return existing
	end
	local created = Instance.new("Folder")
	created.Name = GameConfig.Folders.Traffic
	created.Parent = workspace
	folder = created
	return created
end

-- View of one car (nil when unknown). Do not mutate.
function TrafficController.getCar(id: number): View?
	local state = states[id]
	return if state then state.view else nil
end

-- Every known car (array, do not mutate).
function TrafficController.getCars(): { View }
	return list
end

-- Counters for diagnostics and tests.
function TrafficController.getStats(): { [string]: number }
	local models = 0
	for _, state in states do
		if state.render then
			models += 1
		end
	end
	return { cars = #list, models = models, snapshots = stats.snapshots, stale = stats.stale, created = stats.created }
end

--------------------------------------------------------------------------
-- Models
--------------------------------------------------------------------------

local function acquire(info: Types.TrafficCarInfo): Render
	local key = info.body .. ":" .. info.color
	local bucket = pool[key]
	local render = bucket and table.remove(bucket)
	if render then
		render.model.Parent = getFolder()
		return render
	end
	local model = CivilianBuilder.build(info.body, info.color, info.plate)
	model.Name = "Traffic"
	model:AddTag(GameConfig.Tags.TrafficCar)
	local pivot = model:GetPivot()
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			table.insert(parts, descendant)
			local offset: CFrame = pivot:ToObjectSpace(descendant.CFrame)
			table.insert(offsets, offset)
		end
	end
	local lamps: { [string]: { BasePart } } = {}
	local lampNames: { [string]: { string } } = CLIENT.LampParts :: any
	for role, names in lampNames do
		local found: { BasePart } = {}
		for _, name in names do
			local part = model:FindFirstChild(name, true)
			if part and part:IsA("BasePart") then
				table.insert(found, part)
			end
		end
		if #found > 0 then
			lamps[role] = found
		end
	end
	stats.created += 1
	local created: Render = {
		key = key,
		model = model,
		parts = parts,
		offsets = offsets,
		root = model.PrimaryPart,
		lamps = lamps,
		lampState = {},
		simple = { parts = parts, offsets = offsets, lamps = lamps },
		mesh = nil,
		isMesh = false,
	}
	model.Parent = getFolder()
	return created
end

-- Swaps a car between its simple and its mesh version by distance. The
-- collider stays in both; only its look is switched off.
local function setDetail(render: Render, info: Types.TrafficCarInfo, distance: number, low: boolean)
	local wanted = TrafficMeshes.wanted(info.body, distance, render.isMesh, low)
	local root = render.root
	if wanted == render.isMesh or not root then
		return
	end
	if wanted and not render.mesh then
		local offset = render.model:GetPivot():ToObjectSpace(root.CFrame)
		render.mesh = TrafficMeshes.variant(info.body, info.color, info.plate, root, offset)
	end
	local nextVersion = if wanted then render.mesh else render.simple
	if not nextVersion then
		return
	end
	for _, part in render.parts do
		if part ~= root then
			part.Parent = nil
		end
	end
	for _, part in nextVersion.parts do
		if part ~= root then
			part.Parent = render.model
		end
	end
	root.LocalTransparencyModifier = if wanted then 1 else 0
	root.CastShadow = not wanted
	render.isMesh = wanted
	render.parts, render.offsets, render.lamps = nextVersion.parts, nextVersion.offsets, nextVersion.lamps
	render.lampState = {}
end

local function releaseRender(state: State)
	local render = state.render
	if not render then
		return
	end
	state.render = nil
	state.view.model = nil
	render.model.Parent = nil
	local bucket = pool[render.key]
	if not bucket then
		bucket = {}
		pool[render.key] = bucket
	end
	table.insert(bucket, render)
end

--------------------------------------------------------------------------
-- Cars
--------------------------------------------------------------------------

local function addCar(info: Types.TrafficCarInfo)
	local existing = states[info.id]
	if existing then
		existing.view.info = info
		return
	end
	local look = CivilianBuilder.describe(info.body, info.color)
	local view: View = {
		id = info.id,
		info = info,
		cframe = CFrame.new(),
		velocity = Vector3.zero,
		speed = 0,
		laneId = 0,
		speedLimit = 0,
		flags = TrafficCodec.flagsToTable(0),
		model = nil,
	}
	states[info.id] = {
		view = view,
		hasSnapshot = false,
		time = -math.huge,
		laneId = 0,
		s = 0,
		lateral = 0,
		speed = 0,
		accel = 0,
		lateralVelocity = 0,
		flags = 0,
		offset = Vector3.zero,
		rotation = CFrame.new(),
		render = nil,
		length = look.length,
		width = look.width,
		lastContact = -math.huge,
	}
	table.insert(list, view)
	listIndex[info.id] = #list
	TrafficController.CarAdded:Fire(view)
end

local function removeCar(id: number)
	local state = states[id]
	if not state then
		return
	end
	releaseRender(state)
	states[id] = nil
	local index = listIndex[id]
	local last = list[#list]
	list[index] = last
	listIndex[last.id] = index
	list[#list] = nil
	listIndex[id] = nil
	TrafficController.CarRemoved:Fire(id)
end

-- Predicted lane position of a state at server time `now`.
local function predict(state: State, now: number): (number, number, number, number)
	local dt = math.clamp(now - state.time, 0, CLIENT.MaxExtrapolation)
	local speed = state.speed
	local accel = state.accel
	local travel
	local newSpeed = speed + accel * dt
	if newSpeed < 0 then
		travel = if accel < 0 then speed * speed / (-2 * accel) else 0
		newSpeed = 0
	else
		travel = (speed + newSpeed) * 0.5 * dt
	end
	local g = getGraph()
	local laneId, s = state.laneId, state.s
	if travel > 0 then
		laneId, s = g:advance(laneId, s, travel)
	end
	local lateralShift = math.clamp(state.lateralVelocity * dt, -14, 14)
	-- lane changes converge on the lane centre: never overshoot it
	local lateral = state.lateral + lateralShift
	if state.lateral * lateral < 0 and math.abs(state.lateral) < 14 then
		lateral = 0
	end
	return laneId, s, lateral, newSpeed
end

local function poseOf(laneId: number, s: number, lateral: number, speed: number, lateralVelocity: number): CFrame
	local g = getGraph()
	local cframe = g:sampleCFrame(laneId, s, lateral)
	if math.abs(lateralVelocity) > 0.05 and speed > 1 then
		-- yaw into the lane change (positive lateral = right)
		cframe *= CFrame.Angles(0, -math.atan2(lateralVelocity, speed), 0)
	end
	return cframe
end

local function applyRecord(record: TrafficCodec.CarRecord, time: number)
	local state = states[record.id]
	if not state then
		return
	end
	if time <= state.time then
		stats.stale += 1 -- reordered or duplicated: keep the newer state
		return
	end
	local now = workspace:GetServerTimeNow()
	local previous: Vector3? = nil
	if state.hasSnapshot then
		local laneId, s, lateral, speed = predict(state, now)
		previous = poseOf(laneId, s, lateral, speed, state.lateralVelocity).Position + state.offset
	end
	state.time = time
	state.laneId = record.laneId
	state.s = record.s
	state.lateral = record.lateral
	state.speed = record.speed
	state.accel = record.accel
	state.lateralVelocity = record.lateralVelocity
	if record.flags ~= state.flags then
		state.flags = record.flags
		TrafficCodec.applyFlags(state.view.flags, record.flags)
	end
	local laneId, s, lateral, speed = predict(state, now)
	local fresh = poseOf(laneId, s, lateral, speed, record.lateralVelocity)
	if previous then
		local offset = previous - fresh.Position
		state.offset = if offset.Magnitude > CLIENT.SnapDistance then Vector3.zero else offset
	else
		state.offset = Vector3.zero
		state.rotation = fresh.Rotation
	end
	state.hasSnapshot = true
end

local function onSnapshot(packet: buffer)
	if typeof(packet) ~= "buffer" then
		return
	end
	local decoded = TrafficCodec.decode(packet)
	if not decoded then
		return
	end
	stats.snapshots += 1
	for _, record in decoded.cars do
		applyRecord(record, decoded.time)
	end
end

--------------------------------------------------------------------------
-- Frame update
--------------------------------------------------------------------------

local function focusPosition(): Vector3?
	local model = VehicleController.getModel()
	if model then
		return model:GetPivot().Position
	end
	local player = Players.LocalPlayer
	local character = player and player.Character
	if character and character.PrimaryPart then
		return character:GetPivot().Position
	end
	return nil
end

local function cull(focus: Vector3)
	local low = ProfileController.getSetting("graphicsLow") == true
	local cap = if low then CLIENT.MaxModelsLow else CLIENT.MaxModels
	local radius2 = CLIENT.RenderRadius * CLIENT.RenderRadius
	local candidates: { { id: number, d: number } } = {}
	for id, state in states do
		if state.hasSnapshot then
			local p = state.view.cframe.Position
			local d = (p - focus).Magnitude
			if d * d <= radius2 then
				table.insert(candidates, { id = id, d = d })
			end
		end
	end
	table.sort(candidates, function(a: { id: number, d: number }, b: { id: number, d: number }): boolean
		return a.d < b.d
	end)
	local keep: { [number]: number } = {} -- car id -> distance
	for index = 1, math.min(cap, #candidates) do
		keep[candidates[index].id] = candidates[index].d
	end
	for id, state in states do
		if not keep[id] then
			releaseRender(state)
		end
	end
	for id, distance in keep do
		local state = states[id]
		local render = state.render
		if not render then
			render = acquire(state.view.info)
			state.render = render
			state.view.model = (render :: Render).model
		end
		setDetail(render :: Render, state.view.info, distance, low)
	end
end

local moveParts: { BasePart } = {}
local moveCFrames: { CFrame } = {}

local function setLamp(render: Render, role: string, on: boolean)
	local parts = render.lamps[role]
	if not parts or render.lampState[role] == on then
		return
	end
	render.lampState[role] = on
	for _, part in parts do
		part.Material = if on then Enum.Material.Neon else Enum.Material.SmoothPlastic
	end
end

local function checkContact(state: State, now: number)
	local localModel = VehicleController.getModel()
	local root = localModel and localModel.PrimaryPart
	if not root then
		return
	end
	local mine = root.CFrame
	local theirs = state.view.cframe
	local delta = theirs.Position - mine.Position
	if delta.Magnitude > 30 or math.abs(delta.Y) > 10 then
		return
	end
	if now - state.lastContact < CLIENT.ContactCooldown then
		return
	end
	local size = root.Size
	local pad = CLIENT.ContactPadding
	local myLook, theirLook = mine.LookVector, theirs.LookVector
	local myFlat = Vector3.new(myLook.X, 0, myLook.Z)
	local theirFlat = Vector3.new(theirLook.X, 0, theirLook.Z)
	if myFlat.Magnitude < 1e-3 or theirFlat.Magnitude < 1e-3 then
		return
	end
	myFlat, theirFlat = myFlat.Unit, theirFlat.Unit
	local overlap = TrafficCheck.rectsOverlap(
		mine.Position.X,
		mine.Position.Z,
		myFlat.X,
		myFlat.Z,
		size.Z * 0.5 + pad,
		size.X * 0.5 + pad,
		theirs.Position.X,
		theirs.Position.Z,
		theirFlat.X,
		theirFlat.Z,
		state.length * 0.5 + pad,
		state.width * 0.5 + pad
	)
	if not overlap then
		return
	end
	state.lastContact = now
	local relative = (root.AssemblyLinearVelocity - state.view.velocity).Magnitude
	local kind = if state.view.info.suspect then "suspect" else "traffic"
	Net.fire("ReportContact", kind, state.view.id, math.clamp(relative, 0, 1000))
end

-- Advances rendering by dt seconds (PreRender). Does not yield.
function TrafficController.update(dt: number)
	local now = workspace:GetServerTimeNow()
	local decay = math.exp(-dt / CLIENT.CorrectionTime)
	local turn = 1 - math.exp(-CLIENT.TurnSmoothing * dt)
	local g = getGraph()
	-- the server's flag is right for the live day; a picked sky decides by itself
	local chosen: boolean? = if SkyView.choice() == "live" then nil else SkyView.isNight(now)
	local blinkOn = (os.clock() * CLIENT.IndicatorHz) % 1 < 0.5
	local count = 0
	for _, state in states do
		if state.hasSnapshot then
			local laneId, s, lateral, speed = predict(state, now)
			local target = poseOf(laneId, s, lateral, speed, state.lateralVelocity)
			state.offset *= decay
			state.rotation = state.rotation:Lerp(target.Rotation, turn)
			local cframe = CFrame.new(target.Position + state.offset) * state.rotation
			local view = state.view
			view.cframe = cframe
			view.speed = speed
			view.velocity = target.LookVector * speed
			view.laneId = laneId
			view.speedLimit = g:lane(laneId).speedLimit
			local render = state.render
			if render then
				for index, part in render.parts do
					count += 1
					moveParts[count] = part
					moveCFrames[count] = cframe * render.offsets[index]
				end
				local flags = view.flags
				setLamp(render, "Brake", flags.braking)
				setLamp(render, "Head", if chosen == nil then flags.headlights else chosen)
				setLamp(render, "Left", (flags.indicatorLeft or flags.hazards) and blinkOn)
				setLamp(render, "Right", (flags.indicatorRight or flags.hazards) and blinkOn)
				checkContact(state, os.clock())
			end
		end
	end
	for index = count + 1, #moveParts do
		moveParts[index] = nil
		moveCFrames[index] = nil
	end
	if count > 0 then
		workspace:BulkMoveTo(moveParts, moveCFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for _, state in states do
		local render = state.render
		if render and render.root then
			render.root.AssemblyLinearVelocity = state.view.velocity
		end
	end
	cullTimer -= dt
	if cullTimer <= 0 then
		cullTimer = CLIENT.CullInterval
		local focus = focusPosition()
		if focus then
			cull(focus)
		end
	end
end

function TrafficController.Init(_self: any)
	Net.on("TrafficInit", function(infos: { Types.TrafficCarInfo })
		local keep: { [number]: boolean } = {}
		for _, info in infos do
			keep[info.id] = true
			addCar(info)
		end
		for id in states do
			if not keep[id] then
				removeCar(id)
			end
		end
	end)
	Net.on("TrafficSpawn", function(info: Types.TrafficCarInfo)
		addCar(info)
	end)
	Net.on("TrafficDespawn", function(id: number)
		removeCar(id)
	end)
	Net.on("TrafficFlags", function(id: number, flags: number)
		local state = states[id]
		if state and type(flags) == "number" then
			state.flags = flags
			TrafficCodec.applyFlags(state.view.flags, flags)
		end
	end)
	Net.on("TrafficSnapshot", onSnapshot)
end

function TrafficController.Start(_self: any)
	getFolder()
	RunService.PreRender:Connect(function(dt: number)
		TrafficController.update(dt)
	end)
end

return TrafficController
