-- Client RadarController: display state from traffic views, auto-lock with
-- server confirmation (and rejection), manual lock, antenna switch, plate
-- read, lock hold, initiateStop, Changed rate.

return function(t)
	local expect = t.expect
	local env, RadarController, TrafficController, VehicleController, ProfileController, Units
	local CFrame, Vector3, Instance
	local views, settings, drive

	local function setup()
		env = t.newEnv({ side = "client" })
		CFrame, Vector3, Instance = env.roblox.CFrame, env.roblox.Vector3, env.roblox.Instance
		local RemoteDefs = env.require("ReplicatedStorage/Shared/Config/RemoteDefs")
		local folder = Instance.new("Folder")
		folder.Name = "Remotes"
		for name, def in RemoteDefs.defs do
			local className = if def.kind == "Function"
				then "RemoteFunction"
				elseif def.kind == "Unreliable" then "UnreliableRemoteEvent"
				else "RemoteEvent"
			local remote = Instance.new(className)
			remote.Name = name
			remote.Parent = folder
		end
		folder.Parent = env.game:GetService("ReplicatedStorage")
		env.addPlayer("Driver", 9)
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
		local base = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
		VehicleController = env.require(base .. "VehicleController")
		ProfileController = env.require(base .. "ProfileController")
		TrafficController = env.require(base .. "TrafficController")
		RadarController = env.require(base .. "RadarController")
		views, settings = {}, { radarThreshold = 15, speedUnit = "mph" }
		ProfileController.getSetting = function(key)
			return settings[key]
		end
		TrafficController.getCars = function()
			return views
		end
		TrafficController.getCar = function(id)
			for _, view in views do
				if view.id == id then
					return view
				end
			end
			return nil
		end
		-- own car at the origin facing north (-Z) at 100 studs/s
		local model = Instance.new("Model")
		local root = Instance.new("Part")
		root.CFrame = CFrame.lookAt(Vector3.new(0, 1, 0), Vector3.new(0, 1, -10))
		root.Parent = model
		model.PrimaryPart = root
		drive = { speed = 100 }
		VehicleController.getModel = function()
			return model
		end
		VehicleController.getState = function()
			return drive
		end
		RadarController:Start()
	end

	local function view(id: number, x: number, z: number, vz: number, limit: number?, plate: string?): any
		local position = Vector3.new(x, 1, z)
		local heading = if vz <= 0 then Vector3.new(0, 1, -1000) else Vector3.new(0, 1, 1000)
		return {
			id = id,
			info = {
				id = id,
				body = 1,
				color = 1,
				plate = plate or ("P" .. id),
				personality = "normal",
				suspect = false,
			},
			cframe = CFrame.lookAt(position, position + heading),
			velocity = Vector3.new(0, 0, vz),
			speed = math.abs(vz),
			laneId = 1,
			speedLimit = limit or 100,
			flags = {},
		}
	end

	t.it("shows TARGET, FAST, patrol speed and the plate ahead", function()
		setup()
		views = { view(1, 0, -100, -95, 100, "7KM241"), view(2, 14, -350, -120, 120), view(3, 0, 150, -90) }
		env.advance(0.11, 1)
		local state = RadarController.getState()
		expect(state.patrolSpeed).toBe(100)
		expect(state.front.strongest.carId).toBe(1)
		expect(state.front.strongest.speed).toBeNear(95, 0.5)
		expect(state.front.fastest.carId).toBe(2)
		expect(state.rear.strongest.carId).toBe(3)
		expect(state.plate.plate).toBe("7KM241")
		expect(state.plate.carId).toBe(1)
		expect(state.front.locked).toBeNil() -- nobody over the threshold
	end)

	t.it("auto-locks a violator, alerts, and shows the server-confirmed speed", function()
		setup()
		local calls = {}
		env.onInvoke("RadarLock", function(carId, antenna)
			table.insert(calls, { carId, antenna })
			return true, true, 133.5, 33.5
		end)
		local alerts = {}
		RadarController.Alert:Connect(function(contact, antenna)
			table.insert(alerts, { contact.carId, antenna })
		end)
		local over = Units.fromMph(15) + 5
		views = { view(1, 0, -100, -95), view(2, 0, -300, -(100 + over)) }
		env.advance(0.11, 1)
		env.flush()
		local state = RadarController.getState()
		expect(#alerts).toBe(1)
		expect(alerts[1][1]).toBe(2)
		expect(alerts[1][2]).toBe("front")
		expect(#calls).toBe(1)
		expect(calls[1][1]).toBe(2)
		expect(state.front.locked.carId).toBe(2)
		expect(state.front.locked.speed).toBeNear(133.5, 1e-6)
		expect(state.front.lockedAt).toBeTruthy()
		-- while locked, auto-lock does not replace it
		env.advance(0.11, 5)
		expect(#alerts).toBe(1)
	end)

	t.it("clears a lock the server rejects", function()
		setup()
		env.onInvoke("RadarLock", function()
			return true, false
		end)
		views = { view(2, 0, -300, -(100 + Units.fromMph(15) + 5)) }
		env.advance(0.11, 1)
		env.flush()
		expect(RadarController.getState().front.locked).toBeNil()
	end)

	t.it("locks manually (FAST first), toggles, holds after the car leaves, and switches antennas", function()
		setup()
		env.onInvoke("RadarLock", function(_, _)
			return true, true, 96, -4
		end)
		views = { view(1, 0, -100, -90), view(2, 0, -300, -96) }
		env.advance(0.11, 1)
		RadarController.lock("front")
		env.flush()
		local state = RadarController.getState()
		expect(state.front.locked.carId).toBe(2)
		RadarController.lock("front") -- pressing again releases
		expect(state.front.locked).toBeNil()
		RadarController.lock("front")
		env.flush()
		-- the car leaves the beam (turns off the road): held, then cleared
		views = { view(1, 0, -100, -90), view(2, 300, -300, -96) }
		env.advance(0.1, 20)
		expect(state.front.locked).toBeTruthy()
		env.advance(0.1, 30)
		expect(state.front.locked).toBeNil()
		-- antenna off: no readings
		RadarController.setAntennaEnabled("rear", false)
		views = { view(3, 0, 150, -90) }
		env.advance(0.11, 2)
		expect(state.rear.strongest).toBeNil()
		expect(state.rear.enabled).toBe(false)
		RadarController.setAntennaEnabled("rear", true)
		env.advance(0.11, 2)
		expect(state.rear.strongest.carId).toBe(3)
	end)

	t.it("initiates a stop on the lock through the server", function()
		setup()
		local ok, code = RadarController.initiateStop()
		expect(ok).toBe(false)
		expect(code).toBe("no_lock")
		env.onInvoke("RadarLock", function()
			return true, true, 140, 40
		end)
		local stopped = nil
		env.onInvoke("InitiateStop", function(carId)
			stopped = carId
			return true, true, 77
		end)
		views = { view(4, 0, -200, -(100 + Units.fromMph(15) + 10)) }
		env.advance(0.11, 1)
		env.flush()
		local accepted, incident = RadarController.initiateStop()
		expect(stopped).toBe(4)
		expect(accepted).toBe(true)
		expect(incident).toBe(77)
	end)

	t.it("fires Changed at most 10 times per second", function()
		setup()
		local changes = 0
		RadarController.Changed:Connect(function()
			changes += 1
		end)
		for step = 1, 120 do
			drive.speed = 100 + step -- the display changes every frame
			views = { view(1, 0, -100 - step, -90 - step * 0.3) }
			env.advance(1 / 60, 1)
		end
		expect(changes).toBeLessOrEqual(21) -- 2 s
		expect(changes).toBeGreaterThan(5)
	end)
end
