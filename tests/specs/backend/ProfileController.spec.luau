-- ProfileController (client): snapshots, optimistic settings, coalesced
-- UpdateSettings, server correction.

return function(t)
	local expect = t.expect
	local env, Controller, Schema, Template

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 900)
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = env.roblox.Instance.new("Folder")
		folder.Name = "Remotes"
		for name, def in RemoteDefs.defs do
			local className = if def.kind == "Function"
				then "RemoteFunction"
				elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = env.roblox.Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
		Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/ProfileController")
		Schema = env.require("ReplicatedStorage/Shared/Progression/ProfileSchema")
		Template = env.require("ReplicatedStorage/Shared/Progression/ProfileTemplate")
		Controller.Init(Controller)
	end)

	local function snapshot(edit)
		local profile = Template.new(0)
		if edit then
			edit(profile)
		end
		return Schema.toPublic(profile)
	end

	t.it("keeps the latest snapshot and announces it", function()
		local seen = 0
		Controller.Changed:Connect(function()
			seen += 1
		end)
		expect(Controller.get()).toBeNil()
		expect(Controller.getSetting("speedUnit")).toBe("mph") -- schema default before data
		env.receive(
			"ProfileSync",
			snapshot(function(p)
				p.credits = 1234
			end)
		)
		expect(Controller.get().credits).toBe(1234)
		expect(seen).toBe(1)
	end)

	t.it("applies a setting at once, coalesces a burst into one patch and rejects bad values", function()
		env.receive("ProfileSync", snapshot())
		local changed = {}
		Controller.SettingChanged:Connect(function(key, value)
			table.insert(changed, key .. "=" .. tostring(value))
		end)
		for step = 1, 30 do
			Controller.setSetting("engineVolume", step / 30)
		end
		expect(Controller.setSetting("speedUnit", "furlongs")).toBe(false)
		expect(Controller.setSetting("nope", 1)).toBe(false)
		expect(Controller.setSetting("radarThreshold", 999)).toBe(true) -- clamped like the server
		expect(Controller.getSetting("engineVolume")).toBe(1)
		expect(Controller.getSetting("radarThreshold")).toBe(60)
		expect(#env.fired("UpdateSettings")).toBe(0)
		env.advance(0.1, 6)
		local fired = env.fired("UpdateSettings")
		expect(#fired).toBe(1)
		expect(fired[1].args[1]).toEqual({ engineVolume = 1, radarThreshold = 60 })
		expect(#changed).toBe(31)
	end)

	t.it("keeps an unconfirmed change over a stale snapshot, then lets the server win", function()
		env.receive("ProfileSync", snapshot())
		Controller.setSetting("cameraMode", "hood")
		env.advance(0.1, 6) -- sent
		env.receive("ProfileSync", snapshot()) -- crossed in flight: still "chase"
		expect(Controller.getSetting("cameraMode")).toBe("hood")
		env.receive(
			"ProfileSync",
			snapshot(function(p)
				p.settings.cameraMode = "hood"
			end)
		)
		expect(Controller.getSetting("cameraMode")).toBe("hood")
		-- a change the server refused is reverted once the grace period ends
		Controller.setSetting("cameraMode", "cockpit")
		env.advance(0.1, 6)
		env.advance(1, 3)
		env.receive(
			"ProfileSync",
			snapshot(function(p)
				p.settings.cameraMode = "hood"
			end)
		)
		expect(Controller.getSetting("cameraMode")).toBe("hood")
	end)

	local function device(touch: boolean, mouse: boolean)
		local input = env.game:GetService("UserInputService")
		input.TouchEnabled = touch
		input.MouseEnabled = mouse
	end

	t.it("starts phones on low graphics, computers and touch laptops on normal", function()
		device(true, false)
		expect(Controller.getSetting("graphicsLow")).toBe(true) -- before the first snapshot too
		env.receive("ProfileSync", snapshot())
		expect(Controller.getSetting("graphicsLow")).toBe(true)
		device(true, true)
		expect(Controller.getSetting("graphicsLow")).toBe(false)
		device(false, true)
		expect(Controller.getSetting("graphicsLow")).toBe(false)
	end)

	t.it("lets a phone player turn low graphics off, and saves the choice", function()
		device(true, false)
		env.receive("ProfileSync", snapshot())
		local changed = {}
		Controller.SettingChanged:Connect(function(key, value)
			table.insert(changed, key .. "=" .. tostring(value))
		end)
		expect(Controller.setSetting("graphicsLow", false)).toBe(true)
		expect(Controller.getSetting("graphicsLow")).toBe(false)
		expect(changed).toEqual({ "graphicsLow=false" })
		env.advance(0.1, 6)
		local fired = env.fired("UpdateSettings")
		expect(#fired).toBe(1)
		expect(fired[1].args[1]).toEqual({ graphicsLow = false, graphicsChosen = true })
		-- the next session: the server's profile carries the choice
		env.receive(
			"ProfileSync",
			snapshot(function(p)
				p.settings.graphicsChosen = true
			end)
		)
		expect(Controller.getSetting("graphicsLow")).toBe(false)
	end)

	t.it("keeps a computer player's saved low graphics", function()
		device(false, true)
		env.receive(
			"ProfileSync",
			snapshot(function(p)
				p.settings.graphicsLow = true -- saved before `graphicsChosen` existed
			end)
		)
		expect(Controller.getSetting("graphicsLow")).toBe(true)
	end)
end
