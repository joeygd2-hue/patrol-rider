--!strict
--[[
	Towers — downtown and ring towers (target 4; graphics notes 08, 13, 25):

	  * podium (two wider floors, lit shopfront band);
	  * shaft and optional setback, each face covered by a facade panel
	    (Facades: lit window grid at night, window grid by day), a proud belt
	    band every `beltFloors` floors, corner fins on the shaft;
	  * a crown for the silhouette: flat (parapet + plant box), slanted (one
	    wedge rising toward one side, optional lit ridge strip) or stepped
	    (two shrinking tiers); mast + red aviation beacon on tall towers.

	`Towers.shape(block, seed)` is the single source of every massing decision
	(the Skyline replays it for its persistent silhouettes). Variety is
	deterministic per block; neighbours alternate dark glass and concrete.
]]

local Facades = require(script.Parent.Facades)
local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Rng = require(script.Parent.Parent.Parent.Core.Rng)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Block = PlanTypes.Block

local C = WorldConfig.Colors
local B = WorldConfig.Buildings
local F = WorldConfig.Facades

local Towers = {}

-- Large surfaces stay low-saturation (note 25): pull toward luminance grey.
local function desaturate(colors: { Color3 }): { Color3 }
	local result: { Color3 } = {}
	for _, color in colors do
		local grey = 0.299 * color.R + 0.587 * color.G + 0.114 * color.B
		table.insert(result, color:Lerp(Color3.new(grey, grey, grey), B.desaturate))
	end
	return result
end
Towers.desaturate = desaturate

local GLASS_TOWERS = desaturate({
	B.darkGlass,
	Color3.fromRGB(70, 84, 98),
	Color3.fromRGB(48, 56, 66),
	Color3.fromRGB(62, 74, 80),
})
local CONCRETE_TOWERS = desaturate({
	B.lightConcrete,
	Color3.fromRGB(150, 146, 136),
	Color3.fromRGB(122, 128, 134),
	Color3.fromRGB(160, 154, 146),
})

export type Crown = "flat" | "slant" | "stepped"

export type TowerShape = {
	x: number, -- shaft footprint
	z: number,
	height: number, -- top of the main massing (below the crown)
	lower: number, -- top of the shaft (= height without setback)
	ux: number, -- top section footprint
	uz: number,
	podium: number,
	dark: boolean,
	color: Color3,
	material: Enum.Material,
	trim: Color3,
	style: string, -- facade style
	look: string, -- facade night look
	crown: Crown,
	slantSide: number, -- 0..3 quarter turns: which side the slant rises toward
	crownRise: number, -- wedge rise (slant) or tier height (stepped)
	crownTop: number, -- highest point of the crown structure
	mastBase: number,
	beacon: boolean,
}

local function weighted(rng: Rng.Rng, weights: any): string
	local keys: { string } = {}
	for key in weights :: { [string]: number } do
		table.insert(keys, key)
	end
	table.sort(keys) -- deterministic order (pairs order is not)
	local list: { number } = {}
	for _, key in keys do
		table.insert(list, weights[key])
	end
	return rng:PickWeighted(keys, list)
end

-- Every massing decision for the tower on `block`. Pure; the same answer
-- for the builder and the Skyline.
function Towers.shape(block: Block, seed: number): TowerShape
	local rng = Rng.new(seed * 31 + block.id * 7919)
	local x, z = block.size.X - 8, block.size.Z - 8
	local scale = rng:Range(B.heightScale[1], B.heightScale[2])
	local height = math.max(60, math.floor(block.size.Y * scale / B.floor + 0.5) * B.floor)
	local dark = block.id % 2 == 0 -- neighbours alternate dark glass / light concrete
	local color = if dark then rng:Pick(GLASS_TOWERS) else rng:Pick(CONCRETE_TOWERS)
	local podium = B.floor * B.podiumFloors
	local lower = height
	if rng:Chance(B.setbackChance) then
		lower = math.max(podium + B.floor * 4, math.floor(height * 0.68 / B.floor) * B.floor)
	end
	local ux, uz = if lower < height then x * 0.7 else x, if lower < height then z * 0.7 else z
	local style = weighted(rng, F.towerStyles)
	local looks = F.styles[style].looks
	local look = looks[rng:NextInteger(1, #looks)]
	local crown = weighted(rng, B.crowns) :: Crown
	local slantSide = rng:NextInteger(0, 3)
	local crownRise: number, crownTop: number, mastBase: number
	if crown == "slant" then
		crownRise = math.floor(B.slantRise * math.min(ux, uz) + 0.5)
		crownTop = height + crownRise
		mastBase = crownTop - crownRise / 2 -- mid-slope, on the wedge surface
	elseif crown == "stepped" then
		crownRise = B.floor * B.stepFloors
		crownTop = height + crownRise * 2
		mastBase = crownTop
	else
		crownRise = 9
		crownTop = height + 9
		mastBase = crownTop
	end
	return {
		x = x,
		z = z,
		height = height,
		lower = lower,
		ux = ux,
		uz = uz,
		podium = podium,
		dark = dark,
		color = color,
		material = if dark then Enum.Material.Glass else Enum.Material.Concrete,
		trim = if dark then B.trimDark else B.trimLight,
		style = style,
		look = look,
		crown = crown,
		slantSide = slantSide,
		crownRise = crownRise,
		crownTop = crownTop,
		mastBase = mastBase,
		beacon = height > B.beaconHeight,
	}
end

-- The crown part frames of a shape (relative to the tower base): what the
-- builder and the Skyline both place. Pure.
export type CrownPiece = { cframe: CFrame, size: Vector3, wedge: boolean, name: string }
function Towers.crownPieces(shape: TowerShape): { CrownPiece }
	local pieces: { CrownPiece } = {}
	local top, ux, uz = shape.height, shape.ux, shape.uz
	if shape.crown == "slant" then
		local turns = shape.slantSide
		local size = if turns % 2 == 0
			then Vector3.new(ux, shape.crownRise, uz)
			else Vector3.new(uz, shape.crownRise, ux)
		table.insert(pieces, {
			cframe = CFrame.new(0, top + shape.crownRise / 2, 0) * CFrame.Angles(0, turns * math.pi / 2, 0),
			size = size,
			wedge = true,
			name = "CrownSlant",
		})
	elseif shape.crown == "stepped" then
		local h = shape.crownRise
		table.insert(pieces, {
			cframe = CFrame.new(0, top + h / 2, 0),
			size = Vector3.new(ux * 0.78, h, uz * 0.78),
			wedge = false,
			name = "CrownTier",
		})
		table.insert(pieces, {
			cframe = CFrame.new(0, top + h * 1.5, 0),
			size = Vector3.new(ux * 0.56, h, uz * 0.56),
			wedge = false,
			name = "CrownTier",
		})
	end
	return pieces
end

local function box(
	kit: Kit,
	cframe: CFrame,
	size: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	name: string,
	shadow: boolean?
): BasePart
	return kit:part("Buildings", {
		size = size,
		cframe = cframe,
		color = color,
		material = material,
		collide = collide,
		shadow = if shadow ~= nil then shadow else size.Y > 6,
		name = name,
	})
end

-- Proud belt bands wrapping a section every `beltFloors` floors above y0
-- (each covers one spandrel row of the facade grid).
local function belts(kit: Kit, base: CFrame, x: number, z: number, y0: number, y1: number, color: Color3)
	local step = B.floor * B.beltFloors
	local y = y0 + step
	while y < y1 - B.floor do
		box(
			kit,
			base * CFrame.new(0, y, 0),
			Vector3.new(x + 0.8, B.beltHeight, z + 0.8),
			color,
			Enum.Material.Concrete,
			false,
			"Belt",
			false
		)
		y += step
	end
end

-- Builds the tower on `block`. Does not yield.
function Towers.build(kit: Kit, block: Block, seed: number)
	local shape = Towers.shape(block, seed)
	local rng = Rng.new(seed * 131 + block.id * 6007) -- details only (panel seeds)
	local base = CFrame.new(block.center.X, 0, block.center.Z)
	local x, z, podium, lower, height = shape.x, shape.z, shape.podium, shape.lower, shape.height
	local color, material, trim = shape.color, shape.material, shape.trim
	local frame = if shape.dark then trim else color

	-- podium: two wider floors with a lit shopfront band (BuildingWindow subset)
	box(
		kit,
		base * CFrame.new(0, podium / 2, 0),
		Vector3.new(x + 6, podium, z + 6),
		trim,
		Enum.Material.Concrete,
		true,
		"Podium"
	)
	local band = box(
		kit,
		base * CFrame.new(0, podium * 0.4, 0),
		Vector3.new(x + 6.3, B.floor * 0.5, z + 6.3),
		C.WindowDay,
		Enum.Material.Glass,
		false,
		"Windows",
		false
	)
	band:AddTag(WorldConfig.Tags.Window)

	-- shaft: body, facade panels, belts, corner fins
	box(kit, base * CFrame.new(0, lower / 2, 0), Vector3.new(x, lower, z), color, material, true, "Tower")
	local faceOptions: Facades.FaceOptions = { style = shape.style, look = shape.look, frame = frame, rng = rng }
	Facades.addFaces(kit, base, x, z, podium, lower, faceOptions)
	belts(kit, base, x, z, podium, lower, trim)
	for _, corner in { { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } } do
		box(
			kit,
			base * CFrame.new(corner[1] * x / 2, lower / 2, corner[2] * z / 2),
			Vector3.new(1.2, lower, 1.2),
			trim,
			Enum.Material.Concrete,
			false,
			"Fin",
			false
		)
	end

	-- setback section
	local ux, uz = shape.ux, shape.uz
	if lower < height then
		box(
			kit,
			base * CFrame.new(0, lower + (height - lower) / 2, 0),
			Vector3.new(ux, height - lower, uz),
			color,
			material,
			true,
			"Tower"
		)
		Facades.addFaces(kit, base, ux, uz, lower, height, faceOptions)
		belts(kit, base, ux, uz, lower, height, trim)
	end

	-- crown
	if shape.crown == "flat" then
		box(
			kit,
			base * CFrame.new(0, height + 0.6, 0),
			Vector3.new(ux + 0.8, 1.2, uz + 0.8),
			trim,
			Enum.Material.Concrete,
			true,
			"Parapet"
		)
		box(
			kit,
			base * CFrame.new(0, height + 5, 0),
			Vector3.new(ux * 0.4, 8, uz * 0.4),
			C.Concrete,
			Enum.Material.Concrete,
			true,
			"Roof"
		)
	else
		if shape.crown == "stepped" then
			box(
				kit,
				base * CFrame.new(0, height + 0.6, 0),
				Vector3.new(ux + 0.8, 1.2, uz + 0.8),
				trim,
				Enum.Material.Concrete,
				true,
				"Parapet"
			)
		end
		for _, piece in Towers.crownPieces(shape) do
			kit:part("Buildings", {
				className = if piece.wedge then "WedgePart" else nil,
				size = piece.size,
				cframe = base * piece.cframe,
				color = if piece.wedge then shape.color:Lerp(Color3.new(0, 0, 0), 0.25) else color,
				material = if piece.wedge then Enum.Material.Glass else material,
				collide = true,
				shadow = true,
				name = piece.name,
			})
		end
		if shape.crown == "slant" and rng:Chance(B.crownStripChance) then
			-- lit ridge along the high edge of the wedge (night only)
			local turns = shape.slantSide
			local along = if turns % 2 == 0 then ux else uz
			local reach = (if turns % 2 == 0 then uz else ux) / 2
			local strip = box(
				kit,
				base
					* CFrame.new(0, height, 0)
					* CFrame.Angles(0, turns * math.pi / 2, 0)
					* CFrame.new(0, shape.crownRise + 0.3, reach - 0.3),
				Vector3.new(along, 0.6, 0.6),
				WorldConfig.NightLooks.crown.day,
				Enum.Material.SmoothPlastic,
				false,
				"CrownStrip",
				false
			)
			strip:SetAttribute("CatsEye", "crown")
			strip:AddTag(WorldConfig.Tags.CatsEye)
		end
	end
	if shape.beacon then
		box(
			kit,
			base * CFrame.new(0, shape.mastBase + B.mastHeight / 2, 0),
			Vector3.new(0.6, B.mastHeight, 0.6),
			C.Metal,
			Enum.Material.Metal,
			false,
			"Mast",
			false
		)
		local beacon = kit:part("Buildings", {
			size = Vector3.new(1, 1, 1),
			cframe = base * CFrame.new(0, shape.mastBase + B.mastHeight + 0.5, 0),
			color = WorldConfig.Windows.beaconOff,
			material = Enum.Material.SmoothPlastic,
			shape = Enum.PartType.Ball,
			name = "Beacon",
		})
		beacon:AddTag(WorldConfig.Tags.Beacon)
	end
end

return Towers
