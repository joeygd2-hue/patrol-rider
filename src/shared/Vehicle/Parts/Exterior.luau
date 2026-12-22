--!strict
--[[
	Exterior — the part-built body shell.

	`core` builds the eleven panels every car has: a dark underbody that
	fills the wheel wells, front and rear fascias below the arch line, front
	and rear sections above the wheels, two door skins, the glass greenhouse
	(windscreen wedge, side glass, rear glass wedge) and the roof. The wheel
	openings are real gaps between those panels.

	`details` is a priority-ordered list of optional extras (grille, hood,
	mirrors, bumpers, pillars ...). The builder adds them in order while the
	instance budget allows (ARCHITECTURE §9: 120 per drivable car, joints
	included), so raising the budget adds detail without code changes.

	Wedge orientation (research/05 §12.2, engine convention): the slope rises
	toward +Z, i.e. a default wedge is a windscreen for a car facing -Z.
]]

local Kit = require(script.Parent.Kit)
local Geometry = require(script.Parent.Geometry)

type Kit = Kit.Kit
type Layout = Geometry.Layout

export type Detail = {
	name: string,
	parts: number, -- parts this detail adds (each costs a part and a joint)
	when: ((g: Layout) -> boolean)?,
	build: (kit: Kit, parent: Instance, g: Layout) -> (),
}

local Exterior = {}

local WHITE = Color3.fromRGB(236, 238, 242)
local BLACK = Color3.fromRGB(22, 23, 26)
local TRIM = Color3.fromRGB(38, 40, 44)
local GLASS = Color3.fromRGB(20, 24, 30)
local CHROME = Color3.fromRGB(200, 203, 208)

local Smooth = Enum.Material.SmoothPlastic
local WEDGE = Enum.PartType.Wedge
local CYLINDER = Enum.PartType.Cylinder
local FLIP = CFrame.Angles(0, math.pi, 0)

Exterior.GLASS_TRANSPARENCY = 0.3

local function paint(
	kit: Kit,
	parent: Instance,
	name: string,
	panel: string,
	size: Vector3,
	cf: CFrame,
	shape: Enum.PartType?
): Part
	return Kit.part(
		kit,
		parent,
		name,
		size,
		cf,
		WHITE,
		Smooth,
		{ skin = "paint", panel = panel, shape = shape, reflectance = 0.08 }
	)
end

local function glass(kit: Kit, parent: Instance, name: string, size: Vector3, cf: CFrame, shape: Enum.PartType?): Part
	return Kit.part(kit, parent, name, size, cf, GLASS, Enum.Material.Glass, {
		skin = "glass",
		shape = shape,
		transparency = Exterior.GLASS_TRANSPARENCY,
		reflectance = 0.15,
		shadow = false,
	})
end

-- Door skin thickness: thick enough to meet the inset glass at the shoulder.
function Exterior.doorThickness(g: Layout): number
	return math.max(0.4, (g.W - g.gw) / 2 + 0.1)
end

-- Builds the eleven core panels into `parent` (the Body model). Never yields.
function Exterior.core(kit: Kit, parent: Instance, g: Layout)
	local W, ride = g.W, g.ride
	local underTop = g.archTop + 0.1
	Kit.part(
		kit,
		parent,
		"Underbody",
		Vector3.new(W - 0.7, underTop - ride, g.L - 0.3),
		CFrame.new(0, ride + (underTop - ride) / 2, 0),
		BLACK,
		Smooth,
		{ skin = "black" }
	)

	local fasciaH = g.archTop - g.lipTop
	paint(
		kit,
		parent,
		"FrontFascia",
		"fascia",
		Vector3.new(W, fasciaH, g.archFrontF - g.front),
		CFrame.new(0, g.lipTop + fasciaH / 2, (g.front + g.archFrontF) / 2)
	)
	paint(
		kit,
		parent,
		"RearFascia",
		"fascia",
		Vector3.new(W, fasciaH, g.rear - g.archRearR),
		CFrame.new(0, g.lipTop + fasciaH / 2, (g.archRearR + g.rear) / 2)
	)

	local sectionH = g.fenderTop - g.archTop
	paint(
		kit,
		parent,
		"Front",
		"front",
		Vector3.new(W, sectionH, g.archRearF - g.front),
		CFrame.new(0, g.archTop + sectionH / 2, (g.front + g.archRearF) / 2)
	)
	paint(
		kit,
		parent,
		"Rear",
		"rear",
		Vector3.new(W, sectionH, g.rear - g.archFrontR),
		CFrame.new(0, g.archTop + sectionH / 2, (g.archFrontR + g.rear) / 2)
	)

	local thick = Exterior.doorThickness(g)
	local doorH = g.belt - ride
	local doorLen = g.archFrontR - g.archRearF
	local doorZ = (g.archRearF + g.archFrontR) / 2
	for _, side in { -1, 1 } do
		paint(
			kit,
			parent,
			if side < 0 then "DoorL" else "DoorR",
			"door",
			Vector3.new(thick, doorH, doorLen),
			CFrame.new(side * (W / 2 - thick / 2), ride + doorH / 2, doorZ)
		)
	end

	local glassY = g.belt + g.gh / 2
	glass(
		kit,
		parent,
		"Windscreen",
		Vector3.new(g.gw, g.gh, g.wsTop - g.wsBase),
		CFrame.new(0, glassY, (g.wsBase + g.wsTop) / 2),
		WEDGE
	)
	glass(
		kit,
		parent,
		"SideGlass",
		Vector3.new(g.gw, g.gh, g.rgTop - g.wsTop),
		CFrame.new(0, glassY, (g.wsTop + g.rgTop) / 2)
	)
	glass(
		kit,
		parent,
		"RearGlass",
		Vector3.new(g.gw, g.gh, g.rgBase - g.rgTop),
		CFrame.new(0, glassY, (g.rgTop + g.rgBase) / 2) * FLIP,
		WEDGE
	)
	paint(
		kit,
		parent,
		"Roof",
		"roof",
		Vector3.new(g.gw + 0.08, g.roofT, g.rgTop - g.wsTop + 0.2),
		CFrame.new(0, g.H - g.roofT / 2, (g.wsTop + g.rgTop) / 2)
	)
end

-- Number of parts `core` creates.
Exterior.CORE_PARTS = 11

local function detailPart(
	kit: Kit,
	parent: Instance,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	skin: string,
	panel: string?,
	shape: Enum.PartType?
): Part
	return Kit.part(kit, parent, name, size, cf, color, material, {
		skin = skin,
		panel = panel,
		shape = shape,
		optional = "detail",
		reflectance = if skin == "chrome" then 0.35 elseif skin == "paint" then 0.08 else nil,
	})
end

-- Optional exterior extras, most valuable first.
Exterior.details = {
	{
		name = "Grille",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local h = math.min(0.55, (g.archTop - g.lipTop) * 0.45)
			detailPart(
				kit,
				parent,
				"Grille",
				Vector3.new(g.W * 0.42, h, 0.1),
				CFrame.new(0, g.archTop - 0.06 - h / 2, g.front - 0.03),
				BLACK,
				Smooth,
				"black"
			)
		end,
	},
	{
		name = "Hood",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			-- stop short of the windscreen so the raised cowl never pokes through the glass
			local back = math.min(g.archRearF, g.wsBase + 0.05)
			local rise = math.max(g.profile.nose, 0.08)
			detailPart(
				kit,
				parent,
				"Hood",
				Vector3.new(g.W - 0.4, rise, back - g.front - 0.1),
				CFrame.new(0, g.fenderTop + rise / 2, (g.front + 0.1 + back) / 2),
				WHITE,
				Smooth,
				"paint",
				"hood",
				WEDGE
			)
		end,
	},
	{
		name = "Mirrors",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local z = math.max(g.wsBase, g.archRearF) + 0.45
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "MirrorL" else "MirrorR",
					Vector3.new(0.5, 0.32, 0.24),
					CFrame.new(side * (g.W / 2 + 0.2), g.belt + 0.3, z),
					WHITE,
					Smooth,
					"paint",
					"mirror"
				)
			end
		end,
	},
	{
		name = "Trunk",
		parts = 1,
		when = function(g: Layout): boolean
			return not g.profile.hatch
		end,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local start = math.max(g.rgBase, g.archFrontR) + 0.08
			detailPart(
				kit,
				parent,
				"Trunk",
				Vector3.new(g.W - 0.4, 0.08, g.rear - start - 0.12),
				CFrame.new(0, g.fenderTop + 0.04, (start + g.rear - 0.12) / 2),
				WHITE,
				Smooth,
				"paint",
				"trunk"
			)
		end,
	},
	{
		name = "Bumpers",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local y = g.lipTop + 0.22
			detailPart(
				kit,
				parent,
				"FrontBumper",
				Vector3.new(g.W + 0.06, 0.26, 0.28),
				CFrame.new(0, y, g.front + 0.08),
				TRIM,
				Smooth,
				"trim"
			)
			detailPart(
				kit,
				parent,
				"RearBumper",
				Vector3.new(g.W + 0.06, 0.26, 0.28),
				CFrame.new(0, y, g.rear - 0.08),
				TRIM,
				Smooth,
				"trim"
			)
		end,
	},
	{
		name = "RoofRails",
		parts = 2,
		when = function(g: Layout): boolean
			return g.spec.style == "suv"
		end,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local len = (g.rgTop - g.wsTop) * 0.8
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "RailL" else "RailR",
					Vector3.new(0.12, 0.14, len),
					CFrame.new(side * (g.gw / 2 - 0.15), g.H + 0.07, (g.wsTop + g.rgTop) / 2),
					TRIM,
					Smooth,
					"trim"
				)
			end
		end,
	},
	{
		name = "Scoop",
		parts = 1,
		when = function(g: Layout): boolean
			return g.spec.style == "muscle"
		end,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local z = (g.front + math.min(g.archRearF, g.wsBase)) / 2
			detailPart(
				kit,
				parent,
				"Scoop",
				Vector3.new(g.W * 0.24, 0.22, 1.6),
				CFrame.new(0, g.fenderTop + g.profile.nose + 0.08, z),
				BLACK,
				Smooth,
				"black",
				nil,
				WEDGE
			)
		end,
	},
	{
		name = "Intakes",
		parts = 2,
		when = function(g: Layout): boolean
			return g.spec.style == "super" or g.spec.style == "gt"
		end,
		build = function(kit: Kit, parent: Instance, g: Layout)
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "IntakeL" else "IntakeR",
					Vector3.new(0.06, (g.belt - g.ride) * 0.45, 1.3),
					CFrame.new(side * (g.W / 2 + 0.02), g.ride + (g.belt - g.ride) * 0.55, g.archFrontR - 0.85),
					BLACK,
					Smooth,
					"black"
				)
			end
		end,
	},
	{
		name = "Exhaust",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			detailPart(
				kit,
				parent,
				"Exhaust",
				Vector3.new(0.5, 0.26, 0.26),
				CFrame.new(g.W * 0.3, g.ride + 0.2, g.rear - 0.05) * CFrame.Angles(0, math.pi / 2, 0),
				CHROME,
				Enum.Material.Metal,
				"chrome",
				nil,
				CYLINDER
			)
		end,
	},
	{
		name = "BPillars",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local z = if g.profile.doors >= 4 then (g.wsTop + g.rgTop) / 2 - 0.2 else g.rgTop - 0.35
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "PillarL" else "PillarR",
					Vector3.new(0.06, g.gh, 0.3),
					CFrame.new(side * (g.gw / 2 + 0.02), g.belt + g.gh / 2, z),
					BLACK,
					Smooth,
					"black"
				)
			end
		end,
	},
	{
		name = "SideSkirts",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local len = g.archFrontR - g.archRearF - 0.1
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "SkirtL" else "SkirtR",
					Vector3.new(0.08, 0.24, len),
					CFrame.new(side * (g.W / 2 + 0.03), g.ride + 0.12, (g.archRearF + g.archFrontR) / 2),
					TRIM,
					Smooth,
					"trim"
				)
			end
		end,
	},
	{
		name = "APillars",
		parts = 2,
		build = function(kit: Kit, parent: Instance, g: Layout)
			local run = g.wsTop - g.wsBase
			local length = math.sqrt(run * run + g.gh * g.gh)
			local tilt = math.atan2(g.gh, run)
			for _, side in { -1, 1 } do
				detailPart(
					kit,
					parent,
					if side < 0 then "APillarL" else "APillarR",
					Vector3.new(0.14, 0.08, length),
					CFrame.new(side * (g.gw / 2 - 0.05), g.belt + g.gh / 2, (g.wsBase + g.wsTop) / 2)
						* CFrame.Angles(-tilt, 0, 0),
					BLACK,
					Smooth,
					"black"
				)
			end
		end,
	},
	{
		name = "Antenna",
		parts = 1,
		build = function(kit: Kit, parent: Instance, g: Layout)
			detailPart(
				kit,
				parent,
				"Antenna",
				Vector3.new(0.05, 0.9, 0.05),
				CFrame.new(g.gw * 0.25, g.H + 0.45, g.rgTop - 0.3),
				BLACK,
				Smooth,
				"black"
			)
		end,
	},
} :: { Detail }

return Exterior
