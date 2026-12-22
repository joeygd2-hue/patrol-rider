-- The sky a player picks in the settings: local to their game, sunset by default.

return function(t)
	local expect = t.expect
	local SHARED = "ReplicatedStorage/Shared/"
	local UiEnv = t.load("specs/ui/support/UiEnv")

	t.it("offers the same skies in the schema, the settings screen and the looks", function()
		local env = t.newEnv({ side = "client" })
		local SkyChoice = env.require(SHARED .. "World/SkyChoice")
		local Keys = env.require(SHARED .. "World/EnvironmentKeys")
		local spec = env.require(SHARED .. "Progression/SettingsSchema").specs.sky
		local def = env.require("StarterPlayer/StarterPlayerScripts/Client/UI/SettingsDefs").get("sky")
		expect(spec.default).toBe("sunset")
		expect(spec.values).toEqual(SkyChoice.ORDER)
		expect(def.values).toEqual(SkyChoice.ORDER)
		expect(#def.names).toBe(#SkyChoice.ORDER)
		local Environment = env.require(SHARED .. "World/Environment")
		for _, name in SkyChoice.ORDER do
			local look = Keys.LOOKS[name]
			expect(look ~= nil).toBe(name ~= "live")
			if look then
				-- complete: every value the client blends is there
				for _, field in Environment.NUMBER_FIELDS do
					expect(type(look.p[field])).toBe("number")
				end
				for _, field in Environment.COLOR_FIELDS do
					expect(look.p[field]).toBeTruthy()
				end
				expect(Environment.isNight(look.clock)).toBe(name == "night")
			end
		end
	end)

	t.it("shows the pick whatever the server's hour, but lets rain fall for everyone", function()
		local env = t.newEnv({ side = "client" })
		local SkyChoice = env.require(SHARED .. "World/SkyChoice")
		local Environment = env.require(SHARED .. "World/Environment")
		local out = Environment.newPreset()
		SkyChoice.into(out, "sunny", 2, "overcast")
		expect(out.daylight).toBe(1)
		expect(out.rain).toBe(0)
		local dry = out.brightness
		SkyChoice.into(out, "sunny", 2, "rain")
		expect(out.rain).toBe(1)
		expect(out.brightness).toBeLessThan(dry)
		SkyChoice.into(out, "live", 2, "clear")
		expect(out.daylight).toBe(0)
		expect(SkyChoice.clock("live", 2)).toBe(2)
		expect(SkyChoice.weather("sunset", "fog")).toBe("clear")
		expect(SkyChoice.weather("live", "fog")).toBe("fog")
	end)

	t.it("turns lamps, headlights and the light over at once when another sky is picked", function()
		local ui = UiEnv.new(t, { controllers = { "ProfileController", "EnvironmentController" } })
		local env = ui.env
		local Lighting = env.game:GetService("Lighting")
		ui.profile()
		local Controller, Profile = ui.controller("EnvironmentController"), ui.controller("ProfileController")
		local SkyView = env.require("StarterPlayer/StarterPlayerScripts/Client/Controllers/Environment/SkyView")
		local function run()
			for _ = 1, 4 do
				Controller.update(env.serverTime(), 0.3)
			end
		end
		run()
		expect(Lighting.ClockTime).toBeBetween(17, 18.6) -- sunset, sun still up
		expect(Controller.isNight()).toBe(false)
		local day = Controller.getLighting().brightness
		Profile.setSetting("sky", "night")
		run()
		expect(Controller.isNight()).toBe(true)
		expect(SkyView.isNight(env.serverTime())).toBe(true)
		local NIGHT = ui.module("World/EnvironmentKeys").NIGHT
		expect(Controller.getLighting().brightness).toBeNear(NIGHT.brightness, 1e-6)
		expect(NIGHT.brightness).toBeLessThan(day)
		Profile.setSetting("sky", "sunny")
		run()
		expect(Controller.getLighting().brightness).toBeGreaterThan(day)
		expect(Profile.setSetting("sky", "galaxy")).toBe(false)
		expect(env.errors()).toEqual({})
	end)
end
