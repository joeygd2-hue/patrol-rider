-- BayService: parking the car for the bay, putting it back outside, timed
-- test drives. The world is built, so the bay spot is the real one.

return function(t)
	local expect = t.expect
	local env, player, Data, Vehicles, Bay, BaySpot, Vector3

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		env.require("ReplicatedStorage/Shared/Config/GameConfig").Debug.AutoDeploy = false
		env.boot()
		local SERVICES = "ServerScriptService/Server/Services/"
		Data = env.require(SERVICES .. "DataService")
		Vehicles = env.require(SERVICES .. "VehicleService")
		Bay = env.require(SERVICES .. "BayService")
		BaySpot = env.require("ReplicatedStorage/Shared/Garage/BaySpot")
		Vector3 = env.roblox.Vector3
		player = env.addPlayer("Rookie", 502)
		env.advance(0.1, 5)
		player:LoadCharacter()
		env.advance(1 / 60, 120)
	end)

	t.it("parks the car under the bay and puts it back outside the door, driver seated", function()
		expect(select(2, Bay.enter(player))).toBe("no_vehicle")
		expect((Vehicles.deploy(player, "sentinel", nil))).toBe(true)
		local model = Vehicles.getVehicle(player)
		local root = model.PrimaryPart
		env.advance(1, 2)
		local delivered, ok = env.invokeRemote("EnterBay", player)
		expect(delivered).toBe(true)
		expect(ok).toBe(true)
		expect(root.Anchored).toBe(true)
		expect(Vehicles.isHeld(player)).toBe(true)
		local spot = BaySpot.get()
		expect(root.CFrame.Position.Y).toBeLessThan(spot.Position.Y - 20)
		-- held: neither recover nor the validator moves it
		local before = root.CFrame.Position
		expect(Vehicles.recover(player)).toBe(false)
		env.advance(0.1, 30)
		expect((root.CFrame.Position - before).Magnitude).toBe(0)

		env.fireRemote("LeaveBay", player)
		expect(root.Anchored).toBe(false)
		expect(Vehicles.isHeld(player)).toBe(false)
		local out = BaySpot.exit(spot)
		local flat = (root.CFrame.Position - out.Position) * Vector3.new(1, 0, 1)
		expect(flat.Magnitude).toBeLessThan(1)
		expect(root.CFrame.LookVector:Dot(spot.LookVector)).toBeLessThan(-0.99) -- nose to the avenue
		expect(root:GetNetworkOwner()).toBe(player)
		expect(player.Character:FindFirstChild("HumanoidRootPart").Anchored).toBe(false)
	end)

	t.it("the exit is clear of walls and stands on something", function()
		local spot = BaySpot.get()
		local out = BaySpot.exit(spot)
		-- no collidable world part inside the car's box at the exit
		for _, part in env.workspace:GetDescendants() do
			if part:IsA("BasePart") and part.CanCollide then
				local p = part.CFrame:PointToObjectSpace(out.Position + Vector3.new(0, 3, 0))
				local half = part.Size / 2
				local inside = math.abs(p.X) < half.X + 3 and math.abs(p.Y) < half.Y and math.abs(p.Z) < half.Z + 3
				if inside then
					error("exit blocked by " .. part:GetFullName())
				end
			end
		end
	end)

	t.it("triggers on the ring, slowly, and nowhere else", function()
		local spot = BaySpot.get()
		expect(BaySpot.triggers(spot, spot.Position + Vector3.new(3, 2, 4), 10)).toBe(true)
		expect(BaySpot.triggers(spot, spot.Position + Vector3.new(3, 2, 4), 90)).toBe(false)
		expect(BaySpot.triggers(spot, spot.Position + Vector3.new(20, 2, 0), 10)).toBe(false)
		expect(BaySpot.triggers(spot, spot.Position - Vector3.new(0, BaySpot.PARK_DEPTH, 0), 0)).toBe(false)
		expect(BaySpot.triggers(spot, BaySpot.exit(spot).Position, 0)).toBe(false)
	end)

	t.it("lends any car for a test drive, then brings the player's own car back", function()
		local credits = Data.getProfile(player).credits
		env.advance(1, 2)
		expect(select(2, Bay.testDrive(player, "apex"))).toBe("coming_soon") -- no modelled body yet
		local _, ok, seconds = env.invokeRemote("TestDrive", player, "monarch")
		expect(ok).toBe(true)
		expect(seconds).toBe(Bay.TEST_SECONDS)
		expect(Vehicles.getVehicleId(player)).toBe("monarch")
		expect(select(2, Bay.enter(player))).toBe("no_vehicle") -- a borrowed car is not customised
		expect(select(2, Bay.testDrive(player, "warden"))).toBe("cooldown")
		-- a borrowed car earns nothing on duty; other rewards still count
		local Economy = env.require("ServerScriptService/Server/Services/EconomyService")
		local summary = Economy.grant(player, { credits = 500, xp = 80, reason = "arrest" })
		expect(summary.totalCredits + summary.totalXp).toBe(0)
		expect(summary.lines[#summary.lines].label).toBe("Test drive: no pay")
		Economy.grant(player, { credits = 40, reason = "daily" })
		credits += 40
		expect(Data.getProfile(player).credits).toBe(credits)
		local Dispatch = env.require("ServerScriptService/Server/Services/DispatchService")
		expect(Dispatch.isAvailable(player)).toBe(false)
		env.advance(0.5, Bay.TEST_SECONDS * 2 + 4)
		expect(Vehicles.getVehicleId(player)).toBe("sentinel")
		expect(Data.getProfile(player).vehicles.monarch).toBeNil()
		expect(Data.getProfile(player).credits).toBe(credits)
		expect(Economy.grant(player, { credits = 500, reason = "arrest" }).totalCredits).toBeGreaterThan(0)
		expect(Dispatch.isAvailable(player)).toBe(true)
	end)
end
