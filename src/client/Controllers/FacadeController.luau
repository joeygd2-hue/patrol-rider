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

	Image route (assets/textures/NOTES.md): when AssetRegistry.Images has an
	id for the panel style's atlas (WorldConfig.Facades.textures), the panel
	gets one tiled ImageLabel in place of the frames: the day atlas (glass
	transparent, LightInfluence 1) by day; at night the `_night_cool` atlas
	for cool looks (else `_night`), unlit (LightInfluence 0, Brightness
	`nightBrightness`). No id for the current time of day = the drawn grid.
	Overlays are rebuilt when day turns to night and back. The atlases are
	loaded at the start; until one has arrived its panels keep the drawn grid
	(Studio 2026-12-23: at the first nightfall the bare Neon faces showed).
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local AssetRegistry = require(Shared.Config.AssetRegistry)
local Facades = require(Shared.World.Build.Facades)
local Trove = require(Shared.Core.Trove)
local WorldConfig = require(Shared.Config.WorldConfig)

local EnvironmentController = require(script.Parent.EnvironmentController)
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
	route: string, -- "grid", or "day|<id>" / "night|<id>" for the image route
	image: ImageLabel?,
}
type Texture = { atlas: string, studs: Vector2, cells: Vector2 }

local trove = Trove.new()
local panels: { [BasePart]: boolean } = {}
local overlays: { [BasePart]: Overlay } = {}
local building: { BasePart } = {} -- panels with frames still to create, nearest last
local framePool: { Frame } = {}
local guiPool: { SurfaceGui } = {}
local imagePool: { ImageLabel } = {}
local nightSource: () -> boolean = EnvironmentController.isNight
local wasNight: boolean? = nil
local timer = math.huge
local created = 0
local loaded: { [string]: boolean } = {} -- atlas ids that have arrived

-- The id of an atlas once it can be shown.
local function atlas(name: string): string?
	local id = AssetRegistry.get("Images", name)
	return if id and loaded[id] then id else nil
end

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

local function newImage(): ImageLabel
	local image = table.remove(imagePool)
	if image then
		return image
	end
	local fresh = Instance.new("ImageLabel")
	fresh.Name = "FacadeImage"
	fresh.BorderSizePixel = 0
	fresh.BackgroundTransparency = 1
	fresh.Size = UDim2.fromScale(1, 1)
	fresh.ScaleType = Enum.ScaleType.Tile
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
	local image = overlay.image
	if image then
		image.Parent = nil
		table.insert(imagePool, image)
	end
	overlay.gui.Parent = nil
	table.insert(guiPool, overlay.gui)
end

-- The uploaded atlas for `panel` at this time of day, or nil (drawn grid).
local function textureFor(panel: BasePart, night: boolean): (string?, Texture?)
	local style = panel:GetAttribute("Style")
	local texture: Texture? = F.textures[if type(style) == "string" then style else "office"]
	if not texture then
		return nil, nil
	end
	if not night then
		return atlas(texture.atlas), texture
	end
	local look = panel:GetAttribute("CatsEye")
	if type(look) == "string" and F.coolLooks[look] then
		local cool = atlas(texture.atlas .. "_night_cool")
		if cool then
			return cool, texture
		end
	end
	return atlas(texture.atlas .. "_night"), texture
end

local function routeFor(panel: BasePart, night: boolean): string
	local id = textureFor(panel, night)
	if id then
		return (if night then "night|" else "day|") .. id
	end
	return "grid"
end

-- Studs per atlas tile: StudsPerTile, fitted to the panel's bay and floor.
local function tileStuds(panel: BasePart, texture: Texture): Vector2
	local cols, rows = panel:GetAttribute("Cols"), panel:GetAttribute("Rows")
	if type(cols) == "number" and type(rows) == "number" and cols > 0 and rows > 0 then
		return Vector2.new(texture.cells.X * panel.Size.X / cols, texture.cells.Y * panel.Size.Y / rows)
	end
	return texture.studs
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

local function attach(panel: BasePart, level: Level, night: boolean)
	local gui = newGui()
	gui.MaxDistance = (if level == "far" then F.farRadius else F.overlayRadius) + F.hysteresis * 2
	local id, texture = textureFor(panel, night)
	if id and texture then
		-- image route: one tiled label, nothing to build frame by frame
		local studs = tileStuds(panel, texture)
		local image = newImage()
		image.Image = id
		image.TileSize = UDim2.fromOffset(studs.X * F.pixelsPerStud, studs.Y * F.pixelsPerStud)
		image.Parent = gui
		gui.LightInfluence = if night then 0 else 1
		gui.Brightness = if night then F.nightBrightness else 1
		gui.Parent = panel
		overlays[panel] = {
			gui = gui,
			frames = {},
			level = level,
			pending = {},
			frame = WorldConfig.Buildings.trimDark,
			dark = WorldConfig.Buildings.trimDark,
			route = routeFor(panel, night),
			image = image,
		}
		return
	end
	local rects, style = rectsFor(panel, level)
	gui.LightInfluence = 1
	gui.Brightness = 1
	gui.Parent = panel
	overlays[panel] = {
		gui = gui,
		frames = {},
		level = level,
		pending = rects,
		frame = (panel:GetAttribute("Frame") :: Color3?) or WorldConfig.Buildings.trimDark,
		dark = style.darkColor,
		route = "grid",
		image = nil,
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
	local night = nightSource()
	for panel, overlay in overlays do
		if wanted[panel] ~= overlay.level or overlay.route ~= routeFor(panel, night) then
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
				attach(panel, level, night)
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
			local room = rect.dark or rect.dim == true
			frame.BackgroundColor3 = if room then overlay.dark else overlay.frame
			frame.BackgroundTransparency = if rect.dim then F.dimTransparency else 0
			frame.ZIndex = if room then 1 else 2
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
	local night = nightSource()
	if night ~= wasNight then
		wasNight = night
		timer = math.max(timer, F.interval) -- day <-> night: switch routes now
	end
	if timer >= F.interval then
		timer = 0
		refresh(cameraPosition())
	end
	buildSome(F.framesPerStep)
end

-- Replaces where the time of day comes from (EnvironmentController.isNight
-- by default; tests and a debug clock). nil restores the default.
function FacadeController.setNightSource(source: (() -> boolean)?)
	nightSource = source or EnvironmentController.isNight
end

-- Counts for tests and the debug overlay.
function FacadeController.getStats(): {
	panels: number,
	full: number,
	far: number,
	frames: number,
	created: number,
	images: number,
}
	local count, full, far, frames, images = 0, 0, 0, 0, 0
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
		if overlay.image then
			images += 1
		end
	end
	return { panels = count, full = full, far = far, frames = frames, created = created, images = images }
end

-- Loads every atlas the styles name, day and night. Yields.
local function load()
	local wanted: { [string]: boolean } = {}
	local images: { Instance } = {}
	for _, texture in F.textures do
		for _, suffix in { "", "_night", "_night_cool" } do
			local id = AssetRegistry.get("Images", texture.atlas .. suffix)
			if id and not wanted[id] then
				wanted[id] = true
				local image = Instance.new("ImageLabel")
				image.Image = id
				table.insert(images, image)
			end
		end
	end
	local ok, problem = pcall(function()
		ContentProvider:PreloadAsync(images, function(id: string, status: Enum.AssetFetchStatus)
			if wanted[id] and status == Enum.AssetFetchStatus.Success then
				loaded[id] = true
			end
		end)
	end)
	if not ok then
		warn(`[FacadeController] window pictures not loaded, drawing the windows: {problem}`)
	end
	for _, image in images do
		image:Destroy()
	end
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
	task.spawn(load)
end

return FacadeController
