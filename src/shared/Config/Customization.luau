--!strict
--[[
	Customization — garage items for the twenty loadout slots (ARCHITECTURE
	§6.2; prices reviewed by backend).

	Every item has an id, slot, name, price (credits), unlockRank, rarity and
	optional passKey ("vip", "lighting_lab", "siren_pack"). Visual items carry
	a `visual` table: the Vehicle/Styles/Looks fields the item changes, which
	VehicleBuilder.applyLoadout applies. `setup` items are balanced
	performance trade-offs (getSetup) and are never pass-gated.
	`sanitize` is the server's guard on any client-sent loadout.
]]

local Types = require(script.Parent.Parent.Types)
local VehicleCatalog = require(script.Parent.VehicleCatalog)

export type SlotDef = { id: string, name: string, category: string }
export type ItemDef = {
	id: string,
	slot: string,
	name: string,
	price: number,
	unlockRank: number,
	passKey: string?,
	rarity: string,
	visual: { [string]: any }?,
}
export type Setup = {
	id: string,
	finalDrive: number, -- multiplier on the final drive (>1 = shorter gearing: quicker, lower top speed)
	brakeBias: number, -- added to the front brake share (-0.1..0.1)
	steeringRatio: number, -- multiplier on steering rate (>1 = quicker, twitchier)
	grip: number, -- multiplier on rear grip (>1 = more stable, less rotation)
}

type VehicleDef = VehicleCatalog.VehicleDef

local Customization = {}

Customization.slots = {
	{ id = "paint", name = "Paint", category = "Exterior" },
	{ id = "finish", name = "Finish", category = "Exterior" },
	{ id = "livery", name = "Livery", category = "Exterior" },
	{ id = "tint", name = "Window Tint", category = "Exterior" },
	{ id = "rims", name = "Rims", category = "Wheels" },
	{ id = "tires", name = "Tyres", category = "Wheels" },
	{ id = "spoiler", name = "Spoiler", category = "Body" },
	{ id = "pushbar", name = "Push Bar", category = "Body" },
	{ id = "lightbar", name = "Lightbar", category = "Lighting" },
	{ id = "pattern", name = "Flash Pattern", category = "Lighting" },
	{ id = "lightcolor", name = "Light Colours", category = "Lighting" },
	{ id = "aux", name = "Auxiliary Lights", category = "Lighting" },
	{ id = "siren", name = "Siren", category = "Sound" },
	{ id = "horn", name = "Horn", category = "Sound" },
	{ id = "interior", name = "Interior Trim", category = "Interior" },
	{ id = "dash", name = "Dash Theme", category = "Interior" },
	{ id = "seats", name = "Seats", category = "Interior" },
	{ id = "wheel", name = "Steering Wheel", category = "Interior" },
	{ id = "plate", name = "Plate Style", category = "Exterior" },
	{ id = "setup", name = "Performance Setup", category = "Performance" },
} :: { SlotDef }

local items: { [string]: ItemDef } = {}
local bySlot: { [string]: { ItemDef } } = {}
local defaults: { [string]: string } = {}
local setups: { [string]: Setup } = {}

-- Slots whose default is "nothing fitted": a loadout leaves them out, and an
-- absent slot means its default ("spoiler_none" ...). Keeps saved profiles
-- small; Vehicle/Styles/Looks defaults to "none" for these.
Customization.IMPLICIT_SLOTS = { spoiler = true, pushbar = true, aux = true }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- add(slot, id, name, price, rank, rarity, visual, passKey?) ; the first item of a slot is its default
local function add(
	slot: string,
	id: string,
	name: string,
	price: number,
	rank: number,
	rarity: string,
	visual: { [string]: any }?,
	passKey: string?
)
	assert(items[id] == nil, "duplicate item " .. id)
	local item: ItemDef = {
		id = id,
		slot = slot,
		name = name,
		price = price,
		unlockRank = rank,
		rarity = rarity,
		visual = visual,
		passKey = passKey,
	}
	items[id] = item
	local list = bySlot[slot]
	if not list then
		list = {}
		bySlot[slot] = list
		defaults[slot] = id
	end
	table.insert(list, item)
end

-- Paint -------------------------------------------------------------------
add("paint", "paint_black", "Onyx Black", 0, 1, "common", { paint = rgb(22, 23, 26) })
add("paint", "paint_white", "Patrol White", 500, 1, "common", { paint = rgb(236, 238, 242) })
add("paint", "paint_silver", "Silver Line", 800, 1, "common", { paint = rgb(178, 182, 188) })
add("paint", "paint_grey", "Graphite", 800, 1, "common", { paint = rgb(92, 96, 102) })
add("paint", "paint_navy", "Meridian Navy", 1200, 2, "common", { paint = rgb(24, 38, 78) })
add("paint", "paint_midnight", "Midnight Blue", 1800, 3, "uncommon", { paint = rgb(14, 22, 48) })
add("paint", "paint_interceptor", "Interceptor Blue", 2500, 4, "uncommon", { paint = rgb(30, 74, 160) })
add("paint", "paint_red", "Signal Red", 1500, 2, "common", { paint = rgb(168, 28, 32) })
add("paint", "paint_maroon", "Maroon", 2000, 3, "uncommon", { paint = rgb(96, 22, 34) })
add("paint", "paint_forest", "Forest Green", 2000, 3, "uncommon", { paint = rgb(30, 74, 46) })
add("paint", "paint_olive", "Olive Drab", 2400, 4, "uncommon", { paint = rgb(86, 90, 52) })
add("paint", "paint_tan", "Desert Tan", 2400, 4, "uncommon", { paint = rgb(190, 170, 128) })
add("paint", "paint_yellow", "Safety Yellow", 3000, 5, "rare", { paint = rgb(232, 190, 30) })
add("paint", "paint_orange", "Hazard Orange", 3000, 5, "rare", { paint = rgb(222, 104, 26) })
add("paint", "paint_teal", "Harbour Teal", 3500, 6, "rare", { paint = rgb(26, 112, 118) })
add("paint", "paint_purple", "Dusk Violet", 4000, 7, "rare", { paint = rgb(76, 42, 120) })
add("paint", "paint_bronze", "Bronze", 6000, 8, "epic", { paint = rgb(140, 98, 58) })
add("paint", "paint_gunmetal", "Gunmetal", 5000, 6, "rare", { paint = rgb(58, 62, 68) })
add("paint", "paint_gold", "Commissioner Gold", 0, 1, "legendary", { paint = rgb(196, 160, 72) }, "vip")
add("paint", "paint_pearl", "Pearl White", 0, 1, "legendary", { paint = rgb(246, 244, 236) }, "vip")

-- Finish ------------------------------------------------------------------
add("finish", "finish_gloss", "Gloss", 0, 1, "common", { paintMaterial = "SmoothPlastic", paintReflectance = 0.08 })
add("finish", "finish_matte", "Matte", 2500, 3, "uncommon", { paintMaterial = "SmoothPlastic", paintReflectance = 0 })
add("finish", "finish_metallic", "Metallic", 4000, 5, "rare", { paintMaterial = "Metal", paintReflectance = 0.1 })
add("finish", "finish_satin", "Satin", 3000, 4, "uncommon", { paintMaterial = "Plastic", paintReflectance = 0.03 })
add("finish", "finish_pearl", "Pearl", 9000, 6, "epic", { paintMaterial = "SmoothPlastic", paintReflectance = 0.2 })
add("finish", "finish_chrome", "Chrome", 26000, 9, "legendary", { paintMaterial = "Metal", paintReflectance = 0.6 })
add("finish", "finish_deep", "Deep Gloss", 0, 1, "epic", { paintMaterial = "Glass", paintReflectance = 0.12 }, "vip")

-- Rims (rimRatio = rim diameter / tyre diameter) ---------------------------
add(
	"rims",
	"rims_steel",
	"Steel Wheels",
	0,
	1,
	"common",
	{ rim = rgb(46, 48, 52), rimMaterial = "Metal", rimReflectance = 0.05, rimRatio = 0.68 }
)
add(
	"rims",
	"rims_chrome",
	"Chrome Five",
	3000,
	2,
	"uncommon",
	{ rim = rgb(210, 212, 216), rimMaterial = "Metal", rimReflectance = 0.4, rimRatio = 0.72 }
)
add(
	"rims",
	"rims_gunmetal",
	"Gunmetal Split",
	3500,
	3,
	"uncommon",
	{ rim = rgb(70, 74, 80), rimMaterial = "Metal", rimReflectance = 0.15, rimRatio = 0.74 }
)
add(
	"rims",
	"rims_gold",
	"Gold Mesh",
	8000,
	7,
	"epic",
	{ rim = rgb(196, 160, 72), rimMaterial = "Metal", rimReflectance = 0.3, rimRatio = 0.75 }
)
add(
	"rims",
	"rims_white",
	"Rally White",
	4500,
	4,
	"rare",
	{ rim = rgb(232, 232, 230), rimMaterial = "SmoothPlastic", rimReflectance = 0.05, rimRatio = 0.7 }
)
add(
	"rims",
	"rims_bronze",
	"Bronze Forged",
	6000,
	6,
	"rare",
	{ rim = rgb(140, 98, 58), rimMaterial = "Metal", rimReflectance = 0.2, rimRatio = 0.76 }
)
add(
	"rims",
	"rims_red",
	"Red Line",
	5000,
	5,
	"rare",
	{ rim = rgb(160, 28, 32), rimMaterial = "SmoothPlastic", rimReflectance = 0.1, rimRatio = 0.72 }
)
add(
	"rims",
	"rims_blue",
	"Blue Anodised",
	5000,
	5,
	"rare",
	{ rim = rgb(30, 70, 150), rimMaterial = "Metal", rimReflectance = 0.25, rimRatio = 0.72 }
)
add(
	"rims",
	"rims_carbon",
	"Carbon Aero",
	12000,
	9,
	"epic",
	{ rim = rgb(26, 26, 28), rimMaterial = "Fabric", rimReflectance = 0.02, rimRatio = 0.78 }
)
add(
	"rims",
	"rims_polished",
	"Polished Turbine",
	0,
	1,
	"legendary",
	{ rim = rgb(228, 230, 234), rimMaterial = "Metal", rimReflectance = 0.5, rimRatio = 0.77 },
	"vip"
)

-- Tyres -------------------------------------------------------------------
add(
	"tires",
	"tires_allseason",
	"All-Season",
	0,
	1,
	"common",
	{ tire = rgb(30, 30, 32), tireSmoke = rgb(225, 225, 225) }
)
add(
	"tires",
	"tires_performance",
	"Performance",
	2000,
	2,
	"common",
	{ tire = rgb(22, 22, 24), tireSmoke = rgb(235, 235, 235) }
)
add(
	"tires",
	"tires_pursuit",
	"Pursuit Rated",
	4000,
	5,
	"uncommon",
	{ tire = rgb(18, 18, 20), tireSmoke = rgb(200, 205, 210) }
)
add("tires", "tires_track", "Track Slicks", 7000, 8, "rare", { tire = rgb(14, 14, 15), tireSmoke = rgb(245, 245, 245) })
add(
	"tires",
	"tires_smoke_blue",
	"Blue Smoke",
	0,
	1,
	"epic",
	{ tire = rgb(24, 24, 28), tireSmoke = rgb(60, 110, 255) },
	"vip"
)
add(
	"tires",
	"tires_smoke_red",
	"Red Smoke",
	0,
	1,
	"epic",
	{ tire = rgb(28, 22, 22), tireSmoke = rgb(255, 50, 50) },
	"vip"
)
add(
	"tires",
	"tires_smoke_black",
	"Burnout Black",
	5000,
	6,
	"rare",
	{ tire = rgb(20, 20, 20), tireSmoke = rgb(40, 40, 42) }
)

-- Window tint ---------------------------------------------------------------
add("tint", "tint_light", "Light Tint", 0, 1, "common", { glass = rgb(20, 24, 30), glassTransparency = 0.3 })
add("tint", "tint_clear", "Clear", 500, 1, "common", { glass = rgb(60, 70, 80), glassTransparency = 0.45 })
add("tint", "tint_medium", "Medium Tint", 1000, 2, "common", { glass = rgb(16, 18, 22), glassTransparency = 0.22 })
add("tint", "tint_dark", "Dark Tint", 2500, 4, "uncommon", { glass = rgb(10, 11, 14), glassTransparency = 0.12 })
add("tint", "tint_blue", "Blue Tint", 3000, 5, "rare", { glass = rgb(20, 36, 70), glassTransparency = 0.25 })
add("tint", "tint_green", "Green Tint", 3000, 5, "rare", { glass = rgb(20, 50, 36), glassTransparency = 0.25 })

-- Livery (panel roles: fascia front door rear roof hood trunk mirror spoiler body) --
-- The first item is what every new patrol car wears: the body in its paint
-- (black until another one is chosen) with white doors and roof. It reads as
-- police at once, and unlike an all-white car it keeps its shape under street
-- lamps (Studio, 2026-12-22).
add("livery", "livery_blackwhite", "Classic Black & White", 0, 1, "common", {
	livery = { door = "secondary", roof = "secondary" },
	secondary = rgb(236, 238, 242),
	markings = "MHP",
	markingColor = rgb(18, 18, 20),
})
add("livery", "livery_solid", "Solid", 500, 1, "common", { livery = {}, markings = "" })
add(
	"livery",
	"livery_patrol",
	"Highway Patrol",
	1000,
	1,
	"common",
	{ livery = {}, markings = "HIGHWAY PATROL", markingColor = rgb(20, 34, 80) }
)
add(
	"livery",
	"livery_reverse",
	"Reverse Two-Tone",
	3500,
	4,
	"uncommon",
	{ livery = { door = "black", roof = "black" }, markings = "" }
)
add(
	"livery",
	"livery_stealth",
	"Stealth",
	5000,
	6,
	"rare",
	{ livery = { roof = "black", mirror = "black", spoiler = "black" }, markings = "" }
)
add("livery", "livery_interceptor", "Interceptor", 6000, 7, "rare", {
	livery = { door = "secondary" },
	secondary = rgb(24, 38, 78),
	markings = "INTERCEPTOR",
	markingColor = rgb(236, 238, 242),
})
add("livery", "livery_heritage", "Heritage", 7000, 8, "epic", {
	livery = { door = "secondary", roof = "secondary" },
	secondary = rgb(200, 180, 140),
	markings = "MERIDIAN",
	markingColor = rgb(80, 52, 30),
})
add("livery", "livery_traffic", "Traffic Unit", 4000, 5, "uncommon", {
	livery = { door = "secondary" },
	secondary = rgb(232, 190, 30),
	markings = "TRAFFIC",
	markingColor = rgb(18, 18, 20),
})
add("livery", "livery_supervisor", "Supervisor", 0, 1, "legendary", {
	livery = { roof = "secondary" },
	secondary = rgb(196, 160, 72),
	markings = "SUPERVISOR",
	markingColor = rgb(18, 18, 20),
}, "vip")

-- Bolt-ons -----------------------------------------------------------------
add("spoiler", "spoiler_none", "None", 0, 1, "common", { spoiler = "none" })
add("spoiler", "spoiler_lip", "Trunk Lip", 1500, 2, "common", { spoiler = "lip" })
add("spoiler", "spoiler_ducktail", "Ducktail", 3000, 4, "uncommon", { spoiler = "ducktail" })
add("spoiler", "spoiler_wing", "Pursuit Wing", 6000, 7, "rare", { spoiler = "wing" })
add("spoiler", "spoiler_roof", "Roof Spoiler", 2500, 3, "uncommon", { spoiler = "roof" })

add("pushbar", "pushbar_none", "None", 0, 1, "common", { pushbar = "none" })
add("pushbar", "pushbar_bar", "Push Bar", 2000, 2, "common", { pushbar = "bar" })
add("pushbar", "pushbar_guard", "Full Guard", 4000, 5, "uncommon", { pushbar = "guard" })
add("pushbar", "pushbar_ram", "Ram Bar", 6000, 8, "rare", { pushbar = "ram" })

-- Lighting -----------------------------------------------------------------
add("lightbar", "lightbar_led", "Low-Profile LED", 0, 1, "common", { lightbar = "led" })
add("lightbar", "lightbar_classic", "Classic Bar", 2500, 2, "common", { lightbar = "classic" })
add("lightbar", "lightbar_visor", "Interior Visor", 4000, 5, "uncommon", { lightbar = "visor" })
add("lightbar", "lightbar_beacon", "Retro Beacon", 5000, 6, "rare", { lightbar = "beacon" })
add("lightbar", "lightbar_slicktop", "Slicktop (none)", 3000, 4, "uncommon", { lightbar = "none" })
add("lightbar", "lightbar_pro", "Pro LED with Takedown", 0, 1, "epic", { lightbar = "pro" }, "lighting_lab")

add("pattern", "pattern_standard", "Standard Double", 0, 1, "common", { pattern = "standard" })
add("pattern", "pattern_wigwag", "Wig-Wag", 1500, 2, "common", { pattern = "wigwag" })
add("pattern", "pattern_quad", "Quad Flash", 2500, 3, "uncommon", { pattern = "quad" })
add("pattern", "pattern_sweep", "Sweep", 3500, 5, "uncommon", { pattern = "sweep" })
add("pattern", "pattern_steady", "Steady Burn", 3000, 4, "uncommon", { pattern = "steady" })
add("pattern", "pattern_crossfire", "Crossfire", 4500, 6, "rare", { pattern = "crossfire" })
add("pattern", "pattern_split", "Inner / Outer Split", 0, 1, "epic", { pattern = "split" }, "lighting_lab")
add("pattern", "pattern_strobe", "Pursuit Strobe", 0, 1, "epic", { pattern = "strobe" }, "lighting_lab")

add("lightcolor", "lightcolor_redblue", "Red / Blue", 0, 1, "common", { scheme = "redblue" })
add("lightcolor", "lightcolor_bluered", "Blue / Red", 500, 1, "common", { scheme = "bluered" })
add("lightcolor", "lightcolor_blueblue", "All Blue", 2000, 3, "uncommon", { scheme = "blueblue" })
add("lightcolor", "lightcolor_redred", "All Red", 2000, 3, "uncommon", { scheme = "redred" })
add("lightcolor", "lightcolor_bluewhite", "Blue / White", 3000, 5, "rare", { scheme = "bluewhite" })
add("lightcolor", "lightcolor_redwhite", "Red / White", 3000, 5, "rare", { scheme = "redwhite" })
add("lightcolor", "lightcolor_amberwhite", "Amber / White", 0, 1, "epic", { scheme = "amberwhite" }, "lighting_lab")
add("lightcolor", "lightcolor_bluegreen", "Blue / Green", 0, 1, "epic", { scheme = "bluegreen" }, "lighting_lab")

add("aux", "aux_none", "None", 0, 1, "common", { aux = "none" })
add("aux", "aux_grille", "Grille Strobes", 2000, 2, "common", { aux = "grille" })
add("aux", "aux_mirror", "Mirror Strobes", 2500, 3, "uncommon", { aux = "mirror" })
add("aux", "aux_deck", "Rear Deck Lights", 3000, 4, "uncommon", { aux = "deck" })
add("aux", "aux_advisor", "Rear Amber Advisor", 4000, 5, "rare", { aux = "advisor" })
add("aux", "aux_push", "Push-Bar Strobes", 3500, 4, "uncommon", { aux = "push" })

-- Sound (sets in Config/Sirens, horns in Config/AudioManifest) --------------
add("siren", "siren_standard", "Standard Electronic", 0, 1, "common", { siren = "standard" })
add("siren", "siren_highway", "Highway Interceptor", 3000, 4, "uncommon", { siren = "highway" })
add("siren", "siren_priority", "Priority Pierce", 4500, 6, "rare", { siren = "priority" })
add("siren", "siren_mechanical", "Mechanical Growl", 0, 1, "epic", { siren = "mechanical" }, "siren_pack")
add("siren", "siren_rumbler", "Rumbler", 0, 1, "epic", { siren = "rumbler" }, "siren_pack")
add("siren", "siren_twotone", "Continental Two-Tone", 0, 1, "epic", { siren = "twotone" }, "siren_pack")

add("horn", "horn_standard", "Standard Horn", 0, 1, "common", { horn = "standard" })
add("horn", "horn_dual", "Dual Tone", 1000, 2, "common", { horn = "dual" })
add("horn", "horn_deep", "Deep Horn", 2000, 3, "uncommon", { horn = "deep" })
add("horn", "horn_air", "Air Horn", 4000, 5, "rare", { horn = "air" })
add("horn", "horn_short", "Chirp", 1500, 2, "common", { horn = "short" })

-- Interior -----------------------------------------------------------------
add("interior", "interior_charcoal", "Charcoal", 0, 1, "common", { interior = rgb(32, 32, 35), dash = rgb(32, 32, 35) })
add(
	"interior",
	"interior_tan",
	"Saddle Tan",
	2000,
	3,
	"uncommon",
	{ interior = rgb(150, 116, 80), dash = rgb(60, 48, 38) }
)
add(
	"interior",
	"interior_slate",
	"Slate Grey",
	1500,
	2,
	"common",
	{ interior = rgb(84, 88, 94), dash = rgb(44, 46, 50) }
)
add("interior", "interior_oxblood", "Oxblood", 3500, 5, "rare", { interior = rgb(96, 24, 30), dash = rgb(36, 20, 22) })
add("interior", "interior_navy", "Navy", 2500, 4, "uncommon", { interior = rgb(28, 38, 70), dash = rgb(22, 26, 40) })

add("dash", "dash_patrol", "Patrol Blue", 0, 1, "common", { dashTheme = "patrol", ambient = rgb(90, 120, 255) })
add("dash", "dash_night", "Night Red", 1500, 2, "common", { dashTheme = "night", ambient = rgb(220, 40, 40) })
add("dash", "dash_amber", "Amber Classic", 2000, 3, "uncommon", { dashTheme = "amber", ambient = rgb(255, 150, 30) })
add("dash", "dash_digital", "Digital Cyan", 3000, 5, "rare", { dashTheme = "digital", ambient = rgb(40, 220, 230) })
add("dash", "dash_analog", "Analog White", 2500, 4, "uncommon", { dashTheme = "analog", ambient = rgb(230, 230, 220) })

add("seats", "seats_black", "Black Leather", 0, 1, "common", { seat = rgb(40, 38, 36), seatMaterial = "Leather" })
add("seats", "seats_cloth", "Grey Cloth", 800, 1, "common", { seat = rgb(84, 86, 90), seatMaterial = "Fabric" })
add("seats", "seats_tan", "Tan Leather", 2500, 4, "uncommon", { seat = rgb(150, 116, 80), seatMaterial = "Leather" })
add("seats", "seats_red", "Red Leather", 0, 1, "epic", { seat = rgb(130, 24, 28), seatMaterial = "Leather" }, "vip")
add("seats", "seats_sport", "Carbon Sport", 4500, 7, "rare", { seat = rgb(26, 26, 28), seatMaterial = "Fabric" })

add("wheel", "wheel_standard", "Standard", 0, 1, "common", { wheel = rgb(26, 26, 28) })
add("wheel", "wheel_sport", "Sport Leather", 1500, 2, "common", { wheel = rgb(44, 40, 38) })
add("wheel", "wheel_wood", "Walnut", 3000, 5, "rare", { wheel = rgb(98, 62, 36) })
add("wheel", "wheel_carbon", "Carbon", 4000, 7, "rare", { wheel = rgb(18, 18, 20) })
add("wheel", "wheel_alcantara", "Suede Blue", 3500, 6, "uncommon", { wheel = rgb(30, 40, 80) })

add(
	"plate",
	"plate_standard",
	"Meridian Standard",
	0,
	1,
	"common",
	{ plate = rgb(242, 242, 236), plateInk = rgb(24, 34, 80) }
)
add(
	"plate",
	"plate_black",
	"Black Plate",
	1500,
	2,
	"common",
	{ plate = rgb(20, 20, 22), plateInk = rgb(236, 236, 230) }
)
add(
	"plate",
	"plate_retro",
	"Retro Yellow",
	2500,
	4,
	"uncommon",
	{ plate = rgb(230, 190, 50), plateInk = rgb(20, 20, 22) }
)
add(
	"plate",
	"plate_government",
	"Government",
	2000,
	3,
	"uncommon",
	{ plate = rgb(236, 236, 236), plateInk = rgb(150, 20, 24) }
)
add(
	"plate",
	"plate_blue",
	"Coastal Blue",
	2000,
	3,
	"uncommon",
	{ plate = rgb(30, 60, 140), plateInk = rgb(240, 240, 240) }
)

-- State plates: the state's name over the number, in colours of our own. No
-- seals, slogans or pictures from the real plates.
for _, state in
	{
		{ "arizona", "Arizona", rgb(226, 238, 236), rgb(20, 72, 78), rgb(196, 92, 42), rgb(255, 244, 226) },
		{ "california", "California", rgb(244, 244, 240), rgb(22, 40, 104), rgb(244, 244, 240), rgb(186, 24, 34) },
		{ "colorado", "Colorado", rgb(18, 78, 52), rgb(244, 246, 242), rgb(244, 246, 242), rgb(18, 78, 52) },
		{ "florida", "Florida", rgb(246, 246, 240), rgb(24, 106, 66), rgb(238, 128, 34), rgb(255, 250, 240) },
		{ "georgia", "Georgia", rgb(246, 240, 230), rgb(40, 40, 44), rgb(226, 112, 78), rgb(255, 248, 240) },
		{ "illinois", "Illinois", rgb(232, 240, 250), rgb(166, 24, 32), rgb(30, 62, 132), rgb(244, 246, 250) },
		{ "michigan", "Michigan", rgb(244, 246, 250), rgb(16, 32, 86), rgb(16, 32, 86), rgb(246, 206, 70) },
		{ "nevada", "Nevada", rgb(214, 224, 236), rgb(24, 40, 84), rgb(120, 134, 160), rgb(248, 250, 252) },
		{ "newjersey", "New Jersey", rgb(244, 220, 120), rgb(28, 28, 30), rgb(244, 220, 120), rgb(28, 28, 30) },
		{ "newyork", "New York", rgb(240, 178, 44), rgb(16, 30, 84), rgb(16, 30, 84), rgb(248, 248, 244) },
		{ "ohio", "Ohio", rgb(246, 246, 244), rgb(140, 20, 28), rgb(140, 20, 28), rgb(248, 248, 246) },
		{ "pennsylvania", "Pennsylvania", rgb(246, 246, 242), rgb(18, 38, 104), rgb(18, 38, 104), rgb(250, 212, 70) },
		{ "texas", "Texas", rgb(246, 246, 244), rgb(18, 18, 20), rgb(18, 18, 20), rgb(246, 246, 244) },
		{ "washington", "Washington", rgb(226, 236, 246), rgb(24, 58, 112), rgb(226, 236, 246), rgb(150, 30, 40) },
	} :: { any }
do
	add("plate", "plate_state_" .. state[1], state[2], 1000, 1, "common", {
		plate = state[3],
		plateInk = state[4],
		plateHead = string.upper(state[2]),
		plateBand = state[5],
		plateHeadInk = state[6],
	})
end

-- Performance setups: trade one attribute for another; never pass-gated ----
local function setup(id: string, name: string, price: number, rank: number, rarity: string, s: Setup)
	add("setup", id, name, price, rank, rarity, { setup = s.id })
	setups[id] = s
end
setup(
	"setup_balanced",
	"Balanced",
	0,
	1,
	"common",
	{ id = "balanced", finalDrive = 1, brakeBias = 0, steeringRatio = 1, grip = 1 }
)
setup(
	"setup_sprint",
	"Sprint Gearing",
	3000,
	3,
	"uncommon",
	{ id = "sprint", finalDrive = 1.08, brakeBias = 0, steeringRatio = 1, grip = 1 }
)
setup(
	"setup_highway",
	"Highway Gearing",
	3000,
	3,
	"uncommon",
	{ id = "highway", finalDrive = 0.93, brakeBias = 0, steeringRatio = 1, grip = 1 }
)
setup(
	"setup_pursuit",
	"Pursuit Balance",
	6000,
	7,
	"rare",
	{ id = "pursuit", finalDrive = 1.04, brakeBias = 0.03, steeringRatio = 1.05, grip = 0.97 }
)
setup(
	"setup_stable",
	"Front Brake Bias",
	2000,
	2,
	"common",
	{ id = "stable", finalDrive = 1, brakeBias = 0.06, steeringRatio = 0.95, grip = 1.03 }
)
setup(
	"setup_agile",
	"Rear Brake Bias",
	2000,
	2,
	"common",
	{ id = "agile", finalDrive = 1, brakeBias = -0.06, steeringRatio = 1.05, grip = 0.97 }
)
setup(
	"setup_quicksteer",
	"Quick Steering",
	2500,
	4,
	"uncommon",
	{ id = "quicksteer", finalDrive = 1, brakeBias = 0, steeringRatio = 1.12, grip = 0.96 }
)
setup(
	"setup_relaxed",
	"Relaxed Steering",
	2500,
	4,
	"uncommon",
	{ id = "relaxed", finalDrive = 1, brakeBias = 0, steeringRatio = 0.9, grip = 1.04 }
)

Customization.PASS_KEYS = { "vip", "lighting_lab", "siren_pack" }

-- Item by id, nil when unknown. Never yields.
function Customization.getItem(itemId: string): ItemDef?
	return items[itemId]
end

-- Every item, unordered (tests, price review).
function Customization.allItems(): { ItemDef }
	local list: { ItemDef } = {}
	for _, item in items do
		table.insert(list, item)
	end
	return list
end

-- Default item id of a slot.
function Customization.defaultItem(slotId: string): string?
	return defaults[slotId]
end

-- Items of a slot the vehicle supports, cheapest first (empty when the
-- vehicle has no such slot). Never yields.
function Customization.itemsForSlot(slotId: string, def: VehicleDef): { ItemDef }
	local list: { ItemDef } = {}
	if not table.find(def.slots, slotId) then
		return list
	end
	for _, item in bySlot[slotId] or {} do
		table.insert(list, item)
	end
	table.sort(list, function(a: ItemDef, b: ItemDef): boolean
		if a.price ~= b.price then
			return a.price < b.price
		end
		return a.id < b.id
	end)
	return list
end

-- The default item for every slot the vehicle supports (implicit "none"
-- slots are left out).
function Customization.defaultLoadout(def: VehicleDef): Types.Loadout
	local loadout: Types.Loadout = {}
	for _, slot in def.slots do
		local id = defaults[slot]
		if id and not Customization.IMPLICIT_SLOTS[slot] then
			loadout[slot] = id
		end
	end
	return loadout
end

-- Setup trade-offs for a setup item (nil for anything else). Never yields.
function Customization.getSetup(itemId: string): Setup?
	return setups[itemId]
end

-- Drops unknown slots/options and anything not owned, fills defaults.
-- Defaults are always allowed; any other item needs owns(itemId) (pass
-- items included). Never errors, whatever the client sent.
function Customization.sanitize(
	def: VehicleDef,
	loadout: Types.Loadout,
	owns: (itemId: string) -> boolean
): Types.Loadout
	local result = Customization.defaultLoadout(def)
	if type(loadout) ~= "table" then
		return result
	end
	for slot, itemId in loadout :: any do
		if
			type(slot) == "string"
			and type(itemId) == "string"
			and defaults[slot] ~= nil
			and table.find(def.slots, slot)
		then
			local item = items[itemId]
			if item and item.slot == slot and itemId ~= defaults[slot] then
				local ok, owned = pcall(owns, itemId)
				if ok and owned == true then
					result[slot] = itemId
				end
			end
		end
	end
	return result
end

-- What a saved car wears: the profile holds only the changed slots, so the
-- standard item goes into every other one. For previews; the server decides
-- with `sanitize`. Never errors.
function Customization.worn(def: VehicleDef, saved: Types.Loadout?): Types.Loadout
	return Customization.sanitize(def, saved or {}, function()
		return true
	end)
end

return Customization
