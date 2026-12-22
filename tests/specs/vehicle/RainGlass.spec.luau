-- Rain on the windscreen: the drops and wipers as numbers, the measured glass
-- of every car, the view in the cockpit, and lightning.

return function(t)
	local expect = t.expect
	local SHARED = "ReplicatedStorage/Shared/"
	local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/"

	local function seeded()
		local seed = 7
		return function()
			seed = (seed * 16807) % 2147483647
			return seed / 2147483647
		end
	end

	local function count(state)
		local on = 0
		for _, drop in state.drops do
			if drop.on then
				on += 1
			end
		end
		return on
	end

	t.it("fills with drops, keeps them on the glass and lets the wipers clear their arc", function()
		local env = t.newEnv({ side = "client" })
		local Rain = env.require(SHARED .. "Vehicle/Cockpit/RainGlass")
		local state = Rain.new(2.6, 5.4, 4.6, seeded())
		expect(Rain.active(state)).toBe(false)
		local cleared = math.huge
		for frame = 1, 600 do
			Rain.step(state, 1, 0, 1 / 60)
			for _, drop in state.drops do
				if drop.on then
					expect(drop.y).toBeBetween(0, state.height)
					expect(math.abs(drop.x)).toBeLessOrEqual(Rain.half(state, drop.y) + 1e-6)
				end
			end
			expect(state.angle).toBeBetween(Rain.REST - 1e-6, Rain.REST + Rain.SWEEP + 1e-6)
			if frame > 200 then
				cleared = math.min(cleared, count(state))
			end
		end
		expect(count(state)).toBeGreaterThan(10)
		expect(state.strokes).toBeBetween(5, 14)
		expect(cleared).toBeLessThan(Rain.DROPS * 0.8)
		-- the rain stops: a last strokes, then parked and dry
		for _ = 1, 60 * 12 do
			Rain.step(state, 0, 0, 1 / 60)
		end
		expect(Rain.active(state)).toBe(false)
		expect(state.angle).toBeNear(Rain.REST, 1e-6)
	end)

	t.it("runs drops down at a standstill and up in the wind of a fast car", function()
		local env = t.newEnv({ side = "client" })
		local Rain = env.require(SHARED .. "Vehicle/Cockpit/RainGlass")
		local function drift(speed)
			local state = Rain.new(2.6, 5.4, 4.6, seeded())
			local drop = state.drops[1]
			-- outside both blades' reach
			drop.on, drop.x, drop.y, drop.size, drop.left, drop.run = true, 2.2, 1.3, 0.1, 9, 1
			Rain.step(state, 0, speed, 0.1)
			return drop.y - 1.3
		end
		expect(drift(0)).toBeLessThan(0)
		expect(drift(250)).toBeGreaterThan(0.05)
	end)

	t.it("knows the windscreen and all three mirrors of every modelled patrol car", function()
		local env = t.newEnv({ side = "client" })
		local Fit = env.require(SHARED .. "Config/CockpitFit")
		local Library = env.require(SHARED .. "Vehicle/Mesh/PackLibrary")
		local checked = 0
		for _, def in env.require(SHARED .. "Config/VehicleCatalog").all() do
			local pack = Library.get(def.id)
			if pack then
				checked += 1
				local fit = Fit[def.id]
				expect(fit).toBeTruthy()
				local eye = pack.data.empties.EyeDriver
				local w = fit.windscreen
				expect(w[3]).toBeLessThan(eye[3]) -- ahead of the driver
				expect(w[5]).toBeGreaterThan(0) -- leans back: outside looks up and forward
				expect(w[6]).toBeLessThan(0)
				expect(w[7]).toBeBetween(1.4, 3.6)
				expect(w[8]).toBeBetween(4, 6.6)
				expect(fit.left[1]).toBeNear(-fit.right[1], 0.02)
				expect(fit.inner[3]).toBeLessThan(eye[3])
				for _, name in { "inner", "left", "right" } do
					expect(fit[name][6]).toBeGreaterThan(0.8) -- looks back
				end
			end
		end
		expect(checked).toBeGreaterOrEqual(20)
	end)

	t.it("draws rain only in the cockpit view, on the glass, and takes it away again", function()
		local ClientScene = t.load("sim/ClientScene")
		local scene = ClientScene.new(t, { vehicleId = "sentinel", controllers = {} })
		local env = scene.env
		local Windscreen = env.require(CLIENT .. "Cockpit/Windscreen")
		local model = scene.model
		local chassis = model.PrimaryPart
		local view = Windscreen.new("sentinel", model, chassis, 1.6)
		expect(view).toBeTruthy()
		expect(Windscreen.new("no_such_car", model, chassis, 1.6)).toBeNil()
		local part = model:FindFirstChild("WindscreenRain")
		expect(part.CanCollide).toBe(false)
		expect(part.CanQuery).toBe(false)
		expect(part.Massless).toBe(true)
		-- the drawn side looks at the driver
		local inward = chassis.CFrame:VectorToObjectSpace(-part.CFrame.LookVector)
		expect(inward.Z).toBeGreaterThan(0)
		for _ = 1, 240 do
			Windscreen.step(view, 1, 60, 1 / 60)
		end
		local shown = 0
		for _, child in part.Rain:GetChildren() do
			if child.Name == "Drop" and child.Visible then
				shown += 1
			end
		end
		expect(shown).toBeGreaterThan(10)
		Windscreen.destroy(view)
		expect(model:FindFirstChild("WindscreenRain")).toBeNil()
	end)

	t.it("flashes at the same moment for everyone, faintly with reduced flashing", function()
		local env = t.newEnv({ side = "client" })
		local Storm = env.require(CLIENT .. "Controllers/Environment/Storm")
		local strikes = 0
		for now = 0, 1400, Storm.EVERY do
			local a, b = Storm.strike(now + 0.5), Storm.strike(now + Storm.EVERY - 0.5)
			expect(a and a.at).toBe(b and b.at)
			if a then
				strikes += 1
				expect(a.at + Storm.LENGTH).toBeLessThan(now + Storm.EVERY) -- never cut off
				expect(a.at + Storm.DELAY[2] + 1).toBeLessOrEqual(now + Storm.EVERY + 1e-6)
			end
		end
		expect(strikes).toBeBetween(40, 80)
		local peak, faint = 0, 0
		for since = 0, 0.6, 0.01 do
			peak = math.max(peak, Storm.flash(since, 1, false))
			faint = math.max(faint, Storm.flash(since, 1, true))
		end
		expect(peak).toBeGreaterThan(0.9)
		expect(faint).toBeLessThan(0.2)
		expect(Storm.flash(-1, 1, false)).toBe(0)
		expect(Storm.flash(2, 1, false)).toBe(0)
	end)
end
