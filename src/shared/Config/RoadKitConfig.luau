--!strict
--[[
	RoadKitConfig — how the modelled road furniture (pack `kit_road`, made by
	assets/blender/roadkit/) stands along the Beltway.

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
}

local RoadKitConfig = {}

RoadKitConfig.pack = "kit_road"
RoadKitConfig.length = 25 -- studs a piece is long; runs are cut into whole pieces, stretched to fit
RoadKitConfig.overlap = 0.05 -- studs each piece reaches into the next one

local looks: { [string]: Look } = {
	Barrier = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = true },
	GlareScreen = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(190, 190, 190), shadow = false },
	GuardRail = { material = Enum.Material.Metal, color = Color3.fromRGB(215, 218, 222), shadow = true },
	ParapetRail = { material = Enum.Material.Metal, color = Color3.fromRGB(200, 200, 200), shadow = false },
	NoiseWall = { material = Enum.Material.Metal, color = Color3.fromRGB(235, 235, 235), shadow = true },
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
