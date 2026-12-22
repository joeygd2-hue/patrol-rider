--!strict
--[[
	Facades — window grids for building faces (target 4; graphics notes 08,
	13). A face is one thin glass panel part on the server (a few parts per
	tower instead of hundreds of window cells); the grid itself is drawn by
	the client near the camera (FacadeController) from the panel's attributes:

		Facades.addFaces(kit, base, x, z, y0, y1, options)   -- server, 4 panels
		Facades.overlay(cols, rows, seed, style)             -- pure: grid rects

	Panel contract (read by FacadeController and EnvironmentController):
	  * tag `WorldConfig.Facades.tag`; attributes Cols, Rows (cells across /
	    floors), Seed (integer), Style (key of WorldConfig.Facades.styles),
	    Frame (Color3 of the mullions and spandrels);
	  * Front face (the part's LookVector) points out of the building;
	  * night lighting through an existing EnvironmentController hook: either
	    tag `Tags.CatsEye` with attribute CatsEye = a WorldConfig.NightLooks
	    facade look (whole face lit at night, dark cells come from the grid),
	    or tag `Tags.Window` (the deterministic lit subset, used for houses).
]]

local Kit = require(script.Parent.Kit)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit

local F = WorldConfig.Facades
local B = WorldConfig.Buildings

-- One grid rectangle in SurfaceGui scale units (0..1 across and down the
-- face). `dark` rectangles are unlit cells drawn under the frame lines.
-- `dim` rectangles (blinds down, lamps low) let half the light through.
export type Rect = { x: number, y: number, w: number, h: number, dark: boolean, dim: boolean? }

export type FaceOptions = {
	style: string,
	look: string?, -- night look (CatsEye hook); nil = BuildingWindow subset
	frame: Color3,
	rng: Rng.Rng,
	category: string?,
	faces: { number }?, -- which faces (1..4 = +X, -X, +Z, -Z); default all
}

local Facades = {}

local NORMALS = { Vector3.new(1, 0, 0), Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 0, -1) }
Facades.normals = NORMALS

-- Line positions 0..count (inclusive) taking every `step`-th, always keeping
-- both edges.
local function linesOf(count: number, step: number): { number }
	local list: { number } = {}
	for index = 0, count, step do
		table.insert(list, index)
	end
	if list[#list] ~= count then
		table.insert(list, count)
	end
	return list
end

-- Grid rectangles for a face of `cols` x `rows` cells: dark (unlit) blocks
-- first, then one rectangle per mullion and per floor spandrel. At most
-- WorldConfig.Facades.maxFrames rectangles (mullions thin out on very wide
-- and tall faces). Deterministic for `seed`; pure.
function Facades.overlay(cols: number, rows: number, seed: number, style: WorldConfig.FacadeStyle): { Rect }
	local rects: { Rect } = {}
	cols = math.max(1, math.floor(cols))
	rows = math.max(1, math.floor(rows))
	if style.dark > 0 and style.darkBlocks > 0 then
		local rng = Rng.new(seed)
		local target = math.floor(style.dark * cols * rows + 0.5)
		local covered: { [number]: boolean } = {}
		local count = 0
		local blocks = 0
		for _ = 1, style.darkBlocks * 8 do
			if count >= target or blocks >= style.darkBlocks then
				break
			end
			local w = rng:NextInteger(1, math.max(1, math.ceil(cols * 0.6)))
			local h = rng:NextInteger(1, math.min(rows, 2 + math.floor(rows / 8)))
			local c0 = rng:NextInteger(0, cols - w)
			local r0 = rng:NextInteger(0, rows - h)
			local fresh = 0
			for c = c0, c0 + w - 1 do
				for r = r0, r0 + h - 1 do
					if not covered[r * cols + c] then
						fresh += 1
					end
				end
			end
			-- mostly new cells, and never far past the target
			if fresh >= w * h * 0.6 and count + fresh <= target + math.max(2, target * 0.15) then
				for c = c0, c0 + w - 1 do
					for r = r0, r0 + h - 1 do
						covered[r * cols + c] = true
					end
				end
				count += fresh
				blocks += 1
				table.insert(rects, { x = c0 / cols, y = r0 / rows, w = w / cols, h = h / rows, dark = true })
			end
		end
	end
	-- dimmer rooms: single cells and short runs, so no two floors look alike
	if style.dimBlocks and style.dimBlocks > 0 then
		local rng = Rng.new(seed + 17)
		for _ = 1, style.dimBlocks do
			local w = rng:NextInteger(1, math.max(1, math.min(cols, 3)))
			local c0, r0 = rng:NextInteger(0, cols - w), rng:NextInteger(0, rows - 1)
			table.insert(rects, { x = c0 / cols, y = r0 / rows, w = w / cols, h = 1 / rows, dark = false, dim = true })
		end
	end
	local budget = F.maxFrames - #rects
	local rowStep = math.max(1, math.ceil((rows + 1) / math.max(budget * 0.6, 1)))
	local rowLines = linesOf(rows, rowStep)
	local colStep = math.max(1, math.ceil((cols + 1) / math.max(budget - #rowLines, 1)))
	local colLines = linesOf(cols, colStep)
	local mullion = style.mullion / cols
	for _, index in colLines do
		local centre = index / cols
		local x0 = math.clamp(centre - mullion / 2, 0, 1)
		local x1 = math.clamp(centre + mullion / 2, 0, 1)
		table.insert(rects, { x = x0, y = 0, w = x1 - x0, h = 1, dark = false })
	end
	local spandrel = style.spandrel / rows
	for _, index in rowLines do
		local centre = index / rows
		local y0 = math.clamp(centre - spandrel / 2, 0, 1)
		local y1 = math.clamp(centre + spandrel / 2, 0, 1)
		table.insert(rects, { x = 0, y = y0, w = 1, h = y1 - y0, dark = false })
	end
	return rects
end

-- Far overlay: floor spandrel lines only, at most `maxLines` of them (every
-- n-th floor on tall faces). Pure.
function Facades.overlayFar(rows: number, style: WorldConfig.FacadeStyle, maxLines: number): { Rect }
	local rects: { Rect } = {}
	rows = math.max(1, math.floor(rows))
	local step = math.max(1, math.ceil((rows + 1) / math.max(maxLines, 1)))
	local spandrel = style.spandrel / rows
	for _, index in linesOf(rows, step) do
		local centre = index / rows
		local y0 = math.clamp(centre - spandrel / 2, 0, 1)
		local y1 = math.clamp(centre + spandrel / 2, 0, 1)
		table.insert(rects, { x = 0, y = y0, w = 1, h = y1 - y0, dark = false })
	end
	return rects
end

-- Share of the face's cells left lit by an overlay (1 - dark cells / all
-- cells), for specs and tuning. Pure.
function Facades.litShare(cols: number, rows: number, rects: { Rect }): number
	local covered: { [number]: boolean } = {}
	local dark = 0
	for _, rect in rects do
		if rect.dark then
			local c0 = math.floor(rect.x * cols + 0.5)
			local r0 = math.floor(rect.y * rows + 0.5)
			for c = c0, c0 + math.floor(rect.w * cols + 0.5) - 1 do
				for r = r0, r0 + math.floor(rect.h * rows + 0.5) - 1 do
					if not covered[r * cols + c] then
						covered[r * cols + c] = true
						dark += 1
					end
				end
			end
		end
	end
	return 1 - dark / math.max(cols * rows, 1)
end

-- Builds a glass panel on faces of a box (centre `base` at ground level,
-- footprint x by z) between heights y0 and y1: one per face, rows = whole
-- floors from y0, cols = bays across. Returns the panels. Does not yield.
function Facades.addFaces(
	kit: Kit,
	base: CFrame,
	x: number,
	z: number,
	y0: number,
	y1: number,
	options: FaceOptions
): { BasePart }
	local panels: { BasePart } = {}
	local style = F.styles[options.style] or F.styles.office
	local rows = math.floor((y1 - F.topMargin - y0) / B.floor)
	if rows < 1 then
		return panels
	end
	local height = rows * B.floor
	local thickness = F.thickness
	local look = options.look
	local lookDef = if look then WorldConfig.NightLooks[look] else nil
	for _, face in options.faces or { 1, 2, 3, 4 } do
		local normal = NORMALS[face]
		local across = if face <= 2 then z else x
		local depth = if face <= 2 then x else z
		local width = across - 2 * F.finMargin
		if width < style.bay then
			continue
		end
		local cols = math.max(1, math.floor(width / style.bay + 0.5))
		local centre = normal * (depth / 2 + thickness / 2 - 0.05) + Vector3.new(0, y0 + height / 2, 0)
		local panel = kit:part(options.category or "Buildings", {
			size = Vector3.new(width, height, thickness),
			cframe = base * CFrame.lookAt(centre, centre + normal),
			color = if lookDef then lookDef.day else WorldConfig.Colors.WindowDay,
			material = if lookDef then Enum.Material.SmoothPlastic else Enum.Material.Glass,
			name = "Facade",
		})
		panel:SetAttribute("Cols", cols)
		panel:SetAttribute("Rows", rows)
		panel:SetAttribute("Seed", options.rng:NextInteger(1, 2 ^ 30))
		panel:SetAttribute("Style", options.style)
		panel:SetAttribute("Frame", options.frame)
		panel:AddTag(F.tag)
		if look then
			panel:SetAttribute("CatsEye", look)
			panel:AddTag(WorldConfig.Tags.CatsEye)
		else
			panel:AddTag(WorldConfig.Tags.Window)
		end
		table.insert(panels, panel)
	end
	return panels
end

return Facades
