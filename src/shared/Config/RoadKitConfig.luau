--!strict
--[[
	RoadKitConfig — how the modelled road furniture (pack `kit_road`, made by
	assets/blender/roadkit/) stands along the expressway, and the buildings and
	masts of the start lot (pack `kit_spawn`, made by assets/blender/spawn/;
	World/Dressing/StagingYard).

	The server builds plain blocks: they collide, stream in and are what you
	see far away or when the experience does not allow meshes. The client puts
	clones of the pieces over them near the camera (World/Build/RoadKit emits
	them, DecorController places them). The blocks are a little slimmer than
	the pieces, so they disappear inside:
	  * a block shows through a piece -> make the block slimmer in
	    WorldConfig.Furniture (tests/specs/world/RoadKit.spec)
	  * a piece looks too dark or too light at night -> its `color` here (it
	    multiplies the colours baked into the mesh)
	  * frame rate drops -> WorldConfig.Decor.radius / lowRadius
	Only pieces with a look here are built; the packs may hold more.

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

RoadKitConfig.packs = { "kit_road", "kit_spawn" }
RoadKitConfig.length = 25 -- studs a piece is long; runs are cut into whole pieces, stretched to fit
RoadKitConfig.overlap = 0.05 -- studs each piece reaches into the next one

local looks: { [string]: Look } = {
	Barrier = { material = Enum.Material.Concrete, color = Color3.fromRGB(216, 212, 200), shadow = true },
	GlareScreen = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(190, 190, 190), shadow = false },
	ParapetRail = {
		material = Enum.Material.SmoothPlastic,
		color = Color3.fromRGB(200, 200, 200),
		shadow = false,
		near = true,
	},
	LightPole = { material = Enum.Material.Metal, color = Color3.fromRGB(225, 225, 225), shadow = false },
	Gantry = { material = Enum.Material.Metal, color = Color3.fromRGB(225, 225, 225), shadow = false },
	TunnelWall = { material = Enum.Material.SmoothPlastic, color = Color3.new(1, 1, 1), shadow = false },
	TunnelSign = { material = Enum.Material.Metal, color = Color3.new(1, 1, 1), shadow = false },
	TunnelSignLens = { material = Enum.Material.Neon, color = Color3.fromRGB(200, 200, 200), shadow = false },
}
-- The start lot: its masts (pack kit_road; the lens colour comes from
-- DressingConfig.Looks.YardLens, dark by day) and the two buildings (kit_spawn).
do
	local white = Color3.new(1, 1, 1)
	local function lot(name: string, material: Enum.Material, shadow: boolean, color: Color3?)
		looks[name] = { material = material, color = color or white, shadow = shadow }
	end
	lot("YardLamp", Enum.Material.Metal, false)
	lot("YardLampLens", Enum.Material.SmoothPlastic, false)
	for _, name in { "Dealership", "DealershipPylon", "Workshop" } do
		lot(name, Enum.Material.SmoothPlastic, true)
	end
	-- (at full white the lamps and the blue line bloom: local session, 23 Dec)
	for _, name in { "DealershipLens", "DealershipPylonLens", "WorkshopLens" } do
		lot(name, Enum.Material.Neon, false, Color3.fromRGB(150, 150, 150))
	end
	for _, name in { "DealershipGlass", "WorkshopGlass" } do
		looks[name] = {
			material = Enum.Material.Glass,
			color = Color3.fromRGB(196, 216, 228),
			shadow = false,
			transparency = 0.6,
		}
	end
end
RoadKitConfig.looks = looks

-- Heights above the road surface, offsets from the lane edge (studs).
RoadKitConfig.glareLift = 3.55 -- on top of the median barrier
RoadKitConfig.poleLens = 29.6 -- height of the lamp lenses on the modelled pole
RoadKitConfig.gantry = { span = 100, height = 28.6 } -- between the leg centres, top of the truss
-- Tunnel wall: kerb `depth` studs in front of the wall the server built; the
-- server stops cars at the kerb (Build/Expressway "TunnelKerb").
RoadKitConfig.tunnel = { depth = 2.42, signEvery = 150, signHeight = 9, signOut = 2.12 }

return RoadKitConfig
