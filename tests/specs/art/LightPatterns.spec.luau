-- LightPatterns: stage semantics, timing, reduced flashing and the pure
-- evaluation every client uses to flash in sync.

return function(t)
	local expect = t.expect
	local env, LightPatterns

	t.beforeEach(function()
		env = t.newEnv({ side = "client" })
		LightPatterns = env.require("ReplicatedStorage/Shared/Config/LightPatterns")
	end)

	local function litChannels(p)
		local lit = {}
		for _, step in p.steps do
			for channel in step.on do
				lit[channel] = true
			end
		end
		return lit
	end

	t.describe("pattern data", function()
		t.it("has several sets, each with three stages of valid steps", function()
			local n = 0
			local valid = {}
			for _, c in LightPatterns.CHANNELS do
				valid[c] = true
			end
			for id, set in LightPatterns.sets do
				n += 1
				expect(set.id).toBe(id)
				expect(#set.stages).toBe(3)
				for stage, p in set.stages do
					expect(p.period).toBeGreaterThan(0)
					local sum = 0
					for _, step in p.steps do
						expect(step.ms).toBeGreaterThan(0)
						sum += step.ms
						for channel in step.on do
							expect(
								valid[channel] and channel
									or ("bad channel " .. channel .. " in " .. id .. "/" .. stage)
							).toBe(channel)
						end
					end
					expect(sum).toBe(p.period)
				end
			end
			expect(n).toBeGreaterOrEqual(6)
		end)

		t.it("stage semantics: caution is rear-only, code 2 has no warning lights, code 3 lights everything", function()
			for id, set in LightPatterns.sets do
				local s1, s2, s3 = litChannels(set.stages[1]), litChannels(set.stages[2]), litChannels(set.stages[3])
				expect((s1.AL or s1.SL or s1.IL) and id or ("no rear caution in " .. id)).toBe(id)
				expect((s1.L1 or s1.R1 or s1.XL or s1.W) and ("roof/warning at stage 1 in " .. id) or id).toBe(id)
				expect((s2.XL or s2.XR or s2.W) and ("warning at stage 2 in " .. id) or id).toBe(id)
				for _, channel in { "L1", "L2", "R1", "R2" } do
					expect(s2[channel] and id or (channel .. " missing at stage 2 in " .. id)).toBe(id)
					expect(s3[channel] and id or (channel .. " missing at stage 3 in " .. id)).toBe(id)
				end
				expect((s3.XL and s3.XR and s3.W) and id or ("stage 3 lacks warning/takedown in " .. id)).toBe(id)
			end
		end)

		t.it("flash rates stay in a readable band", function()
			local fastest, slowest = 0, math.huge
			for _, set in LightPatterns.sets do
				for stage = 2, 3 do
					local p = set.stages[stage]
					for _, channel in { "L1", "R1" } do
						local f = LightPatterns.flashesPerSecond(p, channel)
						fastest = math.max(fastest, f)
						slowest = math.min(slowest, f)
					end
				end
			end
			print(string.format("[measure] roof flash rate across sets: %.2f .. %.2f flashes/s", slowest, fastest))
			expect(slowest).toBeGreaterOrEqual(1)
			expect(fastest).toBeLessOrEqual(12)
		end)

		t.it("reduced-flashing variants never exceed 3 flashes per second and drop wig-wag", function()
			local worst = 0
			for stage = 1, 3 do
				local p = LightPatterns.get("strobe", stage, true)
				expect(p).toBe(LightPatterns.reduced[stage])
				for _, channel in LightPatterns.CHANNELS do
					worst = math.max(worst, LightPatterns.flashesPerSecond(p, channel))
				end
				local lit = litChannels(p)
				expect(lit.HL or lit.HR).toBeFalsy()
			end
			print(string.format("[measure] reduced flashing worst channel: %.2f flashes/s", worst))
			expect(worst).toBeLessOrEqual(LightPatterns.MAX_REDUCED_FLASHES)
		end)
	end)

	t.describe("evaluation", function()
		t.it("is a deterministic function of server time and phase", function()
			local p = LightPatterns.get("wigwag", 3, false)
			local a = LightPatterns.frameAt(p, 1234.2, 0)
			local b = LightPatterns.frameAt(p, 1234.2, 0)
			expect(a).toBe(b)
			expect(a.L1).toBe(true)
			expect(LightPatterns.frameAt(p, 1234.2 + 0.18, 0).R1).toBe(true)
			-- one period later: same frame; a 180 ms phase: the other side
			expect(LightPatterns.frameAt(p, 1234.2 + p.period / 1000, 0)).toBe(a)
			expect(LightPatterns.frameAt(p, 1234.2, 180).R1).toBe(true)
			expect(LightPatterns.frameAt(nil, 5, 0).L1).toBeNil()
			expect(LightPatterns.get("standard", 0, false)).toBeNil()
			expect(LightPatterns.get("nonsense", 2, false)).toBe(LightPatterns.sets.standard.stages[2])
		end)

		t.it("maps module attributes to channels", function()
			expect(LightPatterns.channelOf("primary", "L", "L", 1)).toBe("L1")
			expect(LightPatterns.channelOf("primary", "R", "R", 3)).toBe("R2")
			expect(LightPatterns.channelOf("primary", "C", "C", 1)).toBe("C")
			expect(LightPatterns.channelOf("takedown", "W", "C", 1)).toBe("W")
			expect(LightPatterns.channelOf("warning", "L", "R", 1)).toBe("XR")
			expect(LightPatterns.channelOf("secondary", "A", "L", 1)).toBe("AL")
			expect(LightPatterns.channelOf("secondary", "R", "R", 1)).toBe("SR")
		end)

		t.it("centre modules follow either side and take its colour", function()
			local lit, left = LightPatterns.isLit({ R2 = true }, "C")
			expect(lit).toBe(true)
			expect(left).toBe(false)
			lit = LightPatterns.isLit({}, "C")
			expect(lit).toBe(false)
		end)

		t.it("colour schemes and per-vehicle phases", function()
			expect(LightPatterns.colorFor("bluewhite", "R")).toBe("white")
			expect(LightPatterns.colorFor("redblue", "W")).toBe("white")
			expect(LightPatterns.colorFor("redblue", "A")).toBe("amber")
			expect(LightPatterns.colorFor("unknown", "L")).toBe("red")
			local p1, p2 = LightPatterns.phaseFor("1001"), LightPatterns.phaseFor("1002")
			expect(p1).toBe(LightPatterns.phaseFor("1001"))
			expect(p1).never.toBe(p2)
			expect(p1).toBeBetween(0, 999)
		end)
	end)
end
