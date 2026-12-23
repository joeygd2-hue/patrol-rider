--!strict
--[[
	RoadKitConfig — how the modelled road furniture (packs `kit_road`, made by
	assets/blender/roadkit/, `kit_highway`, by assets/blender/highway/, and
	`kit_skyline`, chosen parts of assets/blender/skyline/)
	stands along the expressway, and the buildings and masts of the start lot
	(pack `kit_spawn`, made by assets/blender/spawn/; World/Dressing/StagingYard).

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

	Pieces run along Z; the road is on -X (sizes: pieces.md
	beside each pack in assets/export/).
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

RoadKitConfig.packs = { "kit_road", "kit_highway", "kit_spawn", "kit_skyline" }
RoadKitConfig.length = 25 -- studs a piece is long; runs are cut into whole pieces, stretched to fit
RoadKitConfig.overlap = 0.05 -- studs each piece reaches into the next one

-- Concrete under a white tint comes out sand-coloured in the engine; this
-- cool tint reads as grey concrete at any hour.
local CONCRETE = Color3.fromRGB(196, 204, 218)
local METAL = Color3.fromRGB(225, 225, 225)
local WHITE = Color3.new(1, 1, 1)

local looks: { [string]: Look } = {
	Barrier = { material = Enum.Material.Concrete, color = CONCRETE, shadow = true },
	GlareScreen = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(190, 190, 190), shadow = false },
	DeckEdge = { material = Enum.Material.Concrete, color = CONCRETE, shadow = false, near = true },
	NoiseWall18 = { material = Enum.Material.Metal, color = METAL, shadow = false },
	NoiseWall18Glass = {
		material = Enum.Material.Glass,
		color = Color3.fromRGB(196, 216, 228),
		shadow = false,
		transparency = 0.6,
		near = true,
	},
	PierSingle = { material = Enum.Material.Concrete, color = CONCRETE, shadow = true, near = true },
	PierSingleShaft = { material = Enum.Material.Concrete, color = CONCRETE, shadow = true, near = true },
	PierSingleBase = { material = Enum.Material.Concrete, color = CONCRETE, shadow = false, near = true },
	LightPole = { material = Enum.Material.Metal, color = METAL, shadow = false },
	WallLamp = { material = Enum.Material.Metal, color = METAL, shadow = false },
	SignBridge = { material = Enum.Material.Metal, color = METAL, shadow = false },
	SignBridgeSingle = { material = Enum.Material.Metal, color = METAL, shadow = false },
	TunnelPortal70 = { material = Enum.Material.Concrete, color = CONCRETE, shadow = true },
	TunnelPortal106 = { material = Enum.Material.Concrete, color = CONCRETE, shadow = true },
	RampNose = { material = Enum.Material.SmoothPlastic, color = Color3.fromRGB(230, 230, 230), shadow = true },
	TunnelTile = { material = Enum.Material.SmoothPlastic, color = WHITE, shadow = false },
	TunnelTileLens = { material = Enum.Material.Neon, color = Color3.fromRGB(255, 232, 196), shadow = false },
	TunnelCeiling = { material = Enum.Material.SmoothPlastic, color = WHITE, shadow = false },
	TunnelSign = { material = Enum.Material.Metal, color = WHITE, shadow = false },
	TunnelSignLens = { material = Enum.Material.Neon, color = Color3.fromRGB(200, 200, 200), shadow = false },
	BridgeTower = { material = Enum.Material.SmoothPlastic, color = WHITE, shadow = true },
}
-- The start lot: its masts (pack kit_road; the lens colour comes from
-- DressingConfig.Looks.YardLens, dark by day) and the two buildings (kit_spawn).
do
	local function lot(name: string, material: Enum.Material, shadow: boolean, color: Color3?)
		looks[name] = { material = material, color = color or WHITE, shadow = shadow }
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
-- Towers of the second row: walls, and the windows in three groups (Dressing/
-- CityKit lights one of them at night).
for _, tower in { "TowerA", "TowerB", "TowerC", "SlabA" } do
	looks[tower .. "Mid"] = { material = Enum.Material.SmoothPlastic, color = WHITE, shadow = false }
	for _, group in { "A", "B", "C" } do
		looks[tower .. "MidLens" .. group] = {
			material = Enum.Material.SmoothPlastic,
			color = Color3.fromRGB(52, 66, 84),
			shadow = false,
			reflectance = 0.25,
		}
	end
end
RoadKitConfig.looks = looks

-- Heights above the road surface, offsets from the lane edge (studs).
RoadKitConfig.glareLift = 3.55 -- on top of the median barrier
RoadKitConfig.poleLens = 29.6 -- height of the lamp lenses on the modelled pole
-- Tunnel mouth: the front stands `out` studs before the tunnel; the middle of
-- its name board over the road.
RoadKitConfig.portal = { out = 0.8, board = 23.4, boardColor = Color3.fromRGB(30, 32, 36) }
-- Deck edge: made a little thicker and set toward the road, so that the
-- server's wall stays inside it in every bend; a hair under the asphalt,
-- whose edge it shares.
RoadKitConfig.edge = { inward = 0.75, wide = 1.4, drop = 0.03 }
-- Noise wall: its middle `out` studs outside the paved edge, on top of the
-- outer wall at `foot`. The server's two plain strips stand behind the louvred
-- panels (`low` tall) and behind the leaning top; between them it is open,
-- like the clear band. `at` and `up`: middle of the top strip from the foot's.
RoadKitConfig.noise = {
	out = 0.44,
	foot = 3.47,
	low = 6.4,
	top = { out = -1.05, up = 13, length = 3.1, lean = math.rad(-40) },
	color = Color3.fromRGB(122, 130, 136),
}
RoadKitConfig.pier = { head = 30, height = 7, shaft = 10, base = 3 } -- sizes of the pier's pieces
-- Sign bridges: between the leg centres (two panels `panel` left and right of
-- the middle, or one in the middle), the panels' height and distance, the truss.
RoadKitConfig.signBridge = { span = 64, single = 40, panel = 13.5, panelHeight = 23.5, panelOut = 2.12, chord = 24 }
RoadKitConfig.ceiling = 38 -- width of a ceiling piece
-- Bridge tower: from the road's middle to a leg's, its top and its foot over
-- the deck, and the middle heights of its three beams.
RoadKitConfig.tower = { leg = 52, top = 278.2, beams = { -12, 129, 260 }, beamHeights = { 9, 9, 8 } }
-- Tunnel wall: kerb `depth` studs in front of the wall the server built; the
-- server stops cars at the kerb (Build/Expressway "TunnelKerb"). `gap` = the
-- tiles stand that far off the server's wall, or it shows through in bends.
RoadKitConfig.tunnel = { depth = 2.42, gap = 0.15, signEvery = 150, signHeight = 9, signOut = 2.12 }

return RoadKitConfig
