-- EnvironmentController: local traffic lights, street lights, windows and weather.

return function(t)
	local expect = t.expect
	local env, Controller, WorldData, WorldConfig, GameConfig, CollectionService, Instance, Vector3, Enum

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 900)
		Controller = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/EnvironmentController")
		WorldData = env.require("ReplicatedStorage/Shared/World/WorldData")
		WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		GameConfig = env.require("ReplicatedStorage/Shared/Config/GameConfig")
		CollectionService = env.game:GetService("CollectionService")
		Instance = env.roblox.Instance
		Vector3 = env.roblox.Vector3
		Enum = env.roblox.Enum
	end)

	local function lamp(name, parent)
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored = true
		part.Size = Vector3.new(1, 1, 1)
		part.Parent = parent
		return part
	end

	local function trafficLight(signalId, group)
		local model = Instance.new("Model")
		model.Name = "TrafficLight"
		model:SetAttribute("SignalId", signalId)
		model:SetAttribute("SignalGroup", group)
		for _, name in { "Red", "Yellow", "Green" } do
			lamp(name, model)
		end
		model.Parent = env.workspace
		return model
	end

	-- tag an instance and fire the added signal the way streaming-in would
	local function tag(instance, name)
		instance:AddTag(name)
		CollectionService:GetInstanceAddedSignal(name):Fire(instance)
	end

	local function lit(model)
		local on = {}
		for _, name in { "Red", "Yellow", "Green" } do
			if model[name].Material == Enum.Material.Neon then
				table.insert(on, name)
			end
		end
		return table.concat(on, ",")
	end

	t.it("drives traffic-light lamps from the shared signal clock, including streamed-in lights", function()
		local graph = WorldData.get().graph
		local early = trafficLight(1, 1)
		tag(early, GameConfig.Tags.TrafficLight)
		Controller:Init()
		Controller:Start()
		local late = trafficLight(1, 2)
		tag(late, GameConfig.Tags.TrafficLight) -- streams in after Start
		local checked = 0
		for time = 0, 120, 0.7 do
			Controller.update(time, 0.2)
			local expected1 = graph:signalState(1, 1, time)
			local expected2 = graph:signalState(1, 2, time)
			local name = { green = "Green", yellow = "Yellow", red = "Red" }
			expect(lit(early)).toBe(name[expected1])
			expect(lit(late)).toBe(name[expected2])
			expect(lit(early) == "Green" and lit(late) == "Green").toBe(false)
			checked += 1
		end
		expect(checked).toBeGreaterThan(100)
		-- streamed out: no errors when the model disappears
		late:RemoveTag(GameConfig.Tags.TrafficLight)
		CollectionService:GetInstanceRemovedSignal(GameConfig.Tags.TrafficLight):Fire(late)
		late.Parent = nil
		Controller.update(200, 0.2)
		expect(env.errors()).toEqual({})
	end)

	t.it("switches street lights and windows at dusk and dawn", function()
		local head = lamp("LampHead", env.workspace)
		local spot = Instance.new("SpotLight")
		spot.Enabled = false
		spot.Parent = head
		tag(head, GameConfig.Tags.StreetLight)
		local band = lamp("Windows", env.workspace)
		tag(band, WorldConfig.Tags.Window)
		Controller:Init()
		Controller:Start()
		local day = WorldConfig.Time.DayLength
		local function timeFor(clock)
			return ((clock - WorldConfig.Time.StartClock) % 24) / 24 * day
		end
		Controller.update(timeFor(23), 1.1)
		expect(Controller.isNight()).toBe(true)
		expect(spot.Enabled).toBe(true)
		expect(head.Material).toBe(Enum.Material.Neon)
		expect(band.Material).toBe(Enum.Material.Neon)
		Controller.update(timeFor(12), 1.1)
		expect(Controller.isNight()).toBe(false)
		expect(spot.Enabled).toBe(false)
		expect(band.Material).toBe(Enum.Material.Glass)
		Controller.update(timeFor(20), 1.1)
		expect(spot.Enabled).toBe(true)
		local lighting = env.game:GetService("Lighting")
		expect(lighting.ClockTime).toBeNear(20, 1e-3)
	end)

	t.it("blends weather visuals and rains around the camera", function()
		local lighting = env.game:GetService("Lighting")
		local atmosphere = Instance.new("Atmosphere")
		atmosphere.Density = 0.3
		atmosphere.Parent = lighting
		Controller:Init()
		Controller:Start()
		env.workspace:SetAttribute("Weather", "rain")
		env.workspace:SetAttribute("Wetness", 0.5)
		for step = 1, 300 do
			Controller.update(step * 0.1, 0.1)
		end
		expect(atmosphere.Density).toBeGreaterThan(0.38)
		local rain = env.workspace:FindFirstChild("LocalRain")
		expect(rain).toBeTruthy()
		expect(rain.Rain.Rate).toBeGreaterThan(100)
		env.workspace:SetAttribute("Weather", "clear")
		for step = 301, 700 do
			Controller.update(step * 0.1, 0.1)
		end
		expect(rain.Rain.Rate).toBe(0)
		expect(atmosphere.Density).toBeLessThan(0.3)
		expect(env.errors()).toEqual({})
	end)
end
