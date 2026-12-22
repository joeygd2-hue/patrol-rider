--!strict
--[[
	Builds — what a player gets when they load a build on one of their cars:
	the parts they may fit now, what can be bought for the rest and what they
	cannot have yet. Pure; the server decides with it, the UI previews with it.
]]

local Customization = require(script.Parent.Parent.Config.Customization)
local Tuning = require(script.Parent.Parent.Config.Tuning)
local VehicleCatalog = require(script.Parent.Parent.Config.VehicleCatalog)
local VehicleStyle = require(script.Parent.Parent.Config.VehicleStyle)
local Types = require(script.Parent.Parent.Types)

export type Owner = {
	rank: number,
	items: { [string]: boolean },
	parts: { [string]: number }, -- owned stages of the target car
	odometer: number,
	hasPass: (passKey: string) -> boolean,
}

export type Purchase = {
	kind: "item" | "kit" | "tuning",
	id: string, -- item, kit or tuning category id
	stage: number, -- tuning only
	name: string,
	price: number,
}

export type Plan = {
	loadout: Types.Loadout,
	tuning: Tuning.Stages,
	style: { [string]: string },
	buy: { Purchase }, -- missing, can be bought with credits
	blocked: { string }, -- names of parts that need a rank or a pass
	price: number, -- sum of `buy`
}

local Builds = {}

-- Whether the owner may fit a customization item now. Pure.
function Builds.ownsItem(owner: Owner, item: Customization.ItemDef): boolean
	if item.passKey and not owner.hasPass(item.passKey) then
		return false
	end
	return owner.items[item.id] == true or (item.price == 0 and owner.rank >= item.unlockRank)
end

-- Resolves `build` for the car `def`. With `buyMissing` the plan's loadout,
-- tuning and style already contain the parts listed in `buy`. Pure.
function Builds.plan(def: VehicleCatalog.VehicleDef, build: Types.BuildData, owner: Owner, buyMissing: boolean): Plan
	local buy: { Purchase } = {}
	local blocked: { string } = {}
	local price = 0
	local function want(purchase: Purchase)
		table.insert(buy, purchase)
		price += purchase.price
	end

	local allowed: { [string]: boolean } = {}
	for _, slot in def.slots do
		local item = Customization.getItem(build.loadout[slot] or "")
		if item and item.slot == slot and item.id ~= Customization.defaultItem(slot) then
			if Builds.ownsItem(owner, item) then
				allowed[item.id] = true
			elseif owner.rank < item.unlockRank or (item.passKey and not owner.hasPass(item.passKey)) then
				table.insert(blocked, item.name)
			else
				want({ kind = "item", id = item.id, stage = 0, name = item.name, price = item.price })
				allowed[item.id] = buyMissing
			end
		end
	end

	local tuning: Tuning.Stages = {}
	for _, category in Tuning.categories do
		local stage = build.tuning[category.id] or 0
		local owned = owner.parts[category.id] or 0
		if stage > owned then
			local cost = if Tuning.earned(category.id, stage, owner.odometer)
				then 0
				else Tuning.price(category.id, stage, def.tier)
			want({
				kind = "tuning",
				id = category.id,
				stage = stage,
				name = category.name .. " " .. Tuning.STAGE_NAMES[stage],
				price = cost,
			})
			-- without buying, the best stage they do own
			stage = if buyMissing then stage else owned
		end
		if stage > 0 then
			tuning[category.id] = stage
		end
	end

	local kits: { [string]: boolean } = {}
	for optionId in VehicleStyle.sanitize(build.style) do
		local option = VehicleStyle.get(optionId) :: VehicleStyle.OptionDef
		local kit = option.kit and VehicleStyle.getKit(option.kit)
		if kit and kits[kit.id] == nil then
			if owner.items[kit.id] then
				kits[kit.id] = true
			elseif owner.rank < kit.unlockRank then
				kits[kit.id] = false
				table.insert(blocked, kit.name)
			else
				want({ kind = "kit", id = kit.id, stage = 0, name = kit.name, price = kit.price })
				kits[kit.id] = buyMissing
			end
		end
	end

	table.sort(buy, function(a: Purchase, b: Purchase): boolean
		return if a.price == b.price then a.id < b.id else a.price > b.price
	end)
	return {
		loadout = Customization.sanitize(def, build.loadout, function(itemId: string): boolean
			return allowed[itemId] == true
		end),
		tuning = tuning,
		style = VehicleStyle.sanitize(build.style, function(kitId: string): boolean
			return kits[kitId] == true
		end),
		buy = buy,
		blocked = blocked,
		price = price,
	}
end

return Builds
