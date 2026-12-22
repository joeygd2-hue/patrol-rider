--!strict
--[[
	DressingController — builds the client-only world dressing
	(World/Dressing: landmarks, billboards, district kits, parked cars,
	roadside life) near the camera, in slices, from pooled parts.

	  * Start creates an incremental builder; one generator phase runs per
	    frame until the set is complete (no long hitch at boot);
	  * units are what streams: each (cell, class) of the set — small /
	    medium / large, each with its own radius — and each landmark's far
	    (silhouette) and near (detail) halves;
	  * every DressingConfig.refreshInterval: units within their radius are
	    queued nearest first, built units beyond radius + hysteresis go back
	    to the pools;
	  * every frame: at most `instancesPerFrame` instances are created;
	  * at night: glow looks turn Neon, beams switch on, SurfaceGuis brighten
	    and a pool of `budget.lights` lights sits on the nearest items that
	    carry one; blinks (beacons, hazards, chevrons) and landmark animations
	    (wheel, rotors, searchlights) run at `animHz` within `animRadius`.

	Nothing here is replicated; the server never builds dressing.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Dressing = require(Shared.World.Dressing.Dressing)
local DressingAll = require(Shared.World.Dressing.All)
local DressingConfig = require(Shared.Config.DressingConfig)
local Instancer = require(Shared.World.Dressing.Instancer)
local Pieces = require(Shared.World.Dressing.Pieces)
local Signage = require(Shared.World.Dressing.Signage)
local Trove = require(Shared.Core.Trove)
local WorldData = require(Shared.World.WorldData)

local ParkedMeshes = require(script.Parent.Parent.CarMesh.ParkedMeshes)
local RoadPieces = require(script.Parent.Parent.CarMesh.RoadPieces)
local DecorController = require(script.Parent.DecorController)
local SkyView = require(script.Parent:WaitForChild("Environment"):WaitForChild("SkyView"))
local ProfileController = require(script.Parent.ProfileController)

type Item = Pieces.Item
type Built = Instancer.Built

type Unit = {
	id: string,
	items: { Item },
	centre: Vector3,
	reach: number, -- added to the camera distance test (landmark radius)
	class: "small" | "medium" | "large" | "skyline" | "far" | "near",
	landmark: Dressing.Landmark?,
	distance: number,
}

type Live = {
	unit: Unit,
	built: { Built },
	progress: number,
}

local DressingController = {
	Priority = 72,
}

local CFG = DressingConfig
local LOOKS = CFG.Looks
local trove = Trove.new()

local builder: Dressing.Builder? = nil
local set: Dressing.DressingSet? = nil
local inst: Instancer.Instancer? = nil
local units: { [string]: Unit } = {}
local landmarkUnits: { Unit } = {} -- landmarks and Beltway skyline cells (checked every pass)
local live: { [string]: Live } = {}
local modelled: { [string]: true } = {} -- units with road kit pieces (raised roads)
local queue: { Unit } = {}
local started = false
local refreshTimer = math.huge
local lightTimer = math.huge
local animTimer = 0
local detailTimer = 0
local night = false
local nightOverride: boolean? = nil
local lastFrameInstances = 0
local peakFrameInstances = 0

-- Built records needing per-frame or day/night work.
local glowing: { [Built]: true } = {}
local blinking: { [Built]: true } = {}
local lightCarriers: { [Built]: true } = {}
local guis: { [Built]: true } = {}
local beams: { [Built]: true } = {}
local animated: { [Built]: string } = {} -- built -> landmark id
local blinkState: { [Built]: boolean } = {}
local guiCount = 0

-- Light pool: lights move onto the nearest carriers.
local lightPool: { Light } = {}
local lightsAlive = 0
local lightOn: { [Built]: Light } = {}

local function isLow(): boolean
	return ProfileController.getSetting("graphicsLow") == true
end

local function radiusOf(class: string, low: boolean): number
	if class == "far" then
		return if low then CFG.lowLandmarkFar else CFG.landmarkFar
	elseif class == "near" then
		return if low then CFG.lowLandmarkNear else CFG.landmarkNear
	end
	local radii = (if low then CFG.lowRadius else CFG.radius) :: any
	return radii[class]
end

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function byDistanceDescending(a: Unit, b: Unit): boolean
	return a.distance > b.distance
end

local function clock(): number
	return workspace:GetServerTimeNow()
end

-- Units of a finished set: one per non-empty (cell, class), two per landmark.
local function indexUnits(current: Dressing.DressingSet)
	table.clear(units)
	table.clear(landmarkUnits)
	table.clear(modelled)
	local kit = RoadPieces.ready()
	for key, cell in current.cells do
		for _, class in { "small", "medium", "large", "skyline" } do
			local all = (cell :: any)[class] :: { Item }
			local items = if class == "skyline" then Pieces.version(all, kit) else all
			if #all > 0 then
				local id = `{key}:{class}`
				if #items < #all then
					modelled[id] = true
				end
				local unit: Unit = {
					id = id,
					items = items,
					centre = cell.centre,
					reach = 0,
					class = class :: any,
					distance = 0,
				}
				units[id] = unit
				if class == "skyline" then
					table.insert(landmarkUnits, unit)
				end
			end
		end
	end
	for _, landmark in current.landmarks do
		local far, near = {}, {}
		for _, item in landmark.items do
			table.insert(if item.near then near else far, item)
		end
		for _, pair in { { "far", far }, { "near", near } } do
			local class, items = pair[1] :: string, pair[2] :: { Item }
			if #items > 0 then
				local unit: Unit = {
					id = `{landmark.id}:{class}`,
					items = items,
					centre = Vector3.new(landmark.centre.X, 0, landmark.centre.Z),
					reach = landmark.radius,
					class = class :: any,
					landmark = landmark,
					distance = 0,
				}
				units[unit.id] = unit
				table.insert(landmarkUnits, unit)
			end
		end
	end
end

local function track(built: Built, landmark: Dressing.Landmark?)
	local item = built.item
	local look = LOOKS[item.look]
	if look and look.glow then
		glowing[built] = true
	end
	if item.blink or built.lamps then
		blinking[built] = true
	end
	if item.light then
		lightCarriers[built] = true
	end
	if built.gui then
		guis[built] = true
		guiCount += 1
	end
	if built.beam then
		beams[built] = true
	end
	if landmark and item.group then
		animated[built] = landmark.id
	end
end

local function untrack(built: Built)
	glowing[built] = nil
	blinking[built] = nil
	blinkState[built] = nil
	lightCarriers[built] = nil
	if guis[built] then
		guis[built] = nil
		guiCount -= 1
	end
	beams[built] = nil
	animated[built] = nil
	local light = lightOn[built]
	if light then
		light.Parent = nil
		lightOn[built] = nil
		table.insert(lightPool, light)
	end
end

local function release(id: string)
	local state = live[id]
	local instancer = inst
	if not state or not instancer then
		return
	end
	for _, built in state.built do
		untrack(built)
		instancer:release(built)
	end
	live[id] = nil
end

local function distanceTo(unit: Unit, flat: Vector3): number
	return math.max(0, (unit.centre - flat).Magnitude - unit.reach)
end

-- Re-plans which units should exist around `origin` (queue + releases).
local function refresh(origin: Vector3)
	local current = set
	if not current then
		return
	end
	local low = isLow()
	local flat = Vector3.new(origin.X, 0, origin.Z)
	for id, state in live do
		local unit = state.unit
		if distanceTo(unit, flat) > radiusOf(unit.class, low) + CFG.hysteresis or not units[id] then
			release(id)
		end
	end
	table.clear(queue)
	local function consider(unit: Unit)
		local distance = distanceTo(unit, flat)
		local state = live[unit.id]
		local unfinished = state == nil or state.progress <= #unit.items
		if unfinished and distance <= radiusOf(unit.class, low) then
			unit.distance = distance
			table.insert(queue, unit)
		end
	end
	local size = current.cellSize
	local reach = radiusOf("large", low)
	for cx = math.floor((origin.X - reach) / size), math.floor((origin.X + reach) / size) do
		for cz = math.floor((origin.Z - reach) / size), math.floor((origin.Z + reach) / size) do
			local key = Dressing.key(cx, cz)
			for _, class in { "small", "medium", "large" } do
				local unit = units[`{key}:{class}`]
				if unit then
					consider(unit)
				end
			end
		end
	end
	for _, unit in landmarkUnits do
		consider(unit)
	end
	table.sort(queue, byDistanceDescending)
end

-- Creates up to `budget` instances from the queue, nearest unit first.
local function buildSome(budget: number)
	local instancer = inst
	if not instancer then
		return
	end
	local made = 0
	while made < budget and #queue > 0 do
		local unit = queue[#queue]
		local state = live[unit.id]
		if not state then
			state = { unit = unit, built = {}, progress = 1 }
			live[unit.id] = state
		end
		local items = unit.items
		while made < budget and state.progress <= #items do
			local built = instancer:build(items[state.progress], night)
			track(built, unit.landmark)
			table.insert(state.built, built)
			made += built.count
			state.progress += 1
		end
		if state.progress > #items then
			queue[#queue] = nil
		end
	end
	lastFrameInstances = made
	peakFrameInstances = math.max(peakFrameInstances, made)
end

local function newLight(def: DressingConfig.LightDef): Light
	if def.kind == "Spot" then
		local spot = Instance.new("SpotLight")
		spot.Angle = def.angle or 90
		spot.Face = def.face or Enum.NormalId.Front
		spot.Range = def.range
		return spot
	end
	local point = Instance.new("PointLight")
	point.Range = def.range
	return point
end

local function configureLight(light: Light, def: DressingConfig.LightDef): Light
	local wantSpot = def.kind == "Spot"
	if light:IsA("SpotLight") ~= wantSpot then
		light:Destroy()
		light = newLight(def)
	end
	if light:IsA("SpotLight") then
		light.Angle = def.angle or 90
		light.Face = def.face or Enum.NormalId.Front
		light.Range = def.range
	elseif light:IsA("PointLight") then
		light.Range = def.range
	end
	light.Color = def.color
	light.Brightness = def.brightness
	light.Shadows = false
	light.Enabled = true
	return light
end

-- The attachment `drop` studs under a carrier's underside, in world space: a
-- light there shines up at it.
local function hook(carrier: BasePart, drop: number): Attachment
	local found = carrier:FindFirstChild("LightHook")
	if found and found:IsA("Attachment") then
		return found
	end
	local made = Instance.new("Attachment")
	made.Name = "LightHook"
	made.Position = carrier.CFrame:VectorToObjectSpace(Vector3.new(0, -drop - carrier.Size.Y / 2, 0))
	made.Parent = carrier
	return made
end

-- Moves the light pool onto the nearest carriers (night only).
local function updateLights(origin: Vector3)
	local cap = if isLow() then CFG.budget.lowLights else CFG.budget.lights
	local wanted: { { built: Built, distance: number } } = {}
	if night then
		for built in lightCarriers do
			local distance = (built.item.cframe.Position - origin).Magnitude
			if distance <= CFG.lightRadius then
				table.insert(wanted, { built = built, distance = distance })
			end
		end
		table.sort(
			wanted,
			function(a: { built: Built, distance: number }, b: { built: Built, distance: number }): boolean
				return a.distance < b.distance
			end
		)
	end
	local keep: { [Built]: true } = {}
	for index = 1, math.min(cap, #wanted) do
		keep[wanted[index].built] = true
	end
	for built, light in lightOn do
		if not keep[built] then
			light.Parent = nil
			lightOn[built] = nil
			table.insert(lightPool, light)
		end
	end
	for built in keep do
		if not lightOn[built] then
			local def = CFG.Lights[built.item.light :: string]
			local carrier = built.part
			if def and carrier then
				local light = table.remove(lightPool)
				if not light then
					if lightsAlive >= cap then
						continue
					end
					light = newLight(def)
					lightsAlive += 1
				end
				local configured = configureLight(light :: Light, def)
				configured.Parent = if def.drop then hook(carrier, def.drop) else carrier
				lightOn[built] = configured
			end
		end
	end
end

-- Day/night restyle of everything built.
local function applyNight(value: boolean)
	night = value
	for built in glowing do
		local part = built.part
		local look = LOOKS[built.item.look]
		if part and look and not blinking[built] then
			Instancer.applyLook(part, look, value)
		end
	end
	for built in guis do
		local gui = built.gui
		if gui then
			Signage.setNight(gui, value)
		end
	end
	for built in beams do
		local beam = built.beam
		if beam then
			beam.Enabled = value
		end
	end
	table.clear(blinkState)
end

local function setLamp(built: Built, on: boolean)
	local part = built.part
	if part then
		local look = LOOKS[built.item.look]
		if look then
			Instancer.applyLook(part, look, on)
		end
	end
end

-- Blinks and car lamps; `now` in server seconds.
local function updateBlinks(now: number)
	for built in blinking do
		local item = built.item
		local blink = item.blink and CFG.Blinks[item.blink]
		if blink then
			local on = (now * blink.hz + (item.phase or 0)) % 1 < blink.duty
			if blink.nightOnly and not night then
				on = false
			end
			if blinkState[built] ~= on then
				blinkState[built] = on
				setLamp(built, on)
			end
		end
		local lamps = built.lamps
		if lamps then
			local def = if item.car and item.car.police then CFG.Blinks.Police else CFG.Blinks.Hazard
			for _, lamp in lamps do
				local on = (now * def.hz + lamp.phase) % 1 < def.duty
				lamp.part.Color = if on then lamp.on else lamp.off
				lamp.part.Material = if on then lamp.onMaterial else lamp.offMaterial
			end
		end
	end
end

-- Landmark animations within animRadius.
local function updateAnims(now: number, origin: Vector3)
	local current = set
	if not current then
		return
	end
	local active: { [string]: { [string]: CFrame } } = {}
	local kinds: { [string]: { [string]: string } } = {}
	for _, landmark in current.landmarks do
		local flat = Vector3.new(origin.X, 0, origin.Z)
		local centre = Vector3.new(landmark.centre.X, 0, landmark.centre.Z)
		if (centre - flat).Magnitude - landmark.radius <= CFG.animRadius and #landmark.anims > 0 then
			local groups, groupKinds = {}, {}
			for _, anim in landmark.anims do
				local angle = (now * anim.rpm / 60 % 1) * math.pi * 2
				groups[anim.group] = anim.pivot * CFrame.Angles(angle, 0, 0) * anim.pivot:Inverse()
				groupKinds[anim.group] = anim.kind
			end
			active[landmark.id] = groups
			kinds[landmark.id] = groupKinds
		end
	end
	for built, landmarkId in animated do
		local groups = active[landmarkId]
		local group = built.item.group
		local motion = groups and group and groups[group]
		local part = built.part
		if motion and part and group then
			local base = built.item.cframe
			if kinds[landmarkId][group] == "orbit" then
				part.CFrame = base.Rotation + (motion * base).Position
			else
				part.CFrame = motion * base
			end
		end
	end
end

local function updateNight()
	local override = nightOverride
	local value: boolean = if override ~= nil then override else SkyView.isNight(clock())
	if value ~= night then
		applyNight(value)
	end
end

-- The road kit's meshes are ready: raised roads are built again with them.
local function useKit()
	Instancer.roadPieces = RoadPieces
	local current = set
	if not current then
		return
	end
	for id in modelled do
		release(id)
	end
	table.clear(queue)
	indexUnits(current)
	refreshTimer = math.huge
end

-- One frame of dressing work; driven by Heartbeat, exposed for tests. Does not yield.
function DressingController.update(dt: number)
	if started and not builder and not set then
		-- first frame after every Start: read the decor trees (read-only) so
		-- nothing of ours grows through a trunk
		builder = DressingAll.builder(WorldData.get().plan, DressingController.decorTrees())
	end
	local current = builder
	if current and not set then
		if current:step() then
			set = current.set
			indexUnits(current.set)
			refreshTimer = math.huge
		end
		return
	end
	if not set then
		return
	end
	local origin = cameraPosition()
	refreshTimer += dt
	if refreshTimer >= CFG.refreshInterval then
		refreshTimer = 0
		refresh(origin)
	end
	detailTimer += dt
	if detailTimer >= CFG.parked.detailInterval and inst then
		detailTimer = 0
		local low = isLow()
		inst:detail(
			origin,
			if low then CFG.parked.lowMeshRadius else CFG.parked.meshRadius,
			if low then CFG.parked.lowMeshCars else CFG.parked.meshCars
		)
	end
	buildSome(if isLow() then CFG.lowInstancesPerFrame else CFG.instancesPerFrame)
	lightTimer += dt
	if lightTimer >= CFG.lightInterval then
		lightTimer = 0
		updateNight()
		updateLights(origin)
	end
	animTimer += dt
	if animTimer >= 1 / CFG.animHz then
		animTimer = 0
		local now = clock()
		updateBlinks(now)
		updateAnims(now, origin)
	end
end

export type Stats = {
	ready: boolean,
	instances: number, -- dressing instances alive (parts, cars, guis, beams)
	pooled: number,
	units: number, -- units live
	queued: number,
	lights: number, -- lights parented to carriers
	lightsCreated: number,
	guis: number,
	lastFrame: number, -- instances created in the last update
	peakFrame: number,
	landmarksFar: number,
	landmarksNear: number,
	night: boolean,
}

-- Counts for tests and the debug overlay.
function DressingController.getStats(): Stats
	local count, far, near = 0, 0, 0
	for _, state in live do
		count += 1
		if state.unit.class == "far" then
			far += 1
		elseif state.unit.class == "near" then
			near += 1
		end
	end
	local lights = 0
	for _ in lightOn do
		lights += 1
	end
	local instancer = inst
	return {
		ready = set ~= nil,
		instances = if instancer then instancer.alive else 0,
		pooled = if instancer then instancer:pooled() else 0,
		units = count,
		queued = #queue,
		lights = lights,
		lightsCreated = lightsAlive,
		guis = guiCount,
		lastFrame = lastFrameInstances,
		peakFrame = peakFrameInstances,
		landmarksFar = far,
		landmarksNear = near,
		night = night,
	}
end

-- Trunk positions of DecorController's trees (empty before it has a set).
function DressingController.decorTrees(): { Vector3 }
	local trees: { Vector3 } = {}
	local decor = DecorController.getSet()
	if decor then
		for _, cell in decor.cells do
			for _, item in cell.all do -- listed in both versions of the roadside
				if item.kind == "TreeTrunk" then
					table.insert(trees, item.cframe.Position)
				end
			end
		end
	end
	return trees
end

-- The generated dressing set (nil until the builder finishes).
function DressingController.getSet(): Dressing.DressingSet?
	return set
end

-- Tests: force night (true), day (false) or follow the world clock (nil).
function DressingController.setNightOverride(value: boolean?)
	nightOverride = value
	lightTimer = math.huge
end

function DressingController.Init(_self: any) end

function DressingController.Start(_self: any)
	started = true
	local localFolder = Instance.new("Folder")
	localFolder.Name = "LocalDressing"
	localFolder.Parent = workspace
	inst = Instancer.new(localFolder)
	Instancer.meshCar = ParkedMeshes.template
	RoadPieces.whenReady(useKit)
	trove:Add(localFolder)
	trove:Add(RunService.Heartbeat:Connect(DressingController.update))
end

return DressingController
