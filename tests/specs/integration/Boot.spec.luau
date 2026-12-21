-- End-to-end boot of the real entry scripts on both sides.

return function(t)
	local expect = t.expect

	t.describe("server boot", function()
		t.it("boots every service without errors and creates the remotes", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			env.advance(1 / 60, 30)
			expect(env.errors()).toEqual({})
			for _, line in env.warnings() do
				expect(line).never.toContain("failed")
			end
			expect(env.find("ReplicatedStorage/Remotes"):FindFirstChild("ClientReady")).toBeTruthy()
			expect(env.workspace:FindFirstChild("World")).toBeTruthy()
			expect(env.workspace:FindFirstChild("Vehicles")).toBeTruthy()
		end)

		t.it("gives a joining player a profile and syncs it after ClientReady", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			local player = env.addPlayer("Rookie", 501)
			env.fireRemote("ClientReady", player)
			env.advance(0.1, 5)
			local sync = env.lastSent("ProfileSync", player)
			expect(sync).toBeTruthy()
			local profile = sync.args[1]
			expect(profile.credits).toBeGreaterThan(0)
			expect(profile.rank).toBeGreaterOrEqual(1)
			expect(profile.vehicles[profile.activeVehicle]).toBeTruthy()
			expect(profile.settings.transmission).toBe("auto")
		end)

		t.it("deploys an owned vehicle that satisfies the vehicle model contract", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			local player = env.addPlayer("Rookie", 502)
			env.advance(0.1, 2)
			local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local vehicleId = VehicleCatalog.starterIds[1]

			local ok, deployed, errorCode = env.invokeRemote("RequestDeploy", player, vehicleId)
			expect(ok).toBe(true)
			expect(errorCode).toBeNil()
			expect(deployed).toBe(true)

			local folder = env.workspace:FindFirstChild(GameConfig.Folders.Vehicles)
			local model = folder:GetChildren()[1]
			expect(model).toBeTruthy()
			expect(model.ClassName).toBe("Model")
			local root = model.PrimaryPart
			expect(root.Name).toBe(GameConfig.VehicleParts.Root)
			expect(model:FindFirstChild(GameConfig.VehicleParts.Seat).ClassName).toBe("VehicleSeat")
			local wheels = model:FindFirstChild(GameConfig.VehicleParts.Wheels)
			for _, name in { "FL", "FR", "RL", "RR" } do
				expect(wheels:FindFirstChild(name)).toBeTruthy()
			end
			expect(model:FindFirstChild(GameConfig.VehicleParts.Lightbar)).toBeTruthy()
			expect(model:FindFirstChild(GameConfig.VehicleParts.Lamps)).toBeTruthy()
			expect(model:GetAttribute(GameConfig.VehicleAttributes.OwnerUserId)).toBe(502)
			expect(model:GetAttribute(GameConfig.VehicleAttributes.VehicleId)).toBe(vehicleId)
			expect(model:HasTag(GameConfig.Tags.PlayerVehicle)).toBe(true)
			expect(root:GetNetworkOwner()).toBe(player)

			-- only the chassis collides and carries mass
			for _, descendant in model:GetDescendants() do
				if descendant:IsA("BasePart") and descendant ~= root then
					expect(descendant.CanCollide).toBe(false)
					expect(descendant.Massless).toBe(true)
				end
			end
		end)

		t.it("rejects unknown or unowned vehicles and cleans up on leave", function()
			local env = t.newEnv({ side = "server" })
			env.boot()
			local player = env.addPlayer("Rookie", 503)
			env.advance(0.1, 2)
			local VehicleCatalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
			local GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
			local ok, deployed, errorCode = env.invokeRemote("RequestDeploy", player, "no_such_car")
			expect(ok).toBe(true)
			expect(deployed).toBe(false)
			expect(errorCode).toBeTruthy()

			env.invokeRemote("RequestDeploy", player, VehicleCatalog.starterIds[1])
			local folder = env.workspace:FindFirstChild(GameConfig.Folders.Vehicles)
			expect(#folder:GetChildren()).toBe(1)
			env.removePlayer(player)
			env.advance(0.1, 2)
			expect(#folder:GetChildren()).toBe(0)
		end)
	end)

	t.describe("client boot", function()
		t.it("boots every controller without errors and reports ready", function()
			local env = t.newEnv({ side = "client" })
			-- the server would have created the remotes before the client runs
			local Net = env.require("ReplicatedStorage/Shared/Core/Net")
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
			expect(Net).toBeTruthy()

			env.boot()
			env.advance(1 / 60, 30)
			expect(env.errors()).toEqual({})
			for _, line in env.warnings() do
				expect(line).never.toContain("failed")
			end
			expect(#env.fired("ClientReady")).toBe(1)
		end)
	end)
end
