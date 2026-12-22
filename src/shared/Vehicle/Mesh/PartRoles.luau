--!strict
--[[
	PartRoles — what each mesh part of a car is: where it hangs, how the
	loadout colours it and how far away it is still drawn.

	One table for both mesh routes, so they cannot drift apart:
	  * mesh packs (`Shared/CarMeshes/<id>`, docs/briefs/round3-contracts.md C3)
	    built on the client by CarMeshController
	  * uploaded templates (`Assets.vehicles.<id>`, Parts/MeshBody)

	Skins are the ones Styles/Colouring knows. "vertex" keeps the colours
	baked into the mesh; "cabin" does too, with a light tint of the seat colour.
]]

export type Role = {
	group: string, -- "body" | "lamp" | "wheel" | "moving" | "quad"
	skin: string,
	panel: string?, -- livery panel of a "paint" skin
	material: Enum.Material,
	reflectance: number,
	color: Color3, -- start colour (white where the mesh has vertex colours)
	shadow: boolean,
	near: boolean, -- drawn only on nearby cars
}

local RoadKitConfig = require(script.Parent.Parent.Parent.Config.RoadKitConfig)

local PartRoles = {}

PartRoles.PANELS = { "door", "roof", "hood", "trunk", "fascia", "front", "rear", "mirror", "spoiler" }
PartRoles.LAMPS = {
	"HeadL",
	"HeadR",
	"TailL",
	"TailR",
	"BrakeL",
	"BrakeR",
	"ReverseL",
	"ReverseR",
	"IndicatorFL",
	"IndicatorFR",
	"IndicatorRL",
	"IndicatorRR",
}
-- Flat rectangles the game draws text and gauges on.
PartRoles.QUADS = { "PlateFront", "PlateRear", "ClusterScreen", "DashScreen" }
-- Parts with a pivot empty of the same name; CockpitController moves them.
PartRoles.MOVING = { "SteeringWheel", "Shifter", "PedalThrottle", "PedalBrake", "NeedleRpm", "NeedleSpeed" }

local WHITE = Color3.new(1, 1, 1)
local SMOOTH = Enum.Material.SmoothPlastic

local function role(group: string, skin: string, options: { [string]: any }?): Role
	local result: any = {
		group = group,
		skin = skin,
		material = SMOOTH,
		reflectance = 0,
		color = WHITE,
		shadow = false,
		near = false,
	}
	if options then
		for key, value in options do
			result[key] = value
		end
	end
	return result
end

local roles: { [string]: Role } = {
	Body = role("body", "paint", { panel = "body", shadow = true }),
	Trim = role("body", "vertex", { reflectance = 0.06, shadow = true }),
	Metal = role("body", "vertex", { reflectance = 0.28 }),
	Glass = role("body", "glass", { material = Enum.Material.Glass, reflectance = 0.1 }),
	Interior = role("body", "cabin", { near = true }),
	-- optional split of the interior, coloured by the loadout like the part-built one
	Interior_seat = role("body", "seat", { material = Enum.Material.Leather, near = true }),
	Interior_dash = role("body", "dash", { near = true }),
	Interior_panel = role("body", "interior", { near = true }),
	WheelRim = role("wheel", "rim", { material = Enum.Material.Metal, reflectance = 0.2 }),
	WheelTire = role("wheel", "tire", {
		material = Enum.Material.Rubber,
		color = Color3.fromRGB(30, 30, 32),
		shadow = true,
	}),
	WheelDisc = role("wheel", "vertex", { reflectance = 0.25, near = true }),
	WheelCaliper = role("wheel", "vertex", { near = true }),
}
roles.RearRim = roles.WheelRim
roles.RearTire = roles.WheelTire
roles.RearDisc = roles.WheelDisc
roles.RearCaliper = roles.WheelCaliper
for _, panel in PartRoles.PANELS do
	roles["Body_" .. panel] = role("body", "paint", { panel = panel, shadow = panel ~= "mirror" })
end
for _, name in PartRoles.LAMPS do
	roles[name] = role("lamp", "lamp")
end
for _, name in PartRoles.QUADS do
	local plate = string.sub(name, 1, 5) == "Plate"
	roles[name] = role("quad", if plate then "plate" else "screen", { near = not plate })
end
for _, name in PartRoles.MOVING do
	roles[name] = role("moving", if name == "SteeringWheel" then "wheel" else "vertex", { near = true })
end
for _, name in { "NeedleRpm", "NeedleSpeed" } do
	roles[name].material = Enum.Material.Neon
end

-- The role of a mesh part by its contract name, nil for unknown names.
function PartRoles.get(name: string): Role?
	return roles[name]
end

-- Pieces of the driver's arms (pack `kit_driver`): cloth and leather, baked colours
local DRIVER = { GloveL = true, GloveR = true, Forearm = true, UpperArm = true }

-- Roles for the police equipment pack (parts called "<item>.<piece>"): `Paint`
-- takes the body colour, `Lens` is clear, `Base` keeps its baked colours, every
-- other piece is a light (its look comes from the part it stands for).
function PartRoles.equipment(piece: string): Role
	if piece == "Paint" then
		return role("body", "paint", { panel = "spoiler", shadow = true })
	elseif piece == "Lens" then
		return role("body", "vertex", { material = Enum.Material.Glass, reflectance = 0.1 })
	elseif piece == "Base" then
		return role("body", "vertex", { reflectance = 0.08, shadow = true })
	elseif DRIVER[piece] then
		return role("body", "vertex", { near = true })
	end
	local road = RoadKitConfig.looks[piece]
	if road then -- road furniture and trees (packs `kit_road`, `kit_trees`)
		return role("body", "vertex", {
			material = road.material,
			color = road.color,
			shadow = road.shadow,
			reflectance = road.reflectance or 0,
		})
	end
	return role("light", "light", { material = Enum.Material.Glass })
end

-- Colour skin for a mesh with or without baked vertex colours: a coloured
-- steering wheel keeps its colours, a plain one takes the loadout's.
function PartRoles.skinFor(found: Role, hasColors: boolean): string
	if hasColors and found.group == "moving" then
		return "vertex"
	end
	return found.skin
end

return PartRoles
