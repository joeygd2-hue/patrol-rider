--!strict
--[[
	Lightbar — emergency light modules: roof bars (classic, low-profile LED,
	pro LED with takedown, interior visor, retro beacon) and auxiliary pairs
	(grille, mirror, rear deck, rear amber advisor, push-bar strobes).

	Every light module is a part in the vehicle's `Lightbar` model named
	L1.., R1.., W1, B1 or <Aux>L/<Aux>R, with attributes:
	  Group  "primary" (roof bar) | "secondary" (rear deck / advisor)
	         | "warning" (grille, mirror, push) | "takedown" (forward white)
	  Side   "L" | "R" | "C" (alternates L/R colours) | "W" | "A"
	  Index  1 = outermost
	  Pos    physical side "L" | "R" | "C"
	  Color  colour name from Config/LightPatterns under the car's scheme
	  OnColor / OffColor  Color3 (OffColor is the dark lens)
	Built dark; EmergencyLightsController animates them on the client.
	Part budgets: roof bar <= 5 parts, aux <= 2 (VehicleBuilder budget).
]]

local Shared = script.Parent.Parent
local LightPatterns = require(Shared.Config.LightPatterns)
local Kit = require(script.Parent.Parts.Kit)
local Geometry = require(script.Parent.Parts.Geometry)

type Kit = Kit.Kit
type Layout = Geometry.Layout

local Lightbar = {}

Lightbar.KINDS = { "none", "classic", "led", "pro", "visor", "beacon" }
Lightbar.AUX = { "none", "grille", "mirror", "deck", "advisor", "push" }
Lightbar.MAX_BAR_PARTS = 5
Lightbar.MAX_AUX_PARTS = 2

local HOUSING = Color3.fromRGB(20, 20, 22)

type ModuleSpec = {
	name: string,
	group: string,
	side: string,
	index: number,
	size: Vector3,
	offset: CFrame,
	shape: Enum.PartType?,
}

-- Writes colour attributes and the dark-lens state for one module.
local function colorModule(part: BasePart, schemeId: string)
	local side = part:GetAttribute("Side") :: string? or "L"
	local name = LightPatterns.colorFor(schemeId, side)
	local look = LightPatterns.colors[name]
	part:SetAttribute("Color", name)
	part:SetAttribute("OnColor", look.on)
	part:SetAttribute("OffColor", look.off)
	if side == "C" then
		local other = LightPatterns.colors[LightPatterns.colorFor(schemeId, "R")]
		part:SetAttribute("AltColor", other.on)
	end
	part.Color = look.off
end

local function module(kit: Kit, parent: Instance, spec: ModuleSpec, base: CFrame, schemeId: string): BasePart
	local part =
		Kit.part(kit, parent, spec.name, spec.size, base * spec.offset, Color3.new(0, 0, 0), Enum.Material.Glass, {
			skin = "light",
			optional = "accessory",
			shadow = false,
			shape = spec.shape,
			transparency = 0.05,
		})
	part:SetAttribute("Group", spec.group)
	if spec.group == "primary" then
		-- WorldConfig.Tags.WetReflect: the lit roof bar reflects on wet roads
		part:AddTag("WetReflect")
	end
	part:SetAttribute("Side", spec.side)
	part:SetAttribute("Index", spec.index)
	-- physical position: first letter of a bar name (L1), last of an aux name (DeckR)
	local first, last = string.sub(spec.name, 1, 1), string.sub(spec.name, -1)
	part:SetAttribute(
		"Pos",
		if last == "L" or last == "R" then last elseif first == "L" or first == "R" then first else "C"
	)
	colorModule(part, schemeId)
	return part
end

-- Roof-bar module specs for a kind, relative to the mount (roof top centre).
local function barSpecs(kind: string, width: number): { ModuleSpec }
	local specs: { ModuleSpec } = {}
	if kind == "classic" or kind == "led" then
		local h = if kind == "classic" then 0.26 else 0.17
		local y = if kind == "classic" then 0.14 + h / 2 else h / 2
		local seg = width / 4
		local names = { "L1", "L2", "R2", "R1" }
		for i, name in names do
			local side = string.sub(name, 1, 1)
			table.insert(specs, {
				name = name,
				group = "primary",
				side = side,
				index = tonumber(string.sub(name, 2)) :: number,
				size = Vector3.new(seg - 0.05, h, if kind == "classic" then 0.62 else 0.5),
				offset = CFrame.new((i - 2.5) * seg, y, 0),
			})
		end
	elseif kind == "pro" then
		local seg = width / 5
		local names = { "L1", "L2", "W1", "R2", "R1" }
		for i, name in names do
			local side = string.sub(name, 1, 1)
			table.insert(specs, {
				name = name,
				group = if side == "W" then "takedown" else "primary",
				side = side,
				index = tonumber(string.sub(name, 2)) :: number,
				size = Vector3.new(seg - 0.04, 0.16, 0.48),
				offset = CFrame.new((i - 3) * seg, 0.08, 0),
			})
		end
	elseif kind == "beacon" then
		table.insert(specs, {
			name = "B1",
			group = "primary",
			side = "C",
			index = 1,
			size = Vector3.new(0.7, 0.7, 0.7),
			offset = CFrame.new(0, 0.3, 0),
			shape = Enum.PartType.Ball,
		})
	end
	return specs
end

-- Width of the full-size roof bars on a car, studs. Pure.
function Lightbar.width(g: Layout): number
	return math.min(g.gw * 0.8, 5.2)
end

-- Where a part-built car carries its roof bar (build space). Pure.
function Lightbar.mount(g: Layout): CFrame
	return CFrame.new(0, g.H, g.wsTop + (g.rgTop - g.wsTop) * 0.35)
end

-- Builds a roof bar (or visor) into `parent`. `mount` is the roof-top centre
-- in build space (LookVector forward); `g` places the interior visor.
-- Returns the number of parts made. Never yields.
function Lightbar.build(kit: Kit, parent: Instance, kind: string, mount: CFrame, g: Layout, schemeId: string): number
	local count = 0
	if kind == "visor" then
		local base = CFrame.new(0, g.H - g.roofT - 0.12, g.wsTop + 0.3)
		for _, side in { -1, 1 } do
			module(kit, parent, {
				name = if side < 0 then "L1" else "R1",
				group = "primary",
				side = if side < 0 then "L" else "R",
				index = 1,
				size = Vector3.new(0.9, 0.12, 0.1),
				offset = CFrame.new(side * 0.55, 0, 0),
			}, base, schemeId)
			count += 1
		end
		return count
	end
	local width = Lightbar.width(g)
	if kind == "classic" then
		Kit.part(
			kit,
			parent,
			"Housing",
			Vector3.new(width + 0.1, 0.14, 0.72),
			mount * CFrame.new(0, 0.07, 0),
			HOUSING,
			Enum.Material.SmoothPlastic,
			{
				skin = "black",
				optional = "accessory",
				shadow = false,
			}
		)
		count += 1
	end
	for _, spec in barSpecs(kind, width) do
		module(kit, parent, spec, mount, schemeId)
		count += 1
	end
	return count
end

-- Auxiliary light pair positions (build space) from a body layout.
local function auxSpecs(kind: string, g: Layout): { ModuleSpec }
	local specs: { ModuleSpec } = {}
	local function pair(prefix: string, group: string, side: string?, size: Vector3, at: (s: number) -> CFrame)
		for _, s in { -1, 1 } do
			table.insert(specs, {
				name = prefix .. (if s < 0 then "L" else "R"),
				group = group,
				side = side or (if s < 0 then "L" else "R"),
				index = 1,
				size = size,
				offset = at(s),
			})
		end
	end
	if kind == "grille" then
		pair("Grille", "warning", nil, Vector3.new(0.5, 0.14, 0.08), function(s: number): CFrame
			return CFrame.new(s * g.W * 0.12, g.archTop - 0.32, g.front - 0.09)
		end)
	elseif kind == "mirror" then
		pair("MirrorLight", "warning", nil, Vector3.new(0.12, 0.08, 0.3), function(s: number): CFrame
			return CFrame.new(s * (g.W / 2 + 0.46), g.belt + 0.2, math.max(g.wsBase, g.archRearF) + 0.45)
		end)
	elseif kind == "deck" then
		pair("Deck", "secondary", nil, Vector3.new(1.0, 0.16, 0.12), function(s: number): CFrame
			return CFrame.new(s * g.gw * 0.22, g.belt + 0.14, g.rgBase - 0.3)
		end)
	elseif kind == "advisor" then
		pair("Advisor", "secondary", "A", Vector3.new(1.1, 0.14, 0.18), function(s: number): CFrame
			return CFrame.new(s * g.gw * 0.2, g.fenderTop + 0.1, g.rear - 0.45)
		end)
	elseif kind == "push" then
		pair("Push", "warning", nil, Vector3.new(0.45, 0.12, 0.08), function(s: number): CFrame
			return CFrame.new(s * g.W * 0.2, g.lipTop + 0.25, g.front - 0.2)
		end)
	end
	return specs
end

-- Builds an auxiliary pair into `parent`; returns the number of parts made.
function Lightbar.buildAux(kit: Kit, parent: Instance, kind: string, g: Layout, schemeId: string): number
	local count = 0
	for _, spec in auxSpecs(kind, g) do
		module(kit, parent, spec, CFrame.identity, schemeId)
		count += 1
	end
	return count
end

-- Parts a roof bar kind and an aux kind create (for budget planning).
function Lightbar.partCount(kind: string, auxKind: string?): number
	local bar = if kind == "visor" then 2 elseif kind == "classic" then 5 else #barSpecs(kind, 4)
	local aux = if auxKind and auxKind ~= "none" then 2 else 0
	return bar + aux
end

-- Re-colours every light module under `root` for a colour scheme.
function Lightbar.applyScheme(root: Instance, schemeId: string)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Group") ~= nil then
			colorModule(descendant, schemeId)
		end
	end
end

return Lightbar
