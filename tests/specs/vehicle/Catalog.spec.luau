--[[
	VehicleCatalog: shape, garage numbers, tier ordering, distinct handling.
	(The rig-measured numbers are asserted in Dynamics.spec.luau.)
]]

return function(t)
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local Units = env.require("ReplicatedStorage/Shared/Core/Units")

	-- contract C1 (docs/briefs/round3-contracts.md): ids per tier. The first
	-- fourteen ids of the game are all still here: profiles store them.
	local TIERS = {
		{ "sentinel", "dart", "sentinel_pi" },
		{ "outrider", "patrolman", "bastion", "vantage" },
		{ "warden", "mustero", "rally_rs", "bruiser", "outrider_hp" },
		{ "stratos", "regent", "avanti_rs", "fury", "ronin", "stingray" },
		{ "warden_srx", "kestrel", "apex", "fury_interceptor", "argent" },
		{ "vantor", "colossus", "papilio" },
		{ "tempest", "monarch" },
	}
	local STYLES = { "sedan", "compact", "suv", "muscle", "sport", "gt", "super", "wagon", "pickup" }
	local AUDIO = { "i4_compact", "v6_sedan", "v8_sedan", "v8_muscle", "v6_turbo", "v12_exotic" }
	-- displayed top speed (mph) per tier; the bands overlap a little on
	-- purpose: each tier has a heavy hauler that is slower and tougher
	local BANDS = { { 130, 150 }, { 133, 156 }, { 139, 176 }, { 180, 200 }, { 197, 206 }, { 190, 213 }, { 216, 262 } }
	-- real brands and models must not appear in anything a player reads
	local REAL = {
		"ford",
		"dodge",
		"chevrolet",
		"chevy",
		"audi",
		"bmw",
		"porsche",
		"lamborghini",
		"bugatti",
		"mclaren",
		"nissan",
		"subaru",
		"mercedes",
		"amg",
		"corvette",
		"mustang",
		"charger",
		"challenger",
		"hellcat",
		"gt%-r",
		"huracan",
		"aventador",
		"urus",
		"chiron",
		"raptor",
		"explorer",
		"tahoe",
		"durango",
		"impala",
		"taurus",
		"crown",
		"camaro",
	}

	t.describe("VehicleCatalog", function()
		t.it("has the 28 vehicles of the roster, ordered by tier then price", function()
			local all = Catalog.all()
			expect(#all).toBe(28)
			expect(#Catalog.TIER_NAMES).toBe(#TIERS)
			for tier, ids in TIERS do
				for _, id in ids do
					expect(Catalog.get(id)).toBeTruthy()
					expect(Catalog.get(id).tier).toBe(tier)
				end
			end
			for index = 2, #all do
				local a, b = all[index - 1], all[index]
				expect(a.tier <= b.tier).toBe(true)
				if a.tier == b.tier then
					expect(a.price <= b.price).toBe(true)
				end
			end
			expect(Catalog.get("nope")).toBeNil()
		end)

		t.it("starters are the free tier-1 cars", function()
			expect(Catalog.starterIds).toEqual({ "sentinel", "dart" })
			for _, id in Catalog.starterIds do
				local def = Catalog.get(id)
				expect(def.price).toBe(0)
				expect(def.tier).toBe(1)
				expect(def.unlockRank).toBe(1)
			end
		end)

		t.it("every entry is complete and uses known ids", function()
			for _, def in Catalog.all() do
				expect(def.name).toBeType("string")
				expect(#def.description).toBeGreaterThan(10)
				expect(table.find(STYLES, def.body.style)).toBeTruthy()
				expect(table.find(AUDIO, def.audio)).toBeTruthy()
				expect(#def.slots).toBeGreaterThan(10)
				for _, slot in def.slots do
					expect(table.find(Catalog.ALL_SLOTS, slot)).toBeTruthy()
				end
				for _, key in { "speed", "accel", "handling", "braking" } do
					expect(def.display[key]).toBeBetween(1, 10)
				end
				expect(def.price).toBeBetween(0, 2000000)
				expect(def.chassis.derived).toBeTruthy()
				expect(def.drivetrain).toBe(def.chassis.drivetrain.layout)
				expect(def.topSpeed).toBe(def.chassis.limits.topSpeed)
			end
			expect(#Catalog.ALL_SLOTS).toBe(20)
		end)

		t.it("garage power is the peak of the built torque curve", function()
			local ChassisSpec = env.require("ReplicatedStorage/Shared/Vehicle/ChassisSpec")
			for _, def in Catalog.all() do
				local spec = def.chassis
				local peak = 0
				for rpm = spec.engine.idle, spec.engine.redline, 10 do
					peak = math.max(peak, ChassisSpec.torqueNm(spec, rpm) * rpm * 2 * math.pi / 60 / 745.7)
				end
				expect(def.power).toBeNear(peak, 1.5)
			end
		end)

		t.it("tiers are ordered: speed bands, prices, ranks and acceleration", function()
			local tierMean, tierCount = {}, {}
			local minPrice, maxPrice = {}, {}
			for _, def in Catalog.all() do
				local tier = def.tier
				local mph = Units.toMph(def.topSpeed)
				expect(mph).toBeBetween(BANDS[tier][1] - 0.01, BANDS[tier][2] + 0.01)
				tierMean[tier] = (tierMean[tier] or 0) + def.zeroToSixty
				tierCount[tier] = (tierCount[tier] or 0) + 1
				minPrice[tier] = math.min(minPrice[tier] or math.huge, def.price)
				maxPrice[tier] = math.max(maxPrice[tier] or 0, def.price)
			end
			for tier = 2, #TIERS do
				expect(tierMean[tier] / tierCount[tier]).toBeLessThan(tierMean[tier - 1] / tierCount[tier - 1])
				expect(minPrice[tier]).toBeGreaterThan(maxPrice[tier - 1])
			end
			expect(maxPrice[#TIERS]).toBeGreaterThan(1500000)
			-- something new to buy at every rank, the top car at the top rank
			local ranks = {}
			for _, def in Catalog.all() do
				ranks[def.unlockRank] = true
				-- tiers 2 to 5 open every second rank, 6 and 7 with the last two
				local first = ({ 1, 3, 5, 7, 9, 11, 12 })[def.tier]
				expect(def.unlockRank).toBeBetween(first, first + (if def.tier <= 5 then 1 else 0))
			end
			for rank = 1, 12 do
				expect(ranks[rank]).toBe(true)
			end
		end)

		t.it("grip and braking rise with the tier, and every tier has an easy and a wild car", function()
			local grip, brake, count = {}, {}, {}
			local easy, wild = {}, {}
			for _, def in Catalog.all() do
				local c, tier = def.chassis, def.tier
				grip[tier] = (grip[tier] or 0) + (c.tires.front.grip + c.tires.rear.grip) / 2
				brake[tier] = (brake[tier] or 0) + c.brakes.force
				count[tier] = (count[tier] or 0) + 1
				-- easy: driven front wheels keep it straight; wild: the tyres let go hard
				easy[tier] = easy[tier] or c.drivetrain.layout ~= "RWD"
				wild[tier] = wild[tier] or c.drivetrain.layout == "RWD" or c.tires.rear.slideGrip < 0.83
			end
			for tier = 1, #TIERS do
				if tier > 1 then
					expect(grip[tier] / count[tier]).toBeGreaterThan(grip[tier - 1] / count[tier - 1])
					expect(brake[tier] / count[tier]).toBeGreaterThan(brake[tier - 1] / count[tier - 1])
				end
				expect(easy[tier]).toBe(true)
				expect(wild[tier]).toBe(true)
			end
		end)

		t.it("bodies have real proportions: wheels inside the body, four different sizes of car", function()
			for _, def in Catalog.all() do
				local b = def.body
				expect(b.wheelbase + 2 * b.wheelRadius).toBeLessThan(b.length)
				expect(b.wheelbase / b.length).toBeBetween(0.52, 0.64)
				expect(b.trackFront + b.wheelWidth).toBeLessThan(b.width + 0.15)
				expect(b.trackRear + b.wheelWidth).toBeLessThan(b.width + 0.15)
				expect(b.height).toBeBetween(3.9, 7.4) -- 1.09 m to 2.07 m
				expect(b.length).toBeBetween(15.5, 21.5) -- 4.34 m to 6.02 m
				expect(b.rideHeight).toBeGreaterThan(0.45)
			end
			-- body lengths in metres of the smallest, a mid-size and the largest car
			expect(Catalog.get("apex").body.length * 0.28).toBeNear(4.426, 0.01)
			expect(Catalog.get("stratos").body.length * 0.28).toBeNear(4.794, 0.01)
			expect(Catalog.get("bruiser").body.length * 0.28).toBeNear(5.908, 0.01)
		end)

		t.it("no real maker or model in names, classes and descriptions", function()
			for _, def in Catalog.all() do
				local text = string.lower(def.name .. " " .. def.class .. " " .. def.description)
				for _, word in REAL do
					expect(string.find(text, "%f[%w]" .. word .. "%f[%W]")).toBeNil()
				end
			end
		end)

		t.it("handling profiles are genuinely different", function()
			local seen = {}
			for _, def in Catalog.all() do
				local c = def.chassis
				local key = string.format(
					"%s|%.0f|%.2f|%.2f|%.2f|%.2f|%.0f",
					c.drivetrain.layout,
					c.mass.kg,
					c.mass.frontWeight,
					c.tires.front.grip,
					c.tires.rear.grip,
					c.suspension.front.frequency,
					c.steering.rate
				)
				expect(seen[key]).toBeNil()
				seen[key] = true
			end
			local layouts = {}
			for _, def in Catalog.all() do
				layouts[def.drivetrain] = true
			end
			expect(layouts.RWD and layouts.FWD and layouts.AWD).toBe(true)
		end)
	end)
end
