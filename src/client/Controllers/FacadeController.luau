--!strict
--[[
	FacadeController — draws the window grids on building facade panels near
	the camera (target 4; World/Build/Facades). The server builds one glass
	panel per tower face (tag WorldConfig.Facades.tag, attributes Cols, Rows,
	Seed, Style, Frame); EnvironmentController makes it Neon at night through
	the CatsEye night-look hook. Here, on the client only:

	  * every `interval` s: the nearest `maxOverlays` panels within
	    `overlayRadius` get a full grid (mullions, floor spandrels, dark
	    "unlit office" blocks: Facades.overlay); the next nearest `maxFar`
	    within `farRadius` get floor lines only (Facades.overlayFar); the
	    rest have none (graphicsLow: radii and counts x `lowScale`);
	  * every frame: at most `framesPerStep` GUI frames are created; frames
	    are pooled and reused.

	One SurfaceGui (Front face, LightInfluence 1, so the grid is lit like the
	building) per drawn panel. Nothing here is replicated.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Facades = require(Shared.World.Build.Facades)
local Trove = require(Shared.Core.Trove)
local WorldConfig = require(Shared.Config.WorldConfig)

local ProfileController = require(script.Parent.ProfileController)

local FacadeController = {
	Priority = 72,
}

local F = WorldConfig.Facades
type Level = "full" | "far"
type Overlay = {
	gui: SurfaceGui,
	frames: { Frame },
	level: Level,
	pending: { Facades.Rect },
	frame: Color3,
	dark: Color3,
}

local trove = Trove.new()
local panels: { [BasePart]: boolean } = {}
local overlays: { [BasePart]: Overlay } = {}
local building: { BasePart } = {} -- panels with frames still to create, nearest last
local framePool: { Frame } = {}
local guiPool: { SurfaceGui } = {}
local timer = math.huge
local created = 0

local function cameraPosition(): Vector3
	local camera = workspace.CurrentCamera
	return if camera then camera.CFrame.Position else Vector3.zero
end

local function newGui(): SurfaceGui
	local gui = table.remove(guiPool)
	if gui then
		return gui
	end
	local fresh = Instance.new("SurfaceGui")
	fresh.Name = "FacadeGrid"
	fresh.Face = Enum.NormalId.Front
	fresh.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	fresh.PixelsPerStud = F.pixelsPerStud
	fresh.LightInfluence = 1
	fresh.Brightness = 1
	fresh.AlwaysOnTop = false
	fresh.ClipsDescendants = true
	fresh.ResetOnSpawn = false
	return fresh
end

local function newFrame(): Frame
	local frame = table.remove(framePool)
	if frame then
		return frame
	end
	local fresh = Instance.new("Frame")
	fresh.Name = "Cell"
	fresh.BorderSizePixel = 0
	fresh.BackgroundTransparency = 0
	created += 1
	return fresh
end

local function release(panel: BasePart)
	local overlay = overlays[panel]
	if not overlay then
		return
	end
	overlays[panel] = nil
	for _, frame in overlay.frames do
		frame.Parent = nil
		table.insert(framePool, frame)
	end
	overlay.gui.Parent = nil
	table.insert(guiPool, overlay.gui)
end

local function rectsFor(panel: BasePart, level: Level): ({ Facades.Rect }, WorldConfig.FacadeStyle)
	local style = F.styles[panel:GetAttribute("Style") :: string? or "office"] or F.styles.office
	local cols = (panel:GetAttribute("Cols") :: number?) or 1
	local rows = (panel:GetAttribute("Rows") :: number?) or 1
	if level == "far" then
		return Facades.overlayFar(rows, style, F.farLines), style
	end
	local seed = (panel:GetAttribute("Seed") :: number?) or 1
	return Facades.overlay(cols, rows, seed, style), style
end

local function attach(panel: BasePart, level: Level)
	local rects, style = rectsFor(panel, level)
	local gui = newGui()
	gui.MaxDistance = (if level == "far" then F.farRadius else F.overlayRadius) + F.hysteresis * 2
	gui.Parent = panel
	overlays[panel] = {
		gui = gui,
		frames = {},
		level = level,
		pending = rects,
		frame = (panel:GetAttribute("Frame") :: Color3?) or WorldConfig.Buildings.trimDark,
		dark = style.darkColor,
	}
	table.insert(building, panel)
end

-- Chooses which panels get which overlay around `origin`.
local function refresh(origin: Vector3)
	local low = ProfileController.getSetting("graphicsLow") == true
	local scale = if low then F.lowScale else 1
	local nearRadius, farRadius = F.overlayRadius * scale, F.farRadius * scale
	local maxNear, maxFar = math.floor(F.maxOverlays * scale), math.floor(F.maxFar * scale)
	local list: { { panel: BasePart, distance: number } } = {}
	for panel in panels do
		if panel.Parent == nil then
			continue
		end
		local distance = (panel.CFrame.Position - origin).Magnitude
		if distance <= farRadius + F.hysteresis then
			table.insert(list, { panel = panel, distance = distance })
		end
	end
	table.sort(
		list,
		function(a: { panel: BasePart, distance: number }, b: { panel: BasePart, distance: number }): boolean
			return a.distance < b.distance
		end
	)
	local wanted: { [BasePart]: Level } = {}
	local near, far = 0, 0
	for _, entry in list do
		-- hysteresis only keeps what a panel already has (no promotion by slack)
		local current = overlays[entry.panel]
		local nearSlack = if current and current.level == "full" then F.hysteresis else 0
		local farSlack = if current then F.hysteresis else 0
		if near < maxNear and entry.distance <= nearRadius + nearSlack then
			near += 1
			wanted[entry.panel] = "full"
		elseif far < maxFar and entry.distance <= farRadius + farSlack then
			far += 1
			wanted[entry.panel] = "far"
		end
	end
	for panel, overlay in overlays do
		if wanted[panel] ~= overlay.level then
			release(panel)
		end
	end
	table.clear(building)
	-- nearest panels are built first (popped from the end)
	for index = #list, 1, -1 do
		local panel = list[index].panel
		local level = wanted[panel]
		if level then
			local overlay = overlays[panel]
			if not overlay then
				attach(panel, level)
			elseif #overlay.pending > 0 then
				table.insert(building, panel)
			end
		end
	end
end

-- Creates up to `budget` frames, nearest panel first.
local function buildSome(budget: number)
	local remaining = budget
	while remaining > 0 and #building > 0 do
		local panel = building[#building]
		local overlay = overlays[panel]
		if not overlay then
			building[#building] = nil
			continue
		end
		while remaining > 0 and #overlay.pending > 0 do
			local rect = table.remove(overlay.pending, 1) :: Facades.Rect
			local frame = newFrame()
			frame.Position = UDim2.fromScale(rect.x, rect.y)
			frame.Size = UDim2.fromScale(rect.w, rect.h)
			frame.BackgroundColor3 = if rect.dark then overlay.dark else overlay.frame
			frame.ZIndex = if rect.dark then 1 else 2
			frame.Parent = overlay.gui
			table.insert(overlay.frames, frame)
			remaining -= 1
		end
		if #overlay.pending == 0 then
			building[#building] = nil
		end
	end
end

-- One frame of overlay work; driven by Heartbeat, exposed for tests. Does not yield.
function FacadeController.update(dt: number)
	timer += dt
	if timer >= F.interval then
		timer = 0
		refresh(cameraPosition())
	end
	buildSome(F.framesPerStep)
end

-- Counts for tests and the debug overlay.
function FacadeController.getStats(): { panels: number, full: number, far: number, frames: number, created: number }
	local count, full, far, frames = 0, 0, 0, 0
	for _ in panels do
		count += 1
	end
	for _, overlay in overlays do
		if overlay.level == "full" then
			full += 1
		else
			far += 1
		end
		frames += #overlay.frames
	end
	return { panels = count, full = full, far = far, frames = frames, created = created }
end

function FacadeController.Init(_self: any) end

function FacadeController.Start(_self: any)
	local function added(instance: Instance)
		if instance:IsA("BasePart") then
			panels[instance] = true
		end
	end
	trove:Add(CollectionService:GetInstanceAddedSignal(F.tag):Connect(added))
	trove:Add(CollectionService:GetInstanceRemovedSignal(F.tag):Connect(function(instance: Instance)
		if instance:IsA("BasePart") then
			panels[instance] = nil
			release(instance)
		end
	end))
	for _, instance in CollectionService:GetTagged(F.tag) do
		added(instance)
	end
	trove:Add(RunService.Heartbeat:Connect(FacadeController.update))
end

return FacadeController
