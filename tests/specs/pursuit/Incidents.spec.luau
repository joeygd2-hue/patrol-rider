-- Config/Incidents: the launch incident table and the rules that scale an
-- incident to the officer who gets it.

return function(t)
	local expect = t.expect
	local env, Incidents, PursuitConfig, VehicleCatalog, Units, Rng

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Incidents = env.require("ReplicatedStorage/Shared/Config/Incidents")
		PursuitConfig = env.require("ReplicatedStorage/Shared/Config/PursuitConfig")
		VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
	end)

	t.describe("table", function()
		t.it("has every launch incident type of the design document", function()
			local expected = {
				"speeding",
				"reckless",
				"street_racing",
				"stolen_vehicle",
				"bolo",
				"hit_and_run",
				"wrong_way",
				"impaired",
				"evading",
				"robbery_getaway",
			}
			for _, id in expected do
				expect(Incidents.get(id)).toBeTruthy()
			end
			expect(#Incidents.all()).toBe(#expected)
			expect(Incidents.get("jaywalking")).toBeNil()
		end)

		t.it("every type is well formed", function()
			local seen = {}
			for _, def in Incidents.all() do
				expect(seen[def.id]).toBeNil()
				seen[def.id] = true
				expect(#def.title).toBeGreaterThan(3)
				expect(def.priority).toBeBetween(1, 3)
				expect(def.minRank).toBeBetween(1, 12)
				expect(def.difficulty.min).toBeBetween(1, 5)
				expect(def.difficulty.max).toBeBetween(def.difficulty.min, 5)
				expect(def.complianceOdds).toBeBetween(0, 1)
				expect(def.stopFleeChance).toBeBetween(0, 0.5)
				expect(def.arrest.credits).toBeGreaterThan(0)
				expect(def.arrest.xp).toBeGreaterThan(0)
				expect(#def.vehicleClasses).toBeGreaterThan(0)
				expect(def.flee.aggression).toBeBetween(0, 1)
				-- reachable somehow: promoted from traffic or dispatched
				expect(def.ambientOneIn ~= nil or def.dispatchWeight > 0).toBe(true)
				-- a stop needs both outcomes, and a citation pays more than a warning
				expect((def.warning == nil) == (def.citation == nil)).toBe(true)
				if def.warning then
					expect(def.citation.credits).toBeGreaterThan(def.warning.credits)
					expect(def.arrest.credits).toBeGreaterThan(def.citation.credits)
				end
				if def.startsFleeing then
					expect(def.complianceOdds).toBe(0)
				end
				if def.flagOnly then
					expect(def.behaviour).toBeNil()
				end
			end
		end)

		t.it("harder types pay more and unlock later; the getaway call is elite", function()
			local getaway = Incidents.get("robbery_getaway")
			expect(getaway.minRank).toBeGreaterOrEqual(9)
			expect(getaway.difficulty.min).toBeGreaterOrEqual(4)
			for _, def in Incidents.all() do
				expect(getaway.arrest.credits).toBeGreaterOrEqual(def.arrest.credits)
			end
			expect(Incidents.get("speeding").minRank).toBe(1)
			expect(Incidents.get("speeding").complianceOdds).toBeNear(0.55, 1e-9)
		end)
	end)

	t.describe("scaling", function()
		t.it("maps ranks to the five rank bands", function()
			local bands = { 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 5 }
			for rank, band in bands do
				expect(Incidents.rankBand(rank)).toBe(band)
			end
			expect(Incidents.rankBand(0)).toBe(1)
			expect(Incidents.rankBand(40)).toBe(5)
		end)

		t.it("suspects run at 120-210 mph by difficulty", function()
			expect(Units.toMph(Incidents.fleeTopSpeed(1))).toBeNear(120, 1e-6)
			expect(Units.toMph(Incidents.fleeTopSpeed(5))).toBeNear(210, 1e-6)
			for difficulty = 2, 5 do
				expect(Incidents.fleeTopSpeed(difficulty)).toBeGreaterThan(Incidents.fleeTopSpeed(difficulty - 1))
			end
			expect(Incidents.fleeTopSpeed(99)).toBe(Incidents.fleeTopSpeed(5))
		end)

		t.it("a suspect is never faster than a tuned share of the pursuing vehicle", function()
			for difficulty = 1, 5 do
				for _, pursuerMph in { 100, 138, 142, 165, 188, 220 } do
					local pursuer = Units.fromMph(pursuerMph)
					local suspect = Incidents.fleeTopSpeed(difficulty, pursuer)
					expect(suspect).toBeLessOrEqual(pursuer * Incidents.pursuerMargin[difficulty] + 1e-9)
					expect(suspect).toBeLessOrEqual(Incidents.fleeTopSpeed(difficulty) + 1e-9)
					expect(suspect).toBeLessThan(pursuer)
				end
			end
			for difficulty = 1, 5 do
				expect(Incidents.pursuerMargin[difficulty]).toBeLessThan(1)
			end
		end)

		t.it("caps difficulty by rank band and vehicle tier", function()
			expect(Incidents.difficultyCap(1, 1)).toBe(1) -- a rookie in a rookie car
			expect(Incidents.difficultyCap(2, 1)).toBe(2)
			expect(Incidents.difficultyCap(5, 1)).toBe(2) -- a veteran in a starter car
			expect(Incidents.difficultyCap(3, 3)).toBe(3)
			expect(Incidents.difficultyCap(5, 5)).toBe(5)
			expect(Incidents.difficultyCap(1, 5)).toBe(1)

			local rng = Rng.new(11)
			for _, def in Incidents.all() do
				for band = 1, 5 do
					for tier = 1, 5 do
						local cap = Incidents.difficultyCap(band, tier)
						local seen = {}
						for _ = 1, 60 do
							local difficulty = Incidents.pickDifficulty(def, band, tier, rng:NextNumber())
							seen[difficulty] = true
							expect(difficulty).toBeBetween(1, cap)
							expect(difficulty).toBeLessOrEqual(def.difficulty.max)
							if def.difficulty.min <= cap then
								expect(difficulty).toBeGreaterOrEqual(def.difficulty.min)
							end
						end
						-- the whole allowed band is used
						local low = math.min(def.difficulty.min, cap)
						local high = math.min(def.difficulty.max, cap)
						for difficulty = low, high do
							expect(seen[difficulty]).toBe(true)
						end
					end
				end
			end
		end)

		t.it("every catalog vehicle can outrun the suspects it is given", function()
			local checked = 0
			for _, vehicle in VehicleCatalog.all() do
				local band = Incidents.rankBand(vehicle.unlockRank)
				for _, def in Incidents.all() do
					for rankBand = band, 5 do
						local cap = Incidents.difficultyCap(rankBand, vehicle.tier)
						for _, roll in { 0, 0.5, 0.999 } do
							local difficulty = Incidents.pickDifficulty(def, rankBand, vehicle.tier, roll)
							expect(difficulty).toBeLessOrEqual(cap)
							local suspect = Incidents.fleeTopSpeed(difficulty, vehicle.topSpeed)
							expect(suspect).toBeLessOrEqual(vehicle.topSpeed * 0.98 + 1e-9)
							checked += 1
						end
					end
				end
			end
			expect(checked).toBeGreaterThan(0)
			-- the free starters against the suspects a new player meets
			for _, id in VehicleCatalog.starterIds do
				local starter = VehicleCatalog.get(id)
				local suspect = Incidents.fleeTopSpeed(Incidents.difficultyCap(1, starter.tier), starter.topSpeed)
				local margin = Units.toMph(starter.topSpeed - suspect)
				print(
					string.format(
						"[measure] starter %s (%.0f mph) vs a rookie suspect (%.0f mph): %.0f mph in hand",
						id,
						Units.toMph(starter.topSpeed),
						Units.toMph(suspect),
						margin
					)
				)
				expect(margin).toBeGreaterOrEqual(10)
			end
		end)

		t.it("builds a flee profile that sharpens with the pursuit level", function()
			local def = Incidents.get("speeding")
			local top = Incidents.fleeTopSpeed(2, Units.fromMph(142))
			local previous = 0
			for level = 1, 5 do
				local profile = Incidents.fleeProfile(def, level, top)
				expect(profile.maxSpeed).toBe(top)
				expect(profile.runSignals).toBe(true)
				expect(profile.speedFactor).toBeGreaterThan(3)
				expect(profile.aggression).toBeGreaterOrEqual(previous)
				expect(profile.aggression).toBeGreaterOrEqual(def.flee.aggression)
				previous = profile.aggression
				expect(({ highway = true, streets = true, any = true })[profile.routeBias]).toBe(true)
			end
			expect(Incidents.fleeProfile(def, 1, top).routeBias).toBe(def.flee.routeBias)
			expect(Incidents.fleeProfile(def, 5, top).aggression).toBe(PursuitConfig.Levels.aggression[5])
		end)

		t.it("lowers compliance a little with rank band and never for runners", function()
			local speeding = Incidents.get("speeding")
			expect(Incidents.complianceOdds(speeding, 1)).toBeNear(0.55, 1e-9)
			expect(Incidents.complianceOdds(speeding, 5)).toBeNear(0.55 - 4 * Incidents.compliancePerBand, 1e-9)
			expect(Incidents.complianceOdds(Incidents.get("evading"), 1)).toBe(0)
			for _, def in Incidents.all() do
				for band = 1, 5 do
					expect(Incidents.complianceOdds(def, band)).toBeBetween(0, 0.9)
				end
			end
		end)
	end)

	t.describe("selection", function()
		t.it("dispatches only types the rank is eligible for, by weight", function()
			local rng = Rng.new(5)
			local counts: { [string]: number } = {}
			for _ = 1, 3000 do
				local def = Incidents.pickDispatch(1, rng:NextNumber())
				counts[def.id] = (counts[def.id] or 0) + 1
				expect(def.minRank).toBe(1)
				expect(def.dispatchWeight).toBeGreaterThan(0)
			end
			expect(counts.speeding).toBeGreaterThan(counts.impaired) -- weight 3 against 2
			expect(counts.robbery_getaway).toBeNil()

			local seen = {}
			for _ = 1, 3000 do
				seen[Incidents.pickDispatch(12, rng:NextNumber()).id] = true
			end
			for _, def in Incidents.all() do
				expect(seen[def.id] == true).toBe(def.dispatchWeight > 0)
			end
			expect(Incidents.pickDispatch(12, 0).id).toBe("speeding")
			expect(Incidents.pickDispatch(12, 0.999999)).toBeTruthy()
		end)

		t.it("promotes nearby traffic at about the 1-in-N rates", function()
			local rng = Rng.new(3)
			local counts: { [string]: number } = {}
			local cars = 60000
			for _ = 1, cars do
				local def = Incidents.rollAmbient(12, function(): number
					return rng:NextNumber()
				end)
				if def then
					counts[def.id] = (counts[def.id] or 0) + 1
					expect(def.ambientOneIn).toBeTruthy()
				end
			end
			expect(counts.speeding / cars).toBeBetween(1 / 40 * 0.85, 1 / 40 * 1.15)
			expect(counts.reckless / cars).toBeBetween(1 / 120 * 0.7, 1 / 120 * 1.3)
			expect(counts.street_racing).toBeGreaterThan(0)
			expect(counts.evading).toBeNil()

			-- a cadet only ever meets the rank-1 types
			for _ = 1, 20000 do
				local def = Incidents.rollAmbient(1, function(): number
					return rng:NextNumber()
				end)
				if def then
					expect(def.minRank).toBe(1)
				end
			end
		end)

		t.it("picks a suspect body from the preferred classes when one exists", function()
			local classes = { "sedan", "van", "coupe", "truck", "coupe" }
			local function classOf(body: number): string
				return classes[body]
			end
			local def = Incidents.get("speeding") -- coupe first
			local seen = {}
			for step = 0, 99 do
				seen[Incidents.pickBody(def, #classes, classOf, step / 100)] = true
			end
			expect(seen).toEqual({ [3] = true, [5] = true })
			-- nothing matches: any body
			local none = Incidents.pickBody(def, 2, function(): string
				return "bus"
			end, 0.7)
			expect(none).toBeBetween(1, 2)
		end)
	end)
end
