-- TuningService and VehicleStyle on the server: purchase, fit, earned stage
-- 4, style kits, live attributes on the deployed car, underglow off duty.

return function(t)
	local expect = t.expect
	local env, player, Data, Vehicles, Tuning, Catalog

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		env.require("ReplicatedStorage/Shared/Config/GameConfig").Debug.AutoDeploy = false
		env.boot()
		local SERVICES = "ServerScriptService/Server/Services/"
		Data = env.require(SERVICES .. "DataService")
		Vehicles = env.require(SERVICES .. "VehicleService")
		Tuning = env.require("ReplicatedStorage/Shared/Config/Tuning")
		Catalog = env.require("ReplicatedStorage/Shared/Config/VehicleCatalog")
		player = env.addPlayer("Rookie", 502)
		env.advance(0.1, 5)
	end)

	local function call(name, ...)
		env.advance(1, 2)
		local results = table.pack(env.invokeRemote(name, player, ...))
		expect(results[1]).toBe(true)
		return table.unpack(results, 2, results.n)
	end
	local function edit(change)
		Data.update(player, change)
	end
	local function car()
		return Data.getProfile(player).vehicles.sentinel
	end

	t.it("sells a stage at its tier price, fits it and charges once", function()
		edit(function(p)
			p.credits = 10_000
		end)
		local price = Tuning.price("engine", 2, Catalog.get("sentinel").tier)
		expect((call("PurchaseTuning", "sentinel", "engine", 2))).toBe(true)
		expect(Data.getProfile(player).credits).toBe(10_000 - price)
		expect(car().parts.engine).toBe(2)
		expect(car().tuning.engine).toBe(2)
		-- a stage includes the ones below it
		expect(select(2, call("PurchaseTuning", "sentinel", "engine", 1))).toBe("owned")
		expect(select(2, call("PurchaseTuning", "sentinel", "nitro", 1))).toBe("unknown_part")
		expect(select(2, call("PurchaseTuning", "apex", "engine", 1))).toBe("not_owned")
		edit(function(p)
			p.credits = 10
		end)
		expect(select(2, call("PurchaseTuning", "sentinel", "engine", 3))).toBe("insufficient_funds")
		expect(car().parts.engine).toBe(2)
	end)

	t.it("rejects malformed stages before they reach the service", function()
		env.advance(1, 2)
		expect((env.invokeRemote("PurchaseTuning", player, "sentinel", "engine", 1.5))).toBe(false)
		expect((env.invokeRemote("PurchaseTuning", player, "sentinel", "engine", 5))).toBe(false)
		expect((env.invokeRemote("SetTuning", player, "sentinel", { engine = 0 / 0 }))).toBe(false)
	end)

	t.it("gives stage 4 for free once the car has the miles, otherwise for credits", function()
		edit(function(p)
			p.credits = 0
			p.vehicles.sentinel.odometer = Tuning.EARN_MILES.tires * 1609.344 / 0.28 + 1
		end)
		expect((call("PurchaseTuning", "sentinel", "tires", 4))).toBe(true)
		expect(car().parts.tires).toBe(4)
		expect(select(2, call("PurchaseTuning", "sentinel", "tires", 3))).toBe("owned")
		expect(select(2, call("PurchaseTuning", "sentinel", "turbo", 4))).toBe("insufficient_funds")
	end)

	t.it("fits only owned stages", function()
		edit(function(p)
			p.vehicles.sentinel.parts = { engine = 2, brakes = 1 }
		end)
		expect((call("SetTuning", "sentinel", { engine = 4, brakes = 1, turbo = 3 }))).toBe(true)
		expect(car().tuning).toEqual({ engine = 2, brakes = 1 })
		expect((call("SetTuning", "sentinel", {}))).toBe(true)
		expect(car().tuning).toEqual({})
		expect(car().parts.engine).toBe(2)
	end)

	t.it("writes Tune_ attributes on deploy and updates the deployed car at once", function()
		edit(function(p)
			p.credits = 100_000
			p.vehicles.sentinel.parts = { exhaust = 3 }
			p.vehicles.sentinel.tuning = { exhaust = 3 }
		end)
		expect((Vehicles.deploy(player, "sentinel", nil))).toBe(true)
		local model = Vehicles.getVehicle(player)
		expect(Tuning.read(model)).toEqual({ exhaust = 3 })
		expect(model:GetAttribute("Tune_engine")).toBe(0)
		call("PurchaseTuning", "sentinel", "engine", 1)
		expect(model:GetAttribute("Tune_engine")).toBe(1)
		expect(Vehicles.getVehicle(player)).toBe(model) -- same car, not redeployed
	end)

	t.it("keeps style values only for owned kits and shows them on the car", function()
		edit(function(p)
			p.xp = 1e6
			p.credits = 100_000
		end)
		expect((Vehicles.deploy(player, "sentinel", nil))).toBe(true)
		local model = Vehicles.getVehicle(player)
		call("SetStyle", "sentinel", { paint = "FF8800", unit = "417" })
		expect(car().style).toEqual({ unit = "417" })
		expect((call("PurchaseItem", "kit_mixer"))).toBe(true)
		expect(Data.getProfile(player).items.kit_mixer).toBe(true)
		call("SetStyle", "sentinel", { paint = "ff8800", unit = "417", caliper = "red" })
		expect(car().style).toEqual({ paint = "FF8800", unit = "417" })
		local hood
		for _, part in model:GetDescendants() do
			if part:GetAttribute("Skin") == "paint" and part:GetAttribute("Panel") == "hood" then
				hood = part
			end
		end
		expect(hood.Color:ToHex()).toBe("ff8800")
		-- a new deploy carries the style too: other clients dress their mesh
		-- cars from the attribute, once `Dressed` counts
		expect((Vehicles.deploy(player, "sentinel", nil))).toBe(true)
		local again = Vehicles.getVehicle(player)
		expect(again ~= model).toBe(true)
		local Style = env.require("ReplicatedStorage/Shared/Config/VehicleStyle")
		expect(Style.decode(again:GetAttribute("Style"))).toEqual({ paint = "FF8800", unit = "417" })
		expect(again:GetAttribute("Dressed")).toBe(1)
	end)

	t.it("lights the underglow off duty only", function()
		edit(function(p)
			p.items.kit_underglow = true
			p.vehicles.sentinel.style = { underglow = "cyan" }
		end)
		Vehicles.deploy(player, "sentinel", nil)
		local glow = Vehicles.getVehicle(player):FindFirstChild("Glow", true)
		expect(glow.Enabled).toBe(false)
		env.advance(0.1, 8)
		expect(glow.Enabled).toBe(true)
		env.fireRemote("SetEmergency", player, 2, "off")
		env.advance(0.1, 8)
		expect(glow.Enabled).toBe(false)
		env.fireRemote("SetEmergency", player, 0, "off")
		env.advance(0.1, 8)
		expect(glow.Enabled).toBe(true)
	end)
end
