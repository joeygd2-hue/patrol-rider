--!strict
--[[
	RoadKitConfig — how the modelled road furniture (pack `kit_road`, made by
	assets/blender/roadkit/) and the trees (pack `kit_trees`, made by
	assets/blender/treekit/trees.py) stand along the Beltway, and those of the
	motor pool yard (World/Dressing/StagingYard; its long rows are pack
	`kit_yard`, made by assets/blender/yardkit/yard.py).

	The server builds plain blocks: they collide, stream in and are what you
	see far away or when the experience does not allow meshes. The client puts
	clones of the pieces over them near the camera (World/Build/RoadKit emits
	them, DecorController places them). The blocks are a little slimmer than
	the pieces, so they disappear inside:
	  * a block shows through a piece -> make the block slimmer in
	    WorldConfig.Furniture / Vegetation (tests/specs/world/RoadKit.spec)
	  * a piece looks too dark or too light at night -> its `color` here (it
	    multiplies the colours baked into the mesh)
	  * frame rate drops -> WorldConfig.Decor.radius / lowRadius

	Pieces run along Z; the road is on -X (sizes: assets/export/roadkit/pack/pieces.md).
]]

export type Look = {
	material: Enum.Material,
	color: Color3,
	shadow: boolean,
	transparency: number?,
	reflectance: number?,
	near: boolean?, -- only within WorldConfig.Decor.nearRadius of the camera
	tints: { Color3 }?, -- instead of `color`: one per item variant
}

local RoadKitConfig = {}

RoadKitConfig.packs = { "kit_road", "kit_trees", "kit_yard" }
RoadKitConfig.length = 25 -- studs a piece is long; runs are cut into whole pieces, stretched to fit
RoadKitConfig.overlap = 0.05 -- studs each piece reaches into the next one

local looks: { [string]: Look } = {
	Barrier = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = true },
	GlareScreen = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(190, 190, 190), shadow = false },
	GuardRail = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(215, 218, 222), shadow = true },
	ParapetRail = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(200, 200, 200), shadow = false },
	NoiseWall = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(235, 235, 235), shadow = true },
	NoiseGlass = {
		material = Enum.Material.Glass,
		color = Color3.new(1, 1, 1),
		shadow = false,
		transparency = 0.45,
		reflectance = 0.1,
	},
	LightPole = { material = Enum.Material.Metal, color = Color3.fromRGB(225, 225, 225), shadow = false },
	Gantry = { material = Enum.Material.Metal, color = Color3.fromRGB(225, 225, 225), shadow = false },
	TunnelWall = { material = Enum.Material.SmoothPlastic, color = Color3.new(1, 1, 1), shadow = false },
	TunnelSign = { material = Enum.Material.Metal, color = Color3.new(1, 1, 1), shadow = false },
	TunnelSignLens = { material = Enum.Material.Neon, color = Color3.fromRGB(200, 200, 200), shadow = false },
	DeckSpan = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = false },
	DeckPierCap = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = false },
	DeckPierShaft = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = false },
	DeckPierBase = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = false },
}
-- The motor pool yard. Lens colours of YardLampLens and CarParkTubes come from
-- DressingConfig.Looks (YardLens, ParkLens): they are dark by day.
--   metal glares white in headlights -> SmoothPlastic instead of Metal
do
	local white = Color3.new(1, 1, 1)
	local pale = Color3.fromRGB(216, 212, 200)
	local function yard(name: string, material: Enum.Material, shadow: boolean, color: Color3?)
		looks[name] = { material = material, color = color or white, shadow = shadow }
	end
	yard("KerbRow", Enum.Material.Concrete, false, pale)
	yard("StallRow", Enum.Material.SmoothPlastic, false, Color3.fromRGB(180, 180, 180))
	yard("YardLamp", Enum.Material.Metal, false)
	yard("YardLampLens", Enum.Material.SmoothPlastic, false)
	yard("GateArch", Enum.Material.Metal, true)
	yard("Cladding", Enum.Material.Metal, false)
	yard("BayPortal", Enum.Material.Metal, false)
	yard("BayPortalLens", Enum.Material.Neon, false, Color3.fromRGB(255, 236, 204))
	yard("TwoPostLift", Enum.Material.Metal, false)
	yard("Bollard", Enum.Material.SmoothPlastic, false)
	yard("DisplayPlinth", Enum.Material.SmoothPlastic, false, Color3.fromRGB(176, 176, 172))
	yard("CarCover", Enum.Material.Fabric, true)
	yard("Storefront", Enum.Material.Metal, false)
	yard("CarParkFront", Enum.Material.Concrete, false)
	yard("CarParkTubes", Enum.Material.SmoothPlastic, false)
	looks.StorefrontLens = {
		material = Enum.Material.Glass,
		color = Color3.fromRGB(190, 214, 226),
		shadow = false,
		transparency = 0.6,
	}
end

-- Trees: the crown is drawn at every distance, "<name>Leaf" only near the
-- camera. Tints multiply the painted colours; the last two are for trees far
-- from the road (darker and bluer).
--   trees too dark at night            -> lighten the tints
--   trees look like plastic            -> try another `material` (rough ones: Grass, Fabric)
--   frame rate drops between the trees -> WorldConfig.Decor.nearRadius
local function tree(name: string, tints: { Color3 })
	local material = Enum.Material.Grass
	looks[name] = { material = material, color = tints[1], tints = tints, shadow = true }
	looks[name .. "Leaf"] = { material = material, color = tints[1], tints = tints, shadow = false, near = true }
end
local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end
RoadKitConfig.trees = {
	near = 4, -- tints for trees near the road, the rest are far ones
	broadleaf = { "Oak", "Lime", "Elm" },
	conifer = { "Spruce", "Spruce", "Pine" },
	height = { Oak = 26, Lime = 26, Elm = 26, Spruce = 29, Pine = 28 } :: { [string]: number }, -- as modelled, studs
	bushChance = 0.35, -- a bush beside a tree of a dense clump
}
for _, name in { "Oak", "Lime", "Elm", "Bush" } do
	tree(name, {
		rgb(255, 255, 255),
		rgb(236, 248, 226),
		rgb(255, 246, 214),
		rgb(222, 236, 224),
		rgb(196, 212, 214),
		rgb(184, 204, 214),
	})
end
for _, name in { "Spruce", "Pine" } do
	tree(name, {
		rgb(255, 255, 255),
		rgb(230, 244, 236),
		rgb(246, 250, 226),
		rgb(218, 230, 228),
		rgb(196, 212, 218),
		rgb(184, 204, 216),
	})
end
RoadKitConfig.looks = looks

-- Heights above the road surface, offsets from the lane edge (studs).
RoadKitConfig.glareLift = 3.55 -- on top of the median barrier
RoadKitConfig.railOut = 0.35 -- post line of the guard rail, outward from the paved edge
RoadKitConfig.parapet = { lift = 3, inset = 0.4 } -- on the bridge parapet
RoadKitConfig.poleLens = 29.6 -- height of the lamp lenses on the modelled pole
RoadKitConfig.gantry = { span = 100, height = 28.6 } -- between the leg centres, top of the truss
-- Tunnel wall: kerb `depth` studs in front of the wall the server built; the
-- server stops cars at the kerb (Structures "TunnelKerb").
RoadKitConfig.tunnel = { depth = 2.42, signEvery = 150, signHeight = 9, signOut = 2.12 }
-- Raised roads along the Beltway: span length, soffit under the road surface,
-- pillar piece sizes (x, y, z) and the largest offset between a pillar and
-- its road that the modelled pillar head can bridge.
RoadKitConfig.deck = {
	span = 50,
	width = 34,
	soffit = 6.9,
	cap = Vector3.new(19, 7, 9),
	shaft = Vector3.new(8, 10, 9),
	lean = 13,
}

return RoadKitConfig
