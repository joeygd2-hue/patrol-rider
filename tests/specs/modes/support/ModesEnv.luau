--[[
	ModesEnv — shared fixture for the mode specs (a Lune module, loaded with
	`t.load("specs/modes/support/ModesEnv")` at the top of a spec).

		local world = ModesEnv.boot(t)              -- real server boot, world built
		local player = world.officer("Rookie", 501, 2)  -- deployed starter, lights at stage 2
		world.setRank(player, 9)
		world.place(player, cframe, velocity)       -- officer car pose (no physics offline)
		local state, bests = world.lastState(player)

	Everything is the shipped server code; officer cars are placed by the
	test because the harness has no physics.
]]

local ModesEnv = {}

local SERVICES = "ServerScriptService/Server/Services/"
local SHARED = "ReplicatedStorage/Shared/"

function ModesEnv.boot(t: any): any
	local expect = t.expect
	local env = t.newEnv({ side = "server" })
	env.boot()
	local world: any = { env = env }
	function world.service(name: string): any
		return env.require(SERVICES .. name)
	end
	function world.shared(path: string): any
		return env.require(SHARED .. path)
	end
	local WorldService = world.service("WorldService")
	local frames = 0
	while not WorldService.isReady() and frames < 400 do
		env.advance(1 / 60)
		frames += 1
	end
	local VehicleService = world.service("VehicleService")
	local DataService = world.service("DataService")
	local VehicleCatalog = world.shared("Config/VehicleCatalog")
	local Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
	world.Vector3 = Vector3
	world.CFrame = CFrame

	-- A player with a deployed starter car (lights at `stage` when given).
	function world.officer(name: string, userId: number, stage: number?): any
		local player = env.addPlayer(name, userId)
		env.advance(0.1, 1)
		local _, deployed = env.invokeRemote("RequestDeploy", player, VehicleCatalog.starterIds[1])
		expect(deployed).toBe(true)
		local root = VehicleService.getVehicle(player).PrimaryPart
		root.AssemblyLinearVelocity = Vector3.zero
		if stage then
			env.fireRemote("SetEmergency", player, stage, "wail")
		end
		return player
	end

	-- A player that joined but has not deployed.
	function world.walker(name: string, userId: number): any
		local player = env.addPlayer(name, userId)
		env.advance(0.1, 1)
		return player
	end

	function world.setRank(player: any, rank: number)
		local RankMath = world.shared("Progression/RankMath")
		DataService.update(player, function(profile: any)
			profile.xp = RankMath.xpForRank(rank)
		end)
	end

	function world.root(player: any): any
		local model = VehicleService.getVehicle(player)
		return model and model.PrimaryPart
	end

	-- Places the officer's car (pose, velocity).
	function world.place(player: any, cframe: any, velocity: any?)
		local root = world.root(player)
		root.CFrame = cframe
		root.AssemblyLinearVelocity = velocity or Vector3.zero
	end

	function world.lights(player: any, stage: number)
		env.fireRemote("SetEmergency", player, stage, "wail")
	end

	-- The last ActivityState sent to the player: state (or nil), bests.
	function world.lastState(player: any): (any, any)
		local sent = env.lastSent("ActivityState", player)
		if not sent then
			return nil, nil
		end
		return sent.args[1], sent.args[2]
	end

	-- StartActivity as the client sends it (waits out the remote's rate limit first).
	function world.start(player: any, modeId: string, variantId: string?): (boolean, string?)
		env.advance(0.5, 5)
		local _, ok, code = env.invokeRemote("StartActivity", player, modeId, variantId)
		return ok, code
	end

	return world
end

return ModesEnv
