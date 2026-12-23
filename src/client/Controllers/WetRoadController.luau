--!strict
--[[
	WetRoadController — "emergency light on wet asphalt" without uploads
	(graphics note 09), and the light grey road by day, all local:

	  * road surfaces (tag RoadSurface) and markings (tag RoadMarking) darken
	    with the Workspace `Wetness` attribute and lighten with the daylight of
	    the sky shown (WorldConfig.RoadDay) in quantised steps, restyled a
	    few hundred parts per frame (never a burst on ~10,000 parts);
	  * a pool of soft reflections (beams on one holder part under
	    workspace.CurrentCamera): each lies on the road from the foot of one
	    of the nearest lit sources ahead of the camera to its mirror point
	    (Environment.reflection) — glowing street-light lenses
	    (EnvironmentController) and any Neon part tagged WetReflect (vehicle
	    tail lamps, lightbars). A few beams of different widths inside each
	    other, light added to the road, fading at both ends.

	graphicsLow keeps the look with fewer streaks at a lower rate.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Environment = require(Shared.World.Environment)
local GameConfig = require(Shared.Config.GameConfig)
local Trove = require(Shared.Core.Trove)
local WorldConfig = require(Shared.Config.WorldConfig)

local EnvironmentController = require(script.Parent.EnvironmentController)
local ProfileController = require(script.Parent.ProfileController)

type Surface = { part: BasePart, dry: Color3, factor: number, lift: Vector3, index: number }
export type Streak = { foot: Attachment, tip: Attachment, beams: { Beam }, shown: boolean, color: Color3 }
type Source = { position: Vector3, roadY: number, color: Color3, strength: number, distance: number }

local WetRoadController = {
	Priority = 65,
}

local WET = WorldConfig.Wet
local DAY = WorldConfig.RoadDay
local LIGHTS = WorldConfig.Lights
local trove = Trove.new()

local surfaces: { Surface } = {}
local surfaceOf: { [Instance]: Surface } = {}
local targetStep = 0 -- wetness
local dayStep = 0
local restyleCursor = 0 -- 0 = idle, else next surface index to restyle

local reflectors: { [BasePart]: boolean } = {}
local streaks: { Streak } = {}
local holder: BasePart? = nil -- carries the beams
local sourcePool: { Source } = {} -- reused records
local chosen: { Source } = {} -- scratch: sources picked this pass
local streakTimer = 0
local visibleStreaks = 0
-- raycasts from WetReflect parts hit only world geometry (Workspace.World)
local reflectorRay = RaycastParams.new()
reflectorRay.FilterType = Enum.RaycastFilterType.Include
reflectorRay.IgnoreWater = true
local worldFolder: Instance? = nil

local function wetness(): number
	local value = workspace:GetAttribute("Wetness")
	return if typeof(value) == "number" then value else 0
end

local function restyle(surface: Surface)
	surface.part.Color =
		Environment.wetColor(Environment.dayColor(surface.dry, surface.lift, dayStep), surface.factor, targetStep)
end

local function track(part: Instance, factor: number, lift: Vector3)
	if not part:IsA("BasePart") or surfaceOf[part] then
		return
	end
	local surface: Surface = { part = part, dry = part.Color, factor = factor, lift = lift, index = #surfaces + 1 }
	table.insert(surfaces, surface)
	surfaceOf[part] = surface
	if targetStep > 0 or dayStep > 0 then
		restyle(surface)
	end
end

local function untrack(part: Instance)
	local surface = surfaceOf[part]
	if not surface then
		return
	end
	surfaceOf[part] = nil
	local last = surfaces[#surfaces]
	surfaces[surface.index] = last
	last.index = surface.index
	surfaces[#surfaces] = nil
end

local function stepRestyle(budget: number)
	local index = restyleCursor
	local finish = math.min(#surfaces, index + budget - 1)
	while index <= finish do
		restyle(surfaces[index])
		index += 1
	end
	restyleCursor = if index > #surfaces then 0 else index
end

-- Transparency along a streak: nothing at the lamp's foot, strongest near the
-- mirror point, gone at the camera's end. One sequence per strength, kept.
local fades: { [number]: NumberSequence } = {}
local function fade(alpha: number): NumberSequence
	local key = math.round(alpha * 100)
	local known = fades[key]
	if not known then
		local a = key / 100
		known = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.25, 1 - a * 0.35),
			NumberSequenceKeypoint.new(0.7, 1 - a),
			NumberSequenceKeypoint.new(1, 1),
		})
		fades[key] = known
	end
	return known
end

local function attachment(name: string, parent: Instance): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.Parent = parent
	return made
end

local function ensureStreaks(count: number, parent: Instance)
	local base = holder
	if not base or base.Parent == nil then
		table.clear(streaks)
		local part = Instance.new("Part")
		part.Name = "WetReflections"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Size = Vector3.one
		part.Transparency = 1
		part.CFrame = CFrame.new()
		part.Parent = parent
		trove:Add(part)
		holder = part
		base = part
	end
	while #streaks < count do
		local foot, tip = attachment("Foot", base :: BasePart), attachment("Tip", base :: BasePart)
		local beams: { Beam } = {}
		for index in WET.streakLayers do
			local beam = Instance.new("Beam")
			beam.Name = "WetStreak"
			beam.Attachment0 = foot
			beam.Attachment1 = tip
			beam.FaceCamera = true
			beam.CurveSize0 = 0
			beam.CurveSize1 = 0
			beam.Segments = 8
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Enabled = false
			beam.Parent = base
			beams[index] = beam
		end
		table.insert(streaks, { foot = foot, tip = tip, beams = beams, shown = false, color = Color3.new() })
	end
end

local function hide(streak: Streak)
	if streak.shown then
		streak.shown = false
		for _, beam in streak.beams do
			beam.Enabled = false
		end
	end
end

local function sourceAt(index: number): Source
	local source = sourcePool[index]
	if not source then
		source = { position = Vector3.zero, roadY = 0, color = Color3.new(), strength = 1, distance = 0 }
		sourcePool[index] = source
	end
	return source
end

local function byDistance(a: Source, b: Source): boolean
	return a.distance < b.distance
end

-- Lit sources ahead of the camera within range, nearest first, into `chosen`.
local function gatherSources(cameraCFrame: CFrame): number
	table.clear(chosen)
	local origin = cameraCFrame.Position
	local look = cameraCFrame.LookVector
	local range = WET.streakRange
	local used = 0
	local function consider(position: Vector3, roadY: number, color: Color3, strength: number)
		local offset = position - origin
		local distance = offset.Magnitude
		if distance > range or offset:Dot(look) < -20 then
			return
		end
		used += 1
		local source = sourceAt(used)
		source.position = position
		source.roadY = roadY
		source.color = color
		source.strength = strength
		source.distance = distance
		table.insert(chosen, source)
	end
	if EnvironmentController.isNight() then
		for _, lamp in EnvironmentController.getLamps() do
			local look_ = LIGHTS.kinds[lamp.kind] or LIGHTS.kinds.sodium
			consider(lamp.position, lamp.roadY, look_.lens, 1)
		end
	end
	if next(reflectors) ~= nil and (worldFolder == nil or worldFolder.Parent == nil) then
		worldFolder = workspace:FindFirstChild(GameConfig.Folders.World)
		reflectorRay.FilterDescendantsInstances = if worldFolder then { worldFolder } else {}
	end
	for part in reflectors do
		if worldFolder and part.Parent and part.Material == Enum.Material.Neon then
			local position = part.CFrame.Position
			if (position - origin).Magnitude <= range then
				local hit = workspace:Raycast(position, Vector3.new(0, -WET.reflectorReach, 0), reflectorRay)
				if hit then
					consider(position, hit.Position.Y, part.Color, 0.8)
				end
			end
		end
	end
	table.sort(chosen, byDistance)
	return #chosen
end

-- Lays the pool's streaks under the chosen sources; hides the rest.
local function updateStreaks(wet: number, count: number, layers: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	ensureStreaks(count, camera)
	local visible = 0
	local cameraCFrame = camera.CFrame
	local sources = if wet >= WET.minWetness then gatherSources(cameraCFrame) else 0
	for index, streak in streaks do
		local source = if index <= count and index <= sources then chosen[index] else nil
		if not source then
			hide(streak)
			continue
		end
		local foot, tip, wide, narrow = Environment.reflection(cameraCFrame.Position, source.position, source.roadY)
		if not foot then
			hide(streak)
			continue
		end
		streak.foot.WorldPosition = foot
		streak.tip.WorldPosition = tip
		local alpha = 1 - Environment.streakTransparency(wet, source.strength)
		local recolour = not streak.shown or streak.color ~= source.color
		streak.color = source.color
		streak.shown = true
		for layer, beam in streak.beams do
			local look = WET.streakLayers[layer]
			beam.Width0 = wide * look.width
			beam.Width1 = narrow * look.width
			beam.Transparency = fade(alpha * look.share)
			if recolour then
				beam.Color = ColorSequence.new(source.color)
			end
			beam.Enabled = layer <= layers
		end
		visible += 1
	end
	visibleStreaks = visible
end

-- One frame of wet-road work; driven by Heartbeat, exposed for tests. Does not yield.
function WetRoadController.update(dt: number)
	local wet = wetness()
	local step = Environment.wetStep(wet)
	local day = Environment.dayStep(EnvironmentController.getLighting().daylight)
	if step ~= targetStep or day ~= dayStep then
		targetStep, dayStep = step, day
		restyleCursor = 1
	end
	if restyleCursor > 0 then
		stepRestyle(WET.restylePerFrame)
	end
	local low = ProfileController.getSetting("graphicsLow") == true
	streakTimer += dt
	if streakTimer >= 1 / (if low then WET.lowStreakHz else WET.streakHz) then
		streakTimer = 0
		if wet >= WET.minWetness or visibleStreaks > 0 then
			if low then
				updateStreaks(wet, WET.lowStreaks, WET.lowStreakLayers)
			else
				updateStreaks(wet, WET.streaks, #WET.streakLayers)
			end
		end
	end
end

-- Streaks currently shown (tests and the debug overlay).
function WetRoadController.visibleStreaks(): number
	return visibleStreaks
end

-- The streak pool (read-only; tests).
function WetRoadController.getStreaks(): { Streak }
	return streaks
end

local function watchTag(tag: string, added: (Instance) -> (), removed: (Instance) -> ())
	trove:Add(CollectionService:GetInstanceAddedSignal(tag):Connect(added))
	trove:Add(CollectionService:GetInstanceRemovedSignal(tag):Connect(removed))
	for _, instance in CollectionService:GetTagged(tag) do
		added(instance)
	end
end

function WetRoadController.Init(_self: any) end

function WetRoadController.Start(_self: any)
	local tags = WorldConfig.Tags
	watchTag(tags.RoadSurface, function(part: Instance)
		track(part, WET.roadFactor, DAY.road)
	end, untrack)
	watchTag(tags.RoadMarking, function(part: Instance)
		track(part, WET.markingFactor, DAY.marking)
	end, untrack)
	watchTag(tags.WetReflect, function(part: Instance)
		if part:IsA("BasePart") then
			reflectors[part] = true
		end
	end, function(part: Instance)
		reflectors[part :: BasePart] = nil
	end)
	trove:Add(RunService.Heartbeat:Connect(WetRoadController.update))
end

return WetRoadController
