-- The pay ceiling: no mode pays more per hour than Activities.MaxHourlyFactor
-- x Free Patrol's typical hour (docs/reports/economy.md "Typical" profile,
-- priced with the shipped formulas) at the mode's rank band, even if every
-- run is an S and runs go back to back as fast as the server allows.

return function(t)
	local expect = t.expect

	t.it("keeps every mode under the hourly ceiling", function()
		local env = t.newEnv({ side = "server" })
		local Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
		local ActivityEconomy = env.require("ReplicatedStorage/Shared/Activity/ActivityEconomy")
		local Routes = env.require("ReplicatedStorage/Shared/Activity/Routes")
		local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		local WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		local data = WorldData.get()
		local fastestCar = 0
		for _, def in VehicleCatalog.all() do
			fastestCar = math.max(fastestCar, def.topSpeed)
		end
		for band = 1, 5 do
			local credits, xp = ActivityEconomy.typicalHour(band)
			print(
				string.format(
					"[measure] Free Patrol typical hour, band %d: %d cr / %d XP (base)",
					band,
					math.floor(credits),
					math.floor(xp)
				)
			)
		end
		for _, mode in Activities.all() do
			local ceilingCredits, ceilingXp = ActivityEconomy.ceiling(mode)
			for _, variant in mode.variants do
				-- fastest valid run: Time Attack at the fastest catalog car's top
				-- speed in a straight line; the rest bounded by their cooldown /
				-- duration (pursuits counted as instant).
				local fastest = 0
				if mode.kind == "timeattack" then
					local route = Routes.forVariant(data.graph, data.plan, variant)
					fastest = route.length / fastestCar
				elseif mode.kind == "enforcement" then
					fastest = variant.duration or 0
				end
				local credits, xp = ActivityEconomy.modeHour(mode, variant, fastest)
				print(
					string.format(
						"[measure] %s/%s: worst case %d cr / %d XP per hour vs ceiling %d / %d (%.2fx / %.2fx typical)",
						mode.id,
						variant.id,
						math.floor(credits),
						math.floor(xp),
						math.floor(ceilingCredits),
						math.floor(ceilingXp),
						credits / (ceilingCredits / Activities.MaxHourlyFactor),
						xp / (ceilingXp / Activities.MaxHourlyFactor)
					)
				)
				expect(credits).toBeLessOrEqual(ceilingCredits)
				expect(xp).toBeLessOrEqual(ceilingXp)
			end
		end
		-- training pays only the one-off graduation (ProgressService), never per run
		expect(Activities.get("training").reward.credits).toBe(0)
	end)

	t.it("is a real ceiling: an uncooled 60 s mode paying the economy model's activity base would break it", function()
		local env = t.newEnv({ side = "server" })
		local Activities = env.require("ReplicatedStorage/Shared/Config/Activities")
		local ActivityEconomy = env.require("ReplicatedStorage/Shared/Activity/ActivityEconomy")
		local mode = table.clone(Activities.get("challenge"))
		mode.rewardCooldown = 0
		mode.reward = { credits = 900, xp = 220 } -- tools/economy/simulate.luau MODEL.activityBase
		local variant = table.clone(mode.variants[1])
		variant.reward = nil
		local credits = ActivityEconomy.modeHour(mode, variant, 60)
		local ceiling = ActivityEconomy.ceiling(mode)
		expect(credits).toBeGreaterThan(ceiling)
	end)
end
