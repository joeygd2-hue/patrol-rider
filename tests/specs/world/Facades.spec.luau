-- Windows on the buildings' panels: a panel never shows as a bare glowing face.

return function(t)
	local expect = t.expect

	t.it("draws the windows until the pictures have arrived, then shows those", function()
		local env = t.newEnv({ side = "client" })
		env.addPlayer("Driver", 903)
		local CLIENT = "StarterPlayer/StarterPlayerScripts/Client/Controllers/"
		local WorldConfig = env.require("ReplicatedStorage/Shared/Config/WorldConfig")
		local AssetRegistry = env.require("ReplicatedStorage/Shared/Config/AssetRegistry")
		local arrived
		env.state.preload = function(list, callback)
			local ids = {}
			for _, image in list do
				table.insert(ids, image.Image)
			end
			arrived = function()
				for _, id in ids do
					callback(id, env.roblox.Enum.AssetFetchStatus.Success)
				end
			end
		end
		local Facades = env.require(CLIENT .. "FacadeController")
		local Vector3, CFrame = env.roblox.Vector3, env.roblox.CFrame
		local count = 12
		for index = 1, count do
			local panel = env.roblox.Instance.new("Part")
			panel.Size = Vector3.new(80, 240, 0.3)
			panel.CFrame = CFrame.new(index * 90, 130, -300)
			panel:SetAttribute("Cols", 9)
			panel:SetAttribute("Rows", 20)
			panel:SetAttribute("Seed", index)
			panel:SetAttribute("Style", if index % 2 == 0 then "office" else "flats")
			panel:SetAttribute("CatsEye", if index % 3 == 0 then "facadeCool" else "facadeWarm")
			panel.Parent = env.workspace
			panel:AddTag(WorldConfig.Facades.tag)
		end
		local night = true
		Facades.setNightSource(function()
			return night
		end)
		env.workspace.CurrentCamera.CFrame = CFrame.new(0, 10, 0)
		Facades:Start()
		local function settle()
			for _ = 1, 40 do
				Facades.update(0.1)
			end
			return Facades.getStats()
		end
		for _, at in { true, false, true } do
			night = at
			local stats = settle()
			expect(stats.full + stats.far).toBe(count)
			expect(stats.images).toBe(0)
			expect(stats.frames).toBeGreaterThan(count * 5)
		end
		arrived()
		for _, at in { true, false } do
			night = at
			local stats = settle()
			expect(stats.images).toBe(count)
			expect(stats.frames).toBe(0)
		end
		-- every style has a picture for day and night
		for _, texture in WorldConfig.Facades.textures do
			for _, suffix in { "", "_night", "_night_cool" } do
				expect(AssetRegistry.get("Images", texture.atlas .. suffix)).toBeTruthy()
			end
		end
		expect(env.errors()).toEqual({})
	end)
end
