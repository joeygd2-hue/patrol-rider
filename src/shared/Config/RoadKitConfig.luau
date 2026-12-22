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
}
RoadKitConfig.looks = looks

-- Heights above the road surface, offsets from the lane edge (studs).
RoadKitConfig.glareLift = 3.55 -- on top of the median barrier
RoadKitConfig.railOut = 0.35 -- post line of the guard rail, outward from the paved edge
RoadKitConfig.parapet = { lift = 3, inset = 0.4 } -- on the bridge parapet
RoadKitConfig.poleLens = 29.6 -- height of the lamp lenses on the modelled pole

return RoadKitConfig
