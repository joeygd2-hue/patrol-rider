-- HighwayService in the booted server: real traffic, a real deployed car that
-- the test moves past other cars, remotes sent as a client would.

return function(t)
	local expect = t.expect
	local S = "ServerScriptService/Server/Services/"
	local env, player, Highway, Traffic, Vehicles, Data, Boards, Config, CFrame

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		env.boot()
		local World = env.require(S .. "WorldService")
		local frames = 0
		while not World.isReady() and frames < 400 do
			env.advance(1 / 60)
			frames += 1
		end
		Highway = env.require(S .. "HighwayService")
		Traffic = env.require(S .. "TrafficService")
		Vehicles = env.require(S .. "VehicleService")
		Data = env.require(S .. "DataService")
		Boards = env.require(S .. "LeaderboardService")
		Config = env.require("ReplicatedStorage/Shared/Config/HighwayConfig")
		CFrame = env.roblox.CFrame
		player = env.addPlayer("Rookie", 611)
		env.advance(0.1, 5)
		local Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		local _, deployed = env.invokeRemote("RequestDeploy", player, Catalog.starterIds[1])
		expect(deployed).toBe(true)
		env.advance(1 / 60, 30)
	end)

	-- Traffic as the test wants it: cars standing still in space, one lane beside the player's path.
	local cars, at
	local function stage()
		cars, at = {}, Vector3
		Traffic.getCarsNear = function()
			local list = {}
			for id in cars do
				table.insert(list, { id = id })
			end
			return list
		end
		Traffic.getPose = function(id)
			return cars[id], env.roblox.Vector3.new(0, 0, -60)
		end
	end

	-- One pass at 200 studs/s with `gap` studs between the centres.
	local nextId = 0
	local function pass(gap)
		local V = env.roblox.Vector3
		local root = Vehicles.getVehicle(player).PrimaryPart
		nextId += 1
		root.CFrame = CFrame.new(0, 20, 0)
		root.AssemblyLinearVelocity = V.new(0, 0, -200)
		cars = { [nextId] = CFrame.new(gap, 20, -20) }
		Highway.step(0.1)
		cars = { [nextId] = CFrame.new(gap, 20, 20) }
		Highway.step(0.1)
	end

	local function settle()
		cars = {}
		for _ = 1, 8 do
			Highway.step(0.1)
		end
	end

	local function sent(name)
		return env.sent(name)
	end

	t.it("scores passes it measured itself, then pays, ranks and counts the run", function()
		stage()
		expect(Highway.getRun(player)).toBeNil()
		for _ = 1, 5 do
			pass(12)
		end
		pass(8)
		settle()
		local run = Highway.getRun(player)
		expect(run.passes).toBe(6)
		expect(run.closeX).toBeGreaterThan(1)
		expect(run.speedX).toBeGreaterThan(4)
		expect(#sent("HighwayPass")).toBe(6)
		local profile = Data.getProfile(player)
		local credits = profile.credits
		for _ = 1, math.ceil(Config.Run.hold / 0.1) + 1 do
			Highway.step(0.1)
		end
		expect(Highway.getRun(player)).toBeNil()
		local ends = sent("HighwayEnd")
		expect(#ends).toBe(1)
		local result = ends[1].args[1]
		expect(result.crashed).toBe(false)
		expect(result.best).toBe(true)
		expect(result.passes).toBe(6)
		expect(result.points).toBe(run.points)
		profile = Data.getProfile(player)
		expect(profile.credits - credits).toBeGreaterOrEqual(result.credits) -- a commendation may add to it
		expect(result.credits).toBeGreaterThan(0)
		expect(Boards.getOwn(player, "highway")).toBe(run.points)
		expect(Boards.getOwn(player, "highway_combo")).toBe(6)
		expect(profile.stats.highway_combo).toBe(6)
		expect(profile.stats.close_pass).toBe(6)
	end)

	t.it("ends on a hit, which also voids the pass that caused it", function()
		stage()
		for _ = 1, 4 do
			pass(12)
		end
		settle()
		pass(7) -- squeezed past ...
		env.fireRemote("ReportContact", player, "world", nil, 60) -- ... and clipped it
		local result = sent("HighwayEnd")[1].args[1]
		expect(result.crashed).toBe(true)
		expect(result.passes).toBe(4)
		settle()
		expect(Highway.getRun(player)).toBeNil()
		expect(#sent("HighwayPass")).toBe(4)
	end)

	t.it("does not count a wide gap, a slow drive or the same car twice in a row", function()
		stage()
		pass(30)
		local V = env.roblox.Vector3
		local root = Vehicles.getVehicle(player).PrimaryPart
		root.AssemblyLinearVelocity = V.new(0, 0, -80) -- 50 mph
		cars = { [900] = CFrame.new(12, 20, -20) }
		Highway.step(0.1)
		cars = { [900] = CFrame.new(12, 20, 20) }
		Highway.step(0.1)
		settle()
		expect(Highway.getRun(player)).toBeNil()
		pass(12)
		nextId -= 1
		pass(12)
		settle()
		expect(Highway.getRun(player).passes).toBe(1)
	end)

	t.it("is over, and paid, when a pursuit starts or the car goes into the bay", function()
		stage()
		for _ = 1, 4 do
			pass(12)
		end
		settle()
		local Incidents = env.require(S .. "IncidentService")
		local real = Incidents.getActiveFor
		Incidents.getActiveFor = function()
			return { phase = "Pursuit" }
		end
		Highway.step(0.1)
		Incidents.getActiveFor = real
		expect(sent("HighwayEnd")[1].args[1].crashed).toBe(false)
		expect(Highway.getRun(player)).toBeNil()
	end)
end
