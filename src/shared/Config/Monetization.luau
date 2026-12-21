--!strict
--[[
	Monetization — game passes and developer products (GAME_DESIGN §7).

	Everything sold is cosmetic or convenience. Nothing here changes a payout,
	a speed, an arrest or a rank; there is no currency pack, multiplier, boost,
	loss-recovery or random-reward product. docs/MONETIZATION.md has the
	rationale, the benchmark each price comes from and the validation flow.

	`id = 0` means "not created in the Creator Dashboard yet": the pass is
	treated as not owned by anyone, the product cannot be granted, and no
	MarketplaceService call is made for it. Paste the real ids here once they
	exist (docs/RELEASE_CHECKLIST.md). `robux` is the intended price and is
	only documentation — the real price is whatever the dashboard says.

	Pass keys are the stable names the rest of the game uses:
	  MonetizationService.hasPass(player, "custom_plates")
	  Customization ItemDef.passKey = "lighting_lab"
	  Types.PublicProfile.passes.vip
	Lookups ignore case and separators ("LightingLab", "lighting-lab" and
	"lighting_lab" are the same key).
]]

export type PassDef = {
	key: string,
	id: number, -- game pass id, 0 = not configured
	name: string,
	robux: number,
	description: string,
}

export type ProductDef = {
	key: string,
	id: number, -- developer product id, 0 = not configured
	name: string,
	robux: number,
	description: string,
	-- Customization item ids this bundle unlocks permanently. Cosmetic only;
	-- an id that does not exist (or that is pass-gated) is skipped.
	items: { string },
}

local Monetization = {}

Monetization.passes = {
	{
		key = "vip",
		id = 0,
		name = "VIP",
		robux = 199,
		description = "VIP livery and trim set, a VIP tag on your unit, and two extra loadout preset slots.",
	},
	{
		key = "custom_plates",
		id = 0,
		name = "Custom Plates",
		robux = 129,
		description = "Write your own licence plate text (filtered) on every vehicle you own.",
	},
	{
		key = "lighting_lab",
		id = 0,
		name = "Lighting Lab",
		robux = 149,
		description = "Extra flash patterns and lightbar colour sets.",
	},
	{
		key = "siren_pack",
		id = 0,
		name = "Siren Pack",
		robux = 99,
		description = "Additional siren tone sets and air horns.",
	},
	{
		key = "garage_plus",
		id = 0,
		name = "Garage+",
		robux = 99,
		description = "Four more loadout preset slots.",
	},
	{
		key = "private_patrol",
		id = 0,
		name = "Private Patrol",
		robux = 399,
		description = "Controls for a private server you own: time of day, weather, traffic density and call rate.",
	},
} :: { PassDef }

-- Developer products: cosmetic bundles only. The item lists are filled in from
-- Config/Customization once the art catalogue is final; an empty list (or
-- id = 0) keeps the product inert.
Monetization.products = {
	{
		key = "bundle_night_shift",
		id = 0,
		name = "Night Shift Collection",
		robux = 149,
		description = "A matte-black livery set with low-profile markings and smoked lenses.",
		items = {},
	},
	{
		key = "bundle_heritage",
		id = 0,
		name = "Heritage Collection",
		robux = 149,
		description = "Classic two-tone liveries, chrome trim and gold unit numerals.",
		items = {},
	},
	{
		key = "bundle_season",
		id = 0,
		name = "Seasonal Collection",
		robux = 199,
		description = "The current time-limited cosmetic collection (rotated by live ops).",
		items = {},
	},
} :: { ProductDef }

-- Loadout preset slots (Types.PublicProfile.garageSlots).
Monetization.GarageSlots = {
	base = 4,
	bonus = {
		garage_plus = 4,
		vip = 2,
	} :: { [string]: number },
}

-- How many processed purchase ids a profile remembers for receipt idempotency.
Monetization.ReceiptHistory = 100

-- Canonical form of a pass / product key: lower case, letters and digits only.
function Monetization.normalizeKey(key: string): string
	return (string.gsub(string.lower(key), "[^%w]", ""))
end

-- The pass registered under a key (any spelling), or nil.
function Monetization.getPass(key: string): PassDef?
	local wanted = Monetization.normalizeKey(key)
	for _, pass in Monetization.passes do
		if Monetization.normalizeKey(pass.key) == wanted then
			return pass
		end
	end
	return nil
end

-- The configured pass with this game pass id, or nil (id 0 never matches).
function Monetization.getPassById(id: number): PassDef?
	if id == 0 then
		return nil
	end
	for _, pass in Monetization.passes do
		if pass.id == id then
			return pass
		end
	end
	return nil
end

-- The configured product with this developer product id, or nil (id 0 never matches).
function Monetization.getProductById(id: number): ProductDef?
	if id == 0 then
		return nil
	end
	for _, product in Monetization.products do
		if product.id == id then
			return product
		end
	end
	return nil
end

return Monetization
