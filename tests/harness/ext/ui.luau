-- UI and audio engine shims.
--
-- AudioTextToSpeech:LoadAsync counts its calls in the attribute TestLoads
-- and reports Success; AudioEmitter / AudioListener attenuation
-- curves are recorded as the attribute TestCurvePoints. A spec makes the next
-- AudioTextToSpeech generation fail by setting the attribute TestFail = true
-- on the instance (or on SoundService for every instance).
-- SoundService:GetMixerTime follows the virtual clock.

return {
	install = function(Env)
		Env.extend(function(ctx)
			local roblox = ctx.roblox
			local state = ctx.state

			local function bump(instance: any, attribute: string)
				pcall(function()
					instance:SetAttribute(attribute, (instance:GetAttribute(attribute) or 0) + 1)
				end)
			end

			-- Play / Stop / Pause are already shimmed (as no-ops) by the core
			-- harness and Lune cannot re-register them; the audio controllers keep
			-- their own record of what is playing, which the specs read.
			ctx.defineMethods("AudioTextToSpeech", {
				Unload = function() end,
				LoadAsync = function(instance: any): any
					bump(instance, "TestLoads")
					local soundService = state.game:GetService("SoundService")
					if instance:GetAttribute("TestFail") == true or soundService:GetAttribute("TestFail") == true then
						return roblox.Enum.AssetFetchStatus.Failure
					end
					return roblox.Enum.AssetFetchStatus.Success
				end,
			})

			local function curve(instance: any, points: { [number]: number })
				if type(points) ~= "table" then
					error("SetDistanceAttenuation expects a table", 2)
				end
				local count = 0
				for distance, volume in points do
					if type(distance) ~= "number" or type(volume) ~= "number" then
						error("attenuation curve keys and values must be numbers", 2)
					end
					count += 1
				end
				if count > 400 then
					error("attenuation curve has more than 400 points", 2)
				end
				instance:SetAttribute("TestCurvePoints", count)
			end
			for _, className in { "AudioEmitter", "AudioListener" } do
				ctx.defineMethods(className, {
					SetDistanceAttenuation = curve,
					SetAngleAttenuation = function() end,
				})
			end

			ctx.defineMethods("SoundService", {
				GetMixerTime = function(): number
					return state.clock
				end,
			})
		end)
	end,
}
