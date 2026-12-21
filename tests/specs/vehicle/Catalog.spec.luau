--[[
	VehicleCatalog: shape, garage numbers, tier ordering, distinct handling.
	(The rig-measured numbers are asserted in Dynamics.spec.luau.)
]]

return function(t)
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
	local Units = env.require("ReplicatedStorage/Shared/Core/Units")

	local IDS = {
		"sentinel",
		"dart",
		"outrider",
		"sentinel_pi",
		"vantage",
		"warden",
		"fury",
		"outrider_hp",
		"stratos",
		"kestrel",
		"warden_srx",
		"vantor",
		"apex",
		"fury_interceptor",
	}
	local STYLES = { "sedan", "compact", "suv", "muscle", "sport", "gt", "super" }
	local AUDIO = { "i4_compact", "v6_sedan", "v8_sedan", "v8_muscle", "v6_turbo", "v12_exotic" }
	-- GAME_DESIGN §3 speed bands (displayed mph) per tier
	local BANDS = { { 138, 148 }, { 152, 165 }, { 172, 188 }, { 190, 202 }, { 208, 220 } }

	t.describe("VehicleCatalog", function()
		t.it("has the fourteen vehicles, ordered by tier then price", function()
			local all = Catalog.all()
			expect(#all).toBe(14)
			for _, id in IDS do
				expect(Catalog.get(id)).toBeTruthy()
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
				expect(def.price).toBeBetween(0, 950000)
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
			for tier = 2, 5 do
				expect(tierMean[tier] / tierCount[tier]).toBeLessThan(tierMean[tier - 1] / tierCount[tier - 1])
				expect(minPrice[tier]).toBeGreaterThan(maxPrice[tier - 1])
			end
			expect(maxPrice[5]).toBeGreaterThan(800000)
			for _, def in Catalog.all() do
				expect(def.unlockRank).toBeBetween(1 + (def.tier - 1) * 2, 2 + (def.tier - 1) * 3)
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
