--!strict
--[[
	BayMenu — the menu tree of the customisation bay as data. Pure: from the
	car, the profile and the draft it says which pages exist, which tiles a
	page shows and what state each tile is in. BayView draws it, BayController
	acts on it, the server decides everything that costs something.

	Page kinds: "grid" (tiles), "color" (mixer + swatches), "levels" (sliders), "text" (one text
	field), "saved" (build slots), "find" (codes and other officers).

	Tile states
	  nav       opens a page
	  equipped  on the car now            owned    can be fitted for free
	  price     for sale (credits)        earned   free: the car has the miles
	  locked    needs a rank              pass     needs a game pass
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Tuning = require(Shared.Config.Tuning)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)
local Builds = require(Shared.Garage.Builds)
local Types = require(Shared.Types)

export type Draft = {
	loadout: Types.Loadout,
	tuning: { [string]: number },
	style: { [string]: string },
}

export type Context = {
	def: VehicleCatalog.VehicleDef,
	profile: Types.PublicProfile,
	draft: Draft,
}

-- What picking a tile does: kind "page" (page), "item" (slot, item),
-- "tuning" (category, stage) or "style" (option, value).
export type Action = {
	kind: string,
	page: string?,
	slot: string?,
	item: string?,
	category: string?,
	stage: number?,
	option: string?,
	value: string?,
}

export type Tile = {
	id: string,
	name: string,
	state: string,
	price: number, -- credits for "price"
	note: string, -- state text: "OWNED", "RANK 6", "40 MI" ...
	icon: string?,
	color: Color3?,
	detail: string, -- one line for the footer of the panel
	action: Action,
}

type PageDef = {
	title: string,
	tab: string,
	shot: string, -- BayCamera shot
	kind: string,
	icon: string,
	slot: string?, -- Customization slot of an item page
	category: string?, -- Tuning category of a parts page
	option: string?, -- VehicleStyle option of a style page
	options: { string }?, -- VehicleStyle options of a "levels" page
	lights: boolean?, -- emergency lights on while the page is open
}

local BayMenu = {}

BayMenu.TABS = {
	{ id = "performance", name = "PERFORMANCE" },
	{ id = "cosmetic", name = "COSMETIC" },
	{ id = "paint", name = "PAINT & TINT" },
	{ id = "lights", name = "LIGHTS & SIREN" },
	{ id = "department", name = "DEPARTMENT" },
	{ id = "saved", name = "SAVED BUILDS" },
	{ id = "find", name = "FIND BUILDS" },
}

local pages: { [string]: PageDef } = {}
local children: { [string]: { string } } = {}

local function root(id: string, title: string, shot: string, kind: string?, lights: boolean?)
	pages[id] = { title = title, tab = id, shot = shot, kind = kind or "grid", icon = "setup", lights = lights }
	children[id] = {}
end

local function page(tab: string, id: string, title: string, icon: string, shot: string, source: { [string]: any })
	pages[id] = {
		title = title,
		tab = tab,
		shot = shot,
		kind = source.kind or "grid",
		icon = icon,
		slot = source.slot,
		category = source.category,
		option = source.option,
		options = source.options,
		lights = source.lights,
	}
	table.insert(children[tab], id)
end

root("performance", "PERFORMANCE", "rear")
root("cosmetic", "COSMETIC", "front34")
root("paint", "PAINT & TINT", "side")
root("lights", "LIGHTS & SIREN", "front34", nil, true)
root("department", "DEPARTMENT", "front34")
root("saved", "SAVED BUILDS", "front34", "saved")
root("find", "FIND BUILDS", "rear34", "find")

for _, category in Tuning.categories do
	local shots = {
		engine = "engine",
		turbo = "engine",
		exhaust = "exhaust",
		transmission = "cabin",
		tires = "wheel",
		brakes = "wheel",
		weight = "side",
		suspension = "wheel",
	}
	page(
		"performance",
		"tune_" .. category.id,
		category.name,
		category.id,
		shots[category.id] or "rear",
		{ category = category.id }
	)
end
page("performance", "muffler", "MUFFLER", "exhaust", "exhaust", { option = "muffler" })
page("performance", "exhaustSound", "EXHAUST SOUND", "exhaust", "exhaust", {
	kind = "levels",
	options = { "exhaustPop", "exhaustThroat", "exhaustBass" },
})
page("performance", "setup", "SETUP", "setup", "rear34", { slot = "setup" })

page("cosmetic", "rims", "RIMS", "rims", "wheel", { slot = "rims" })
page("cosmetic", "rimSize", "RIM SIZE", "rimsize", "wheel", { option = "rimSize" })
page("cosmetic", "tires", "TIRES", "tires", "wheel", { slot = "tires" })
page("cosmetic", "caliper", "CALIPERS", "brakes", "wheel", { option = "caliper" })
page("cosmetic", "spoiler", "SPOILER", "spoiler", "rear34", { slot = "spoiler" })
page("cosmetic", "headlight", "HEADLIGHTS", "headlight", "front", { option = "headlight" })
page("cosmetic", "taillight", "TAIL LIGHTS", "taillight", "exhaust", { option = "taillight" })
page("cosmetic", "underglow", "UNDERGLOW", "glow", "side", { option = "underglow" })
page("cosmetic", "interior", "INTERIOR", "interior", "cabin", { slot = "interior" })
page("cosmetic", "seats", "SEATS", "seat", "cabin", { slot = "seats" })
page("cosmetic", "wheel", "STEERING", "steering", "cabin", { slot = "wheel" })
page("cosmetic", "dash", "DASH", "dash", "cabin", { slot = "dash" })

page("paint", "paintColor", "PAINT", "paint", "side", { slot = "paint" })
page("paint", "mixer", "COLOR MIXER", "lightcolor", "front34", { option = "paint", kind = "color" })
page("paint", "finish", "FINISH", "finish", "front34", { slot = "finish" })
page("paint", "hood", "HOOD", "hood", "front", { option = "hood" })
page("paint", "roof", "ROOF", "roof", "roof", { option = "roof" })
page("paint", "mirror", "MIRRORS", "mirror", "front34", { option = "mirror" })
page("paint", "rimColor", "RIM COLOR", "rims", "wheel", { option = "rimColor", kind = "color" })
page("paint", "tint", "WINDOW TINT", "tint", "side", { slot = "tint" })

page("lights", "lightbar", "LIGHT BAR", "lightbar", "roof", { slot = "lightbar", lights = true })
page("lights", "pattern", "PATTERN", "pattern", "front34", { slot = "pattern", lights = true })
page("lights", "lightcolor", "COLORS", "lightcolor", "front34", { slot = "lightcolor", lights = true })
page("lights", "aux", "AUX LIGHTS", "aux", "front", { slot = "aux", lights = true })
page("lights", "siren", "SIREN SET", "siren", "front34", { slot = "siren", lights = true })
page("lights", "sirenSound", "SIREN SOUND", "siren", "front34", {
	kind = "levels",
	options = { "sirenPitch", "sirenHigh", "sirenLow" },
	lights = true,
})
page("lights", "horn", "HORN", "horn", "front", { slot = "horn" })

page("department", "livery", "LIVERY", "livery", "side", { slot = "livery" })
page("department", "unit", "UNIT NUMBER", "unit", "roof", { option = "unit", kind = "text" })
page("department", "banner", "WINDOW BANNER", "livery", "front34", { option = "banner" })
page("department", "bannerColor", "BANNER LETTERS", "lightcolor", "front34", { option = "bannerColor" })
page("department", "plate", "PLATE STYLE", "plate", "exhaust", { slot = "plate" })
page("department", "plateText", "PLATE TEXT", "plate", "exhaust", { kind = "text" })
page("department", "pushbar", "PUSH BAR", "pushbar", "front", { slot = "pushbar" })
page("department", "spotlight", "SPOTLIGHT", "spotlight", "front34", { option = "spotlight" })
page("department", "radar", "RADAR", "radar", "cabin", { option = "radar" })
page("department", "computer", "COMPUTER", "computer", "cabin", { option = "computer" })

-- Page by id, nil when unknown.
function BayMenu.page(id: string): PageDef?
	return pages[id]
end

-- Every page id (for tests and tools).
function BayMenu.pageIds(): { string }
	local ids: { string } = {}
	for id in pages do
		table.insert(ids, id)
	end
	table.sort(ids)
	return ids
end

-- The page Back leads to; nil on a tab's first page.
function BayMenu.parent(id: string): string?
	local def = pages[id]
	return if def and def.tab ~= id then def.tab else nil
end

-- "$15.5k" / "$850" / "$1.2M", the short price on a tile. Pure.
function BayMenu.shortPrice(price: number): string
	local function trim(value: number, suffix: string): string
		local text = string.format("%.1f", value)
		return "$" .. string.gsub(text, "%.0$", "") .. suffix
	end
	if price >= 1_000_000 then
		return trim(price / 1_000_000, "M")
	elseif price >= 1_000 then
		return trim(price / 1_000, "k")
	end
	return "$" .. tostring(price)
end

-- The player as Garage/Builds sees an owner, for car `vehicleId`.
function BayMenu.owner(profile: Types.PublicProfile, vehicleId: string): Builds.Owner
	local car = profile.vehicles[vehicleId]
	return {
		rank = profile.rank,
		items = profile.items,
		parts = if car then car.parts else {},
		odometer = if car then car.odometer else 0,
		hasPass = function(passKey: string): boolean
			return profile.passes[passKey] == true
		end,
	}
end

local function itemTile(
	ctx: Context,
	owner: Builds.Owner,
	slot: string,
	item: Customization.ItemDef,
	icon: string
): Tile
	local fitted = ctx.draft.loadout[slot] or Customization.defaultItem(slot)
	local state, note = "price", BayMenu.shortPrice(item.price)
	if fitted == item.id and Builds.ownsItem(owner, item) then
		state, note = "equipped", "EQUIPPED"
	elseif Builds.ownsItem(owner, item) then
		state, note = "owned", "OWNED"
	elseif item.passKey and not owner.hasPass(item.passKey) then
		state, note = "pass", "PASS"
	elseif owner.rank < item.unlockRank then
		state, note = "locked", "RANK " .. item.unlockRank
	end
	local visual: { [string]: any } = item.visual or {}
	local color = if slot == "paint"
		then visual.paint
		elseif slot == "rims" then visual.rim
		elseif slot == "interior" then visual.interior
		elseif slot == "seats" then visual.seat
		elseif slot == "tint" then visual.glass
		else nil
	return {
		id = item.id,
		name = string.upper(item.name),
		state = state,
		price = item.price,
		note = note,
		icon = icon,
		color = if typeof(color) == "Color3" then color else nil,
		detail = item.name .. "  ·  " .. item.rarity,
		action = { kind = "item", slot = slot, item = item.id },
	}
end

local function tuningTile(ctx: Context, owner: Builds.Owner, category: Tuning.CategoryDef, stage: number): Tile
	local fitted = ctx.draft.tuning[category.id] or 0
	local owned = owner.parts[category.id] or 0
	local price = Tuning.price(category.id, stage, ctx.def.tier)
	local def = category.stages[stage]
	local detail = if def then def.name .. ".  " .. category.blurb else "Factory part."
	local state, note = "price", BayMenu.shortPrice(price)
	if fitted == stage then
		state, note = "equipped", "EQUIPPED"
	elseif stage <= owned then
		state, note = "owned", "OWNED"
	elseif Tuning.earned(category.id, stage, owner.odometer) then
		state, note, price = "earned", "EARNED", 0
	elseif stage == Tuning.MAX_STAGE then
		detail = string.format(
			"%s.  Free at %d miles in this car (%d now).",
			def.name,
			Tuning.EARN_MILES[category.id],
			math.floor(Tuning.miles(owner.odometer))
		)
	end
	return {
		id = "stage" .. stage,
		name = Tuning.STAGE_NAMES[stage],
		state = state,
		price = price,
		note = note,
		icon = category.id,
		color = nil,
		detail = detail,
		action = { kind = "tuning", category = category.id, stage = stage },
	}
end

-- State of a style value: fitted, free to fit, or behind its kit.
function BayMenu.styleState(ctx: Context, optionId: string, value: string): (string, string, number)
	local option = VehicleStyle.get(optionId) :: VehicleStyle.OptionDef
	local kit = option.kit and VehicleStyle.getKit(option.kit)
	local ownsKit = kit == nil or ctx.profile.items[option.kit :: string] == true
	if VehicleStyle.value(ctx.draft.style, optionId) == value then
		return "equipped", "EQUIPPED", 0
	elseif value == option.default or ownsKit then
		return "owned", "OWNED", 0
	end
	local offer = kit :: VehicleStyle.KitDef
	if ctx.profile.rank < offer.unlockRank then
		return "locked", "RANK " .. offer.unlockRank, offer.price
	end
	return "price", BayMenu.shortPrice(offer.price), offer.price
end

local function styleTile(ctx: Context, option: VehicleStyle.OptionDef, choice: VehicleStyle.Choice, icon: string): Tile
	local state, note, price = BayMenu.styleState(ctx, option.id, choice.id)
	local kit = option.kit and VehicleStyle.getKit(option.kit)
	return {
		id = choice.id,
		name = string.upper(choice.name),
		state = state,
		price = price,
		note = note,
		icon = icon,
		color = choice.color,
		detail = if kit then kit.name .. ":  " .. kit.blurb .. "  One kit fits every car." else option.name,
		action = { kind = "style", option = option.id, value = choice.id },
	}
end

-- True when the page makes sense for this car (a slot it does not have is hidden).
function BayMenu.fits(def: VehicleCatalog.VehicleDef, id: string): boolean
	local info = pages[id]
	return info ~= nil and (info.slot == nil or table.find(def.slots, info.slot) ~= nil)
end

-- The tiles of a "grid" page, in order.
function BayMenu.tiles(ctx: Context, id: string): { Tile }
	local info = pages[id]
	local tiles: { Tile } = {}
	if not info or info.kind ~= "grid" then
		return tiles
	end
	local owner = BayMenu.owner(ctx.profile, ctx.def.id)
	if children[id] then
		for _, child in children[id] do
			if BayMenu.fits(ctx.def, child) then
				local target = pages[child]
				table.insert(tiles, {
					id = child,
					name = target.title,
					state = "nav",
					price = 0,
					note = "",
					icon = target.icon,
					color = nil,
					detail = "",
					action = { kind = "page", page = child },
				})
			end
		end
	elseif info.category then
		local category = Tuning.get(info.category) :: Tuning.CategoryDef
		for stage = 0, Tuning.MAX_STAGE do
			table.insert(tiles, tuningTile(ctx, owner, category, stage))
		end
	elseif info.slot then
		for _, item in Customization.itemsForSlot(info.slot, ctx.def) do
			table.insert(tiles, itemTile(ctx, owner, info.slot, item, info.icon))
		end
		-- the standard part first, passes last
		local standard = Customization.defaultItem(info.slot)
		local function order(tile: Tile): number
			return if tile.id == standard then 0 elseif tile.state == "pass" then 2 else 1
		end
		table.sort(tiles, function(a: Tile, b: Tile): boolean
			local left, right = order(a), order(b)
			if left ~= right then
				return left < right
			elseif a.price ~= b.price then
				return a.price < b.price
			end
			return a.id < b.id
		end)
	elseif info.option then
		local option = VehicleStyle.get(info.option) :: VehicleStyle.OptionDef
		for _, choice in option.choices or {} do
			table.insert(tiles, styleTile(ctx, option, choice, info.icon))
		end
	end
	return tiles
end

-- A copy of `draft` with an action applied (pages change nothing).
function BayMenu.with(draft: Draft, action: Action?): Draft
	local copy: Draft = {
		loadout = table.clone(draft.loadout),
		tuning = table.clone(draft.tuning),
		style = table.clone(draft.style),
	}
	if not action then
		return copy
	end
	if action.slot and action.item then
		copy.loadout[action.slot] = action.item
		if action.slot == "paint" then
			copy.style.paint = nil -- a catalogue paint replaces the mixed colour
		end
	elseif action.category and action.stage then
		copy.tuning[action.category] = if action.stage > 0 then action.stage else nil
	elseif action.option and action.value then
		copy.style[action.option] = action.value
		copy.style = VehicleStyle.sanitize(copy.style)
	end
	return copy
end

-- The saved setup of a car as a draft (what "discard" returns to).
function BayMenu.saved(def: VehicleCatalog.VehicleDef, profile: Types.PublicProfile): Draft
	local car = profile.vehicles[def.id]
	local owner = BayMenu.owner(profile, def.id)
	local loadout = Customization.sanitize(def, if car then car.loadout else {}, function(itemId: string): boolean
		local item = Customization.getItem(itemId)
		return item ~= nil and Builds.ownsItem(owner, item)
	end)
	return {
		loadout = loadout,
		tuning = if car then table.clone(car.tuning) else {},
		style = VehicleStyle.sanitize(if car then car.style else {}, function(kitId: string): boolean
			return profile.items[kitId] == true
		end),
	}
end

local function same(a: { [string]: any }, b: { [string]: any }): boolean
	for key, value in a do
		if b[key] ~= value then
			return false
		end
	end
	for key in b do
		if a[key] == nil then
			return false
		end
	end
	return true
end

-- Which parts of two drafts differ: loadout, tuning, style.
function BayMenu.changes(a: Draft, b: Draft): (boolean, boolean, boolean)
	return not same(a.loadout, b.loadout), not same(a.tuning, b.tuning), not same(a.style, b.style)
end

return BayMenu
