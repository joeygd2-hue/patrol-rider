--!strict
--[[
	VehicleStyle — the garage options that are values, not catalogue items:
	mixed colours, rim size, lamp and caliper colours, panel accents, unit
	number, spotlight, radar head, mobile computer, and the sound of the exhaust
	and the siren ("level" options: whole decibels as text, "-6" .. "6").

	Saved per car as `style: { [optionId]: value }`; a default value is left
	out. An option that names a `kit` needs that kit, bought once with credits
	for every car (it is stored with the customization items). Looks only:
	nothing here changes how a car drives or what it earns.

		VehicleStyle.sanitize(style, ownsKit) -> style   -- server and UI
		VehicleStyle.color(optionId, value) -> Color3?

	Vehicle/StyleApply puts a style on a model.
]]

export type Choice = { id: string, name: string, color: Color3? }

export type OptionDef = {
	id: string,
	name: string,
	kind: "color" | "choice" | "digits" | "level",
	kit: string?,
	default: string, -- choice id; "" for colours and digits
	choices: { Choice }?,
}

export type KitDef = { id: string, name: string, blurb: string, price: number, unlockRank: number }

local VehicleStyle = {}

VehicleStyle.UNIT_DIGITS = 4
VehicleStyle.LEVEL_MAX = 6 -- a "level" goes from minus this to plus this

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

VehicleStyle.kits = {
	{ id = "kit_mixer", name = "Paint Mixer", blurb = "Any body and rim color.", price = 6_000, unlockRank = 2 },
	{ id = "kit_panels", name = "Panel Kit", blurb = "Hood, roof and mirror accents.", price = 7_500, unlockRank = 4 },
	{ id = "kit_rimsize", name = "Rim Sizes", blurb = "Bigger or smaller rims.", price = 3_500, unlockRank = 2 },
	{ id = "kit_lamps", name = "Lamp Tints", blurb = "Headlight and tail-light tones.", price = 5_000, unlockRank = 3 },
	{
		id = "kit_calipers",
		name = "Painted Calipers",
		blurb = "Brake calipers in color.",
		price = 4_000,
		unlockRank = 3,
	},
	{ id = "kit_underglow", name = "Underglow", blurb = "Lit only while off duty.", price = 14_000, unlockRank = 6 },
	{ id = "kit_spotlight", name = "Pillar Spotlight", blurb = "Chrome spotlights.", price = 3_000, unlockRank = 2 },
	{ id = "kit_radar", name = "Radar Heads", blurb = "Dash-mounted antennas.", price = 2_500, unlockRank = 2 },
	{
		id = "kit_computer",
		name = "Mobile Computer",
		blurb = "A terminal on the console.",
		price = 4_500,
		unlockRank = 3,
	},
	{ id = "kit_exhaust", name = "Exhaust Voicing", blurb = "Muffler and tone.", price = 3_000, unlockRank = 2 },
	{
		id = "kit_banner",
		name = "Window Banner",
		blurb = "A line across the windscreen.",
		price = 1_500,
		unlockRank = 1,
	},
	{ id = "kit_siren", name = "Siren Voicing", blurb = "Pitch and tone of the siren.", price = 2_500, unlockRank = 2 },
} :: { KitDef }

VehicleStyle.options = {
	{ id = "paint", name = "Body Color", kind = "color", kit = "kit_mixer", default = "" },
	{ id = "rimColor", name = "Rim Color", kind = "color", kit = "kit_mixer", default = "" },
	{
		id = "hood",
		name = "Hood",
		kind = "choice",
		kit = "kit_panels",
		default = "body",
		choices = {
			{ id = "body", name = "Body" },
			{ id = "black", name = "Black", color = rgb(18, 18, 20) },
			{ id = "carbon", name = "Carbon", color = rgb(38, 40, 44) },
			{ id = "white", name = "White", color = rgb(236, 238, 242) },
		},
	},
	{
		id = "roof",
		name = "Roof",
		kind = "choice",
		kit = "kit_panels",
		default = "body",
		choices = {
			{ id = "body", name = "Body" },
			{ id = "black", name = "Black", color = rgb(18, 18, 20) },
			{ id = "carbon", name = "Carbon", color = rgb(38, 40, 44) },
			{ id = "white", name = "White", color = rgb(236, 238, 242) },
		},
	},
	{
		id = "mirror",
		name = "Mirrors",
		kind = "choice",
		kit = "kit_panels",
		default = "body",
		choices = {
			{ id = "body", name = "Body" },
			{ id = "black", name = "Black", color = rgb(18, 18, 20) },
			{ id = "carbon", name = "Carbon", color = rgb(38, 40, 44) },
			{ id = "white", name = "White", color = rgb(236, 238, 242) },
		},
	},
	{
		id = "rimSize",
		name = "Rim Size",
		kind = "choice",
		kit = "kit_rimsize",
		default = "stock",
		choices = {
			{ id = "small", name = "-1 inch" },
			{ id = "stock", name = "Stock" },
			{ id = "plus1", name = "+1 inch" },
			{ id = "plus2", name = "+2 inch" },
		},
	},
	{
		id = "headlight",
		name = "Headlights",
		kind = "choice",
		kit = "kit_lamps",
		default = "white",
		choices = {
			{ id = "white", name = "White", color = rgb(255, 248, 235) },
			{ id = "xenon", name = "Xenon", color = rgb(214, 232, 255) },
			{ id = "ice", name = "Ice", color = rgb(178, 214, 255) },
			{ id = "warm", name = "Warm", color = rgb(255, 214, 150) },
			{ id = "amber", name = "Amber", color = rgb(255, 184, 70) },
		},
	},
	{
		id = "taillight",
		name = "Tail Lights",
		kind = "choice",
		kit = "kit_lamps",
		default = "red",
		choices = {
			{ id = "red", name = "Red", color = rgb(200, 22, 16) },
			{ id = "led", name = "LED Red", color = rgb(255, 48, 36) },
			{ id = "deep", name = "Deep Red", color = rgb(150, 8, 14) },
			{ id = "coral", name = "Coral", color = rgb(255, 92, 60) },
		},
	},
	{
		id = "caliper",
		name = "Brake Calipers",
		kind = "choice",
		kit = "kit_calipers",
		default = "none",
		choices = {
			{ id = "none", name = "Stock" },
			{ id = "red", name = "Red", color = rgb(204, 24, 28) },
			{ id = "yellow", name = "Yellow", color = rgb(250, 200, 20) },
			{ id = "blue", name = "Blue", color = rgb(24, 84, 214) },
			{ id = "lime", name = "Lime", color = rgb(150, 234, 52) },
			{ id = "gold", name = "Gold", color = rgb(206, 162, 74) },
		},
	},
	{
		id = "underglow",
		name = "Underglow",
		kind = "choice",
		kit = "kit_underglow",
		default = "off",
		choices = {
			{ id = "off", name = "Off" },
			{ id = "blue", name = "Blue", color = rgb(40, 116, 255) },
			{ id = "cyan", name = "Cyan", color = rgb(0, 220, 236) },
			{ id = "purple", name = "Purple", color = rgb(146, 60, 255) },
			{ id = "magenta", name = "Magenta", color = rgb(236, 40, 180) },
			{ id = "lime", name = "Lime", color = rgb(150, 234, 52) },
			{ id = "white", name = "White", color = rgb(240, 244, 255) },
		},
	},
	{ id = "unit", name = "Unit Number", kind = "digits", default = "" },
	{
		id = "spotlight",
		name = "Spotlight",
		kind = "choice",
		kit = "kit_spotlight",
		default = "none",
		choices = {
			{ id = "none", name = "None" },
			{ id = "left", name = "Driver Side" },
			{ id = "both", name = "Both Sides" },
		},
	},
	{
		id = "radar",
		name = "Radar",
		kind = "choice",
		kit = "kit_radar",
		default = "none",
		choices = {
			{ id = "none", name = "Hidden" },
			{ id = "single", name = "Single Head" },
			{ id = "dual", name = "Dual Heads" },
		},
	},
	{
		id = "computer",
		name = "Computer",
		kind = "choice",
		kit = "kit_computer",
		default = "none",
		choices = {
			{ id = "none", name = "Dash Screen" },
			{ id = "tablet", name = "Tablet" },
			{ id = "laptop", name = "Rugged Laptop" },
		},
	},
	{
		id = "banner",
		name = "Window Banner",
		kind = "choice",
		kit = "kit_banner",
		default = "none",
		choices = {
			{ id = "none", name = "None" },
			{ id = "highway", name = "Highway Patrol" },
			{ id = "interceptor", name = "Interceptor" },
			{ id = "pursuit", name = "Pursuit Unit" },
			{ id = "meridian", name = "Meridian" },
			{ id = "night", name = "Night Shift" },
			{ id = "canine", name = "K-9 Unit" },
			{ id = "slow", name = "Slow Down" },
			{ id = "late", name = "Too Late To Brake" },
		},
	},
	{
		id = "bannerColor",
		name = "Banner Letters",
		kind = "choice",
		kit = "kit_banner",
		default = "white",
		choices = {
			{ id = "white", name = "White", color = rgb(240, 242, 246) },
			{ id = "lime", name = "Lime", color = rgb(150, 234, 52) },
			{ id = "red", name = "Red", color = rgb(232, 44, 44) },
			{ id = "blue", name = "Blue", color = rgb(72, 140, 255) },
			{ id = "gold", name = "Gold", color = rgb(226, 178, 78) },
		},
	},
	{
		id = "muffler",
		name = "Muffler",
		kind = "choice",
		kit = "kit_exhaust",
		default = "stock",
		choices = {
			{ id = "stock", name = "Stock" },
			{ id = "sport", name = "Sport" },
			{ id = "delete", name = "Delete" },
		},
	},
	{ id = "exhaustPop", name = "Pop (high)", kind = "level", kit = "kit_exhaust", default = "0" },
	{ id = "exhaustThroat", name = "Throat (mid)", kind = "level", kit = "kit_exhaust", default = "0" },
	{ id = "exhaustBass", name = "Bass (low)", kind = "level", kit = "kit_exhaust", default = "0" },
	{ id = "sirenPitch", name = "Pitch", kind = "level", kit = "kit_siren", default = "0" },
	{ id = "sirenHigh", name = "Bite (high)", kind = "level", kit = "kit_siren", default = "0" },
	{ id = "sirenLow", name = "Body (low)", kind = "level", kit = "kit_siren", default = "0" },
} :: { OptionDef }

-- Swatches offered beside the colour wheel (police colours first).
VehicleStyle.SWATCHES = {
	"ECEEF2",
	"16171A",
	"3A3E45",
	"8E949C",
	"C2C6CC",
	"14264E",
	"1C4FB4",
	"2E8FE0",
	"0F4A34",
	"2FA84F",
	"7A1018",
	"D0202A",
	"E8711C",
	"F2C21A",
	"5A2A92",
	"D7C49A",
}

local optionById: { [string]: OptionDef } = {}
for _, option in VehicleStyle.options do
	optionById[option.id] = option
end
local kitById: { [string]: KitDef } = {}
for _, kit in VehicleStyle.kits do
	kitById[kit.id] = kit
end

-- Option by id, nil when unknown.
function VehicleStyle.get(optionId: string): OptionDef?
	return optionById[optionId]
end

-- Kit by id, nil when unknown.
function VehicleStyle.getKit(kitId: string): KitDef?
	return kitById[kitId]
end

-- The choice of a "choice" option, nil when it has no such choice.
function VehicleStyle.choice(optionId: string, value: string): Choice?
	local option = optionById[optionId]
	for _, choice in (option and option.choices) or {} do
		if choice.id == value then
			return choice
		end
	end
	return nil
end

-- True when `value` is well formed for the option. Pure.
function VehicleStyle.isValid(optionId: string, value: any): boolean
	local option = optionById[optionId]
	if not option or type(value) ~= "string" then
		return false
	elseif value == option.default then
		return true
	elseif option.kind == "color" then
		return string.match(value, "^%x%x%x%x%x%x$") ~= nil
	elseif option.kind == "digits" then
		return #value <= VehicleStyle.UNIT_DIGITS and string.match(value, "^%d+$") ~= nil
	elseif option.kind == "level" then
		return string.match(value, "^%-?[1-9]$") ~= nil
			and math.abs(tonumber(value) :: number) <= VehicleStyle.LEVEL_MAX
	end
	return VehicleStyle.choice(optionId, value) ~= nil
end

-- Current value of an option in a style (its default when not set).
function VehicleStyle.value(style: { [string]: string }?, optionId: string): string
	local option = optionById[optionId]
	local value = style and style[optionId]
	return value or (option and option.default) or ""
end

-- Decibels (or steps) of a "level" option, 0 when it is not set.
function VehicleStyle.level(style: { [string]: string }?, optionId: string): number
	return tonumber(VehicleStyle.value(style, optionId)) or 0
end

-- Colour a value stands for: a mixed colour or the colour of a choice.
function VehicleStyle.color(optionId: string, value: string): Color3?
	local option = optionById[optionId]
	if option and option.kind == "color" then
		return if VehicleStyle.isValid(optionId, value) and value ~= "" then Color3.fromHex(value) else nil
	end
	local choice = VehicleStyle.choice(optionId, value)
	return choice and choice.color
end

-- Drops unknown options, malformed values, defaults and options whose kit is
-- not owned. Accepts anything; returns a fresh table.
function VehicleStyle.sanitize(style: any, ownsKit: ((kitId: string) -> boolean)?): { [string]: string }
	local clean: { [string]: string } = {}
	if type(style) ~= "table" then
		return clean
	end
	for _, option in VehicleStyle.options do
		local value = style[option.id]
		if value ~= nil and value ~= option.default and VehicleStyle.isValid(option.id, value) then
			if option.kit == nil or ownsKit == nil or ownsKit(option.kit) then
				clean[option.id] = if option.kind == "color" then string.upper(value) else value
			end
		end
	end
	return clean
end

-- A style as one string for a model attribute ("caliper=lime;paint=D0202A").
function VehicleStyle.encode(style: { [string]: string }): string
	local pieces: { string } = {}
	for id, value in style do
		table.insert(pieces, id .. "=" .. value)
	end
	table.sort(pieces)
	return table.concat(pieces, ";")
end

-- The style written by `encode`; anything malformed is dropped.
function VehicleStyle.decode(text: any): { [string]: string }
	local style: { [string]: string } = {}
	if type(text) == "string" then
		for id, value in string.gmatch(text, "([%w]+)=([%w%-]+)") do
			style[id] = value
		end
	end
	return VehicleStyle.sanitize(style)
end

return VehicleStyle
