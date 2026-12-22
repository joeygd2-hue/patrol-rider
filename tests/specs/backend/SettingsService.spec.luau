-- SettingsService: per-key validation, clamping, correction of the client.

return function(t)
	local expect = t.expect
	local Backend = t.load("specs/backend/support/Backend")
	local world, env, Settings, Data

	t.beforeEach(function()
		world = Backend.start(t, { services = { "SettingsService" } })
		env = world.env
		Settings = world.Settings
		Data = world.Data
	end)

	t.it("stores valid keys, clamps numbers and drops the rest, key by key", function()
		local player = world.join("Rookie", 501)
		local changes = {}
		Settings.Changed:Connect(function(_, keys)
			table.insert(changes, keys)
		end)
		env.fireRemote("UpdateSettings", player, {
			speedUnit = "kph",
			engineVolume = 7, -- clamped to 1
			radarThreshold = 15.6, -- rounded to an integer: 16
			transmission = "warp", -- not an option: dropped
			hacks = true, -- unknown key: dropped
			sirenVolume = 0.333, -- 0.01 steps: 0.33
		})
		local settings = Data.getProfile(player).settings
		expect(settings.speedUnit).toBe("kph")
		expect(settings.engineVolume).toBe(1)
		expect(settings.radarThreshold).toBe(16)
		expect(settings.transmission).toBe("auto")
		expect(settings.hacks).toBeNil()
		expect(settings.sirenVolume).toBe(0.33)
		expect(changes[1]).toEqual({ "engineVolume", "radarThreshold", "sirenVolume", "speedUnit" })
	end)

	t.it("rejects malformed patches at the remote boundary", function()
		local player = world.join("Rookie", 501)
		env.fireRemote("UpdateSettings", player, "speedUnit=kph")
		env.fireRemote("UpdateSettings", player, { speedUnit = { "kph" } })
		env.fireRemote("UpdateSettings", player, { masterVolume = 0 / 0 })
		expect(Data.getProfile(player).settings.speedUnit).toBe("mph")
		expect(Data.getProfile(player).settings.masterVolume).toBe(1)
	end)

	t.it("re-syncs the authoritative values after a rejected optimistic change", function()
		local player = world.join("Rookie", 501)
		env.fireRemote("ClientReady", player)
		env.advance(0.1, 5)
		env.clearSent()
		env.fireRemote("UpdateSettings", player, { cameraMode = "drone" })
		env.advance(0.1, 5)
		local sync = env.lastSent("ProfileSync", player)
		expect(sync).toBeTruthy()
		expect(sync.args[1].settings.cameraMode).toBe("chase")
		expect(Settings.get(player, "cameraMode")).toBe("chase")
	end)

	t.it("keeps settings across rejoin", function()
		local player = world.join("Rookie", 501)
		Settings.apply(player, { reducedFlashing = true })
		world.leave(player)
		player = world.join("Rookie", 501)
		expect(Settings.get(player, "reducedFlashing")).toBe(true)
	end)
end
