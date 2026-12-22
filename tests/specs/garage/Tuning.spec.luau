-- Config/Tuning (contract C2): categories, stages, resolve, prices, attributes.

return function(t)
	local expect = t.expect
	local env, Tuning

	local KEYS = {
		"power",
		"torque",
		"mass",
		"grip",
		"brake",
		"shiftTime",
		"boostLag",
		"loudness",
		"rasp",
		"crackle",
	}

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		Tuning = env.require("ReplicatedStorage/Shared/Config/Tuning")
	end)

	t.it("has the eight contract categories with four stages each", function()
		local ids = {}
		for _, category in Tuning.categories do
			table.insert(ids, category.id)
			expect(category.stages).toHaveLength(4)
			for _, stage in category.stages do
				expect(#stage.name).toBeGreaterThan(0)
				for key in stage.effects do
					expect(table.find(KEYS, key) ~= nil).toBe(true)
				end
			end
		end
		table.sort(ids)
		expect(ids).toEqual({
			"brakes",
			"engine",
			"exhaust",
			"suspension",
			"tires",
			"transmission",
			"turbo",
			"weight",
		})
	end)

	t.it("resolves stock to neutral, whatever it is given", function()
		for _, stages in { {}, { engine = 0 }, { nope = 4 }, { engine = "x" }, { engine = 0 / 0 }, { engine = -3 } } do
			expect(Tuning.resolve(stages)).toEqual(Tuning.NEUTRAL)
		end
		expect(Tuning.resolve(nil)).toEqual(Tuning.NEUTRAL)
		local a = Tuning.resolve({})
		a.power = 9
		expect(Tuning.NEUTRAL.power).toBe(1) -- a fresh table every time
		expect(Tuning.resolve({ engine = 99 })).toEqual(Tuning.resolve({ engine = 4 }))
	end)

	t.it("stacks parts: multipliers multiply, mass adds, rasp blends towards 1", function()
		local engine, turbo = Tuning.resolve({ engine = 4 }), Tuning.resolve({ turbo = 4 })
		local both = Tuning.resolve({ engine = 4, turbo = 4 })
		expect(both.power).toBeNear(engine.power * turbo.power, 1e-9)
		expect(both.torque).toBeNear(engine.torque * turbo.torque, 1e-9)
		expect(both.boostLag).toBeNear(turbo.boostLag, 1e-9)
		local light = Tuning.resolve({ weight = 2, exhaust = 3 })
		expect(light.mass).toBe(-75 - 14)
		local loud = Tuning.resolve({ engine = 4, exhaust = 4 })
		expect(loud.rasp).toBeNear(1 - (1 - 0.15) * (1 - 0.9), 1e-9)
		expect(loud.rasp).toBeLessThan(1)
	end)

	t.it("improves with every stage and keeps a full build within sane limits", function()
		for _, category in Tuning.categories do
			local before = Tuning.NEUTRAL
			for stage = 1, 4 do
				local e = Tuning.resolve({ [category.id] = stage })
				-- a score that rises when the car gets better or louder
				local function score(x)
					return x.power * 2 + x.torque + x.grip * 4 + x.brake * 2 - x.shiftTime - x.mass / 100 + x.rasp
				end
				expect(score(e)).toBeGreaterThan(score(before))
				expect(e.loudness).toBeGreaterOrEqual(before.loudness)
				before = e
			end
		end
		local full = {}
		for _, category in Tuning.categories do
			full[category.id] = 4
		end
		local e = Tuning.resolve(full)
		expect(e.power).toBeBetween(1.6, 2)
		expect(e.torque).toBeBetween(1.6, 2)
		expect(e.mass).toBeBetween(-260, -150)
		expect(e.grip).toBeBetween(1.15, 1.3)
		expect(e.brake).toBeBetween(1.3, 1.5)
		expect(e.shiftTime).toBeBetween(0.35, 0.5)
		expect(e.boostLag).toBeBetween(0, 0.4)
		expect(e.loudness).toBeBetween(8, 14)
		expect(e.rasp).toBeBetween(0.8, 1)
		expect(e.crackle).toBeBetween(0.8, 1)
	end)

	t.it("prices rise with the stage and with the car's tier; stock and unknown parts cost nothing", function()
		for _, category in Tuning.categories do
			for tier = 1, 7 do
				for stage = 1, 4 do
					local price = Tuning.price(category.id, stage, tier)
					expect(price % 100).toBe(0)
					expect(price).toBeGreaterThan(Tuning.price(category.id, stage - 1, tier))
					if tier > 1 then
						expect(price).toBeGreaterThan(Tuning.price(category.id, stage, tier - 1))
					end
				end
			end
		end
		expect(Tuning.price("engine", 0, 3)).toBe(0)
		expect(Tuning.price("nitro", 3, 3)).toBe(0)
		expect(Tuning.price("engine", 4, 99)).toBe(Tuning.price("engine", 4, 7))
	end)

	t.it("round-trips through the model attributes as integers", function()
		local model = env.roblox.Instance.new("Model")
		Tuning.write(model, { engine = 3, exhaust = 2.7, junk = 4 })
		expect(model:GetAttribute("Tune_engine")).toBe(3)
		expect(model:GetAttribute("Tune_exhaust")).toBe(2)
		expect(model:GetAttribute("Tune_weight")).toBe(0)
		expect(model:GetAttribute("Tune_junk")).toBeNil()
		expect(Tuning.read(model)).toEqual({ engine = 3, exhaust = 2 })
		Tuning.write(model, nil)
		expect(Tuning.read(model)).toEqual({})
	end)
end
