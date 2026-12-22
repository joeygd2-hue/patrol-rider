-- DispatchComposer + DispatchLexicon: grammar, length, personalities,
-- variation and safety of every radio line.

return function(t)
	local expect = t.expect
	local env, DispatchComposer, DispatchLexicon, Incidents, CallSign, Rng, Units

	t.beforeEach(function()
		env = t.newEnv({ side = "server" })
		DispatchComposer = env.require("ReplicatedStorage/Shared/Dispatch/DispatchComposer")
		DispatchLexicon = env.require("ReplicatedStorage/Shared/Config/DispatchLexicon")
		Incidents = env.require("ReplicatedStorage/Shared/Config/Incidents")
		CallSign = env.require("ReplicatedStorage/Shared/Dispatch/CallSign")
		Rng = env.require("ReplicatedStorage/Shared/Core/Rng")
		Units = env.require("ReplicatedStorage/Shared/Core/Units")
	end)

	local VOICES = { "delta", "kilo", "sierra" }

	local function info(kind: string, extra: any): any
		local data = {
			kind = kind,
			incidentId = 12,
			callsign = "4-Henry-21",
			color = "blue",
			class = "coupe",
			plate = "MC0412",
			road = "Ring Road",
			cross = "Test Avenue",
			district = "Test Grounds",
			heading = "northbound",
			speed = Units.fromMph(112),
			level = 3,
			other = "7-King-40",
		}
		-- `false` removes a field
		for key, value in extra or {} do
			data[key] = if value == false then nil else value
		end
		return data
	end

	-- Position of the first of `candidates` found in `text` (plain search).
	local function firstOf(text: string, candidates: { string }): number?
		local best: number? = nil
		for _, candidate in candidates do
			local at = string.find(text, candidate, 1, true)
			if at and (best == nil or at < best) then
				best = at
			end
		end
		return best
	end

	-- Renders every message form for one incident type and one voice.
	local function everyForm(composer: any, voice: string, data: any): { any }
		local lines = { composer:call(voice, data) }
		for _, mode in { "unit", "all", "near" } do
			local addressed = table.clone(data)
			addressed.addressee = mode
			table.insert(lines, composer:call(voice, addressed))
		end
		for _, kind in DispatchComposer.updateKinds do
			if kind == "level" then
				for level = 2, 5 do
					local leveled = table.clone(data)
					leveled.level = level
					table.insert(lines, composer:update(voice, kind, leveled))
				end
			else
				table.insert(lines, composer:update(voice, kind, data))
			end
		end
		for _, outcome in DispatchComposer.stopOutcomes do
			table.insert(lines, composer:stopOutcome(voice, outcome, data))
		end
		for _, result in DispatchComposer.clearResults do
			table.insert(lines, composer:clear(voice, result, data))
		end
		table.insert(lines, composer:decline(voice, data))
		for _, kind in DispatchComposer.ackKinds do
			table.insert(lines, composer:ack(kind, data))
		end
		for _, status in DispatchComposer.statuses do
			table.insert(lines, composer:status(data.callsign, status))
		end
		return lines
	end

	t.describe("lexicon", function()
		t.it("has three or more personalities and a valid default", function()
			expect(#DispatchLexicon.voices).toBeGreaterOrEqual(3)
			expect(DispatchLexicon.isVoice(DispatchLexicon.defaultVoice)).toBe(true)
			expect(DispatchLexicon.resolveVoice("kilo")).toBe("kilo")
			expect(DispatchLexicon.resolveVoice("nobody")).toBe("delta")
			expect(DispatchLexicon.resolveVoice(nil)).toBe("delta")
			-- the profile's default dispatcher setting must be a real voice
			local ProfileTemplate = env.require("ReplicatedStorage/Shared/Progression/ProfileTemplate")
			expect(DispatchLexicon.isVoice(ProfileTemplate.defaultSettings().dispatcher)).toBe(true)
			for _, voice in DispatchLexicon.voices do
				expect(voice.ttsVoice).toBeType("string") -- AudioTextToSpeech.VoiceId is a string
				expect(voice.speed).toBeBetween(0.5, 2)
			end
		end)

		t.it("every pool is non-empty, short and names no real agency", function()
			local banned = { "LAPD", "NYPD", "FBI", "CHP", "LSPD", "Sheriff", "Trooper Smith", "Interpol" }
			local count = 0
			for key, pool in DispatchLexicon.phrases do
				expect(#pool.all).toBeGreaterThan(0)
				for voice, variants in pool do
					expect(voice == "all" or DispatchLexicon.isVoice(voice)).toBe(true)
					expect(#variants).toBeGreaterThan(0)
					for _, text in variants do
						count += 1
						expect(#text).toBeLessOrEqual(72)
						for _, word in banned do
							expect(string.find(text, word, 1, true)).toBeNil()
						end
						if string.sub(key, 1, 5) ~= "tone." then
							expect(#text).toBeGreaterThan(0)
						end
					end
				end
			end
			expect(count).toBeGreaterThan(300)
			print(
				string.format("[measure] dispatch lexicon: %d phrases across %d voices", count, #DispatchLexicon.voices)
			)
		end)

		t.it("covers every incident type and every dispatch template id", function()
			for _, def in Incidents.all() do
				for _, voice in VOICES do
					expect(DispatchLexicon.variants(voice, "incident." .. def.id)).toBeTruthy()
					expect(DispatchLexicon.variants(voice, "opener." .. def.dispatch.opener)).toBeTruthy()
					expect(DispatchLexicon.variants(voice, "response." .. def.dispatch.response)).toBeTruthy()
					expect(DispatchLexicon.variants(voice, "tone." .. def.dispatch.tone)).toBeTruthy()
					if def.dispatch.caution then
						expect(DispatchLexicon.variants(voice, "caution." .. def.dispatch.caution)).toBeTruthy()
					end
				end
			end
			expect(DispatchLexicon.variants("delta", "no.such.key")).toBeNil()
		end)

		t.it("the call-carrying segments have at least two variants in every voice", function()
			for key in DispatchLexicon.phrases do
				local family = string.match(key, "^(%a+)%.")
				if family == "opener" or family == "incident" or family == "response" or family == "clear" then
					for _, voice in VOICES do
						expect(#DispatchLexicon.variants(voice, key)).toBeGreaterOrEqual(2)
					end
				end
			end
		end)
	end)

	t.describe("call grammar", function()
		t.it("orders addressee, opener + incident, vehicle, location, speed band, response", function()
			for _, voice in VOICES do
				local composer = DispatchComposer.new(Rng.new(3))
				local line = composer:call(voice, info("speeding"))
				local text = line.text
				local positions = {
					firstOf(text, { "4-Henry-21" }),
					firstOf(text, DispatchLexicon.variants(voice, "opener.radar")),
					firstOf(text, DispatchLexicon.variants(voice, "incident.speeding")),
					firstOf(text, { "blue coupe" }),
					firstOf(text, { "northbound on Ring Road near Test Avenue" }),
					firstOf(text, DispatchLexicon.variants(voice, "speed.over_100")),
					firstOf(text, DispatchLexicon.variants(voice, "response.intercept")),
				}
				expect(#positions).toBe(7)
				expect(positions[1]).toBe(1)
				for index = 2, #positions do
					expect(positions[index]).toBeTruthy()
					expect(positions[index]).toBeGreaterThan(positions[index - 1])
				end
				expect(line.speaker).toBe("dispatch")
				expect(line.voice).toBe(voice)
				expect(line.incidentId).toBe(12)
				expect(line.priority).toBe(1)
				expect(line.tone).toBeNil()
			end
		end)

		t.it("lists segment ids in the same order as the subtitle", function()
			local composer = DispatchComposer.new(Rng.new(3))
			local line = composer:call("delta", info("speeding"))
			local families = {}
			for _, segment in line.segments do
				local family = string.match(segment, "^(%a+)[%.:]")
				if families[#families] ~= family then
					table.insert(families, family)
				end
			end
			expect(families).toEqual({
				"tone",
				"num",
				"unit",
				"num",
				"opener",
				"incident",
				"color",
				"class",
				"dir",
				"conn",
				"street",
				"conn",
				"street",
				"district",
				"speed",
				"response",
			})
			expect(line.segments[1]).toBe("tone.routine.1")
			expect(line.segments[2]).toBe("num.4")
			expect(line.segments[3]).toBe("unit.henry")
			expect(line.segments[4]).toBe("num.2")
			expect(line.segments[5]).toBe("num.1")
			expect(table.find(line.segments, "street:Ring Road")).toBeTruthy()
			expect(table.find(line.segments, "district:Test Grounds")).toBeTruthy()
			-- every lexicon segment id resolves to the text that was used
			for _, segment in line.segments do
				local key, index = string.match(segment, "^(.+)%.(%d+)$")
				if key and DispatchLexicon.phrases[key] then
					local variant = DispatchLexicon.variants("delta", key)[tonumber(index)]
					expect(variant).toBeTruthy()
					expect(string.find(line.text, variant, 1, true)).toBeTruthy()
				end
			end
		end)

		t.it("addresses a unit, everyone, or the units near a district", function()
			local composer = DispatchComposer.new(Rng.new(8))
			local unit = composer:call("delta", info("speeding", { addressee = "unit" }))
			expect(string.sub(unit.text, 1, 11)).toBe("4-Henry-21,")
			local all = composer:call("delta", info("speeding", { addressee = "all" }))
			expect(firstOf(all.text, DispatchLexicon.variants("delta", "addr.all"))).toBe(1)
			local near = composer:call("delta", info("speeding", { addressee = "near" }))
			expect(firstOf(near.text, DispatchLexicon.variants("delta", "addr.near"))).toBe(1)
			expect(string.find(near.text, " Test Grounds,", 1, true)).toBeTruthy()
			-- the district is not repeated in the location
			local _, mentions = string.gsub(near.text, "Test Grounds", "")
			expect(mentions).toBe(1)
			-- defaults come from the incident's template
			expect(
				firstOf(
					composer:call("delta", info("wrong_way", { addressee = false })).text,
					DispatchLexicon.variants("delta", "addr.all")
				)
			).toBe(1)
			-- without a call sign a unit call falls back to everyone
			local anonymous = composer:call("delta", info("speeding", { callsign = false }))
			expect(firstOf(anonymous.text, DispatchLexicon.variants("delta", "addr.all"))).toBe(1)
		end)

		t.it("speaks speeds as bands, never as numbers", function()
			local bands = {
				{ 70, nil },
				{ 85, "speed.over_80" },
				{ 105, "speed.over_100" },
				{ 131, "speed.over_120" },
				{ 190, "speed.over_150" },
			}
			for _, entry in bands do
				expect(DispatchComposer.speedBand(Units.fromMph(entry[1]))).toBe(entry[2])
			end
			expect(DispatchComposer.speedBand(nil)).toBeNil()
			for _, voice in VOICES do
				local composer = DispatchComposer.new(Rng.new(1))
				local line = composer:call(voice, info("speeding", { speed = Units.fromMph(131) }))
				expect(firstOf(line.text, DispatchLexicon.variants(voice, "speed.over_120"))).toBeTruthy()
				-- the only digits are the call sign's
				local rest = string.gsub(line.text, "4%-Henry%-21", "")
				expect(string.find(rest, "%d")).toBeNil()
				local slow = composer:call(voice, info("speeding", { speed = Units.fromMph(60) }))
				for _, band in { "speed.over_80", "speed.over_100", "speed.over_120", "speed.over_150" } do
					expect(firstOf(slow.text, DispatchLexicon.variants(voice, band))).toBeNil()
				end
			end
		end)

		t.it("reads the plate out for plate-hit incidents only", function()
			local composer = DispatchComposer.new(Rng.new(1))
			local bolo = composer:call("delta", info("bolo"))
			expect(string.find(bolo.text, "plate MC0412", 1, true)).toBeTruthy()
			expect(table.find(bolo.segments, "char.M")).toBeTruthy()
			expect(table.find(bolo.segments, "num.0")).toBeTruthy()
			local speeding = composer:call("delta", info("speeding"))
			expect(string.find(speeding.text, "MC0412", 1, true)).toBeNil()
		end)

		t.it("raises priority and plays the alert tone for urgent calls", function()
			local composer = DispatchComposer.new(Rng.new(1))
			local routine = composer:call("delta", info("speeding"))
			expect(routine.priority).toBe(1)
			expect(routine.tone).toBeNil()
			local urgent = composer:call("delta", info("hit_and_run"))
			expect(urgent.priority).toBe(2)
			expect(urgent.tone).toBe("alert")
			local emergency = composer:call("delta", info("wrong_way"))
			expect(emergency.priority).toBe(3)
			expect(emergency.tone).toBe("alert")
			expect(emergency.segments[1]).toBe("tone.emergency.1")
			expect(firstOf(emergency.text, DispatchLexicon.variants("delta", "caution.general"))).toBeTruthy()
		end)

		t.it("describes a location straight from RoadGraph:describe", function()
			local RoadGraph = env.require("ReplicatedStorage/Shared/World/RoadGraph")
			local FixturePlans = env.require("ReplicatedStorage/Shared/World/FixturePlans")
			local graph = RoadGraph.new(FixturePlans.ring())
			local where = graph:describe(env.roblox.Vector3.new(100, 0, -400)) -- north side, heading east
			local composer = DispatchComposer.new(Rng.new(1))
			local line = composer:call(
				"delta",
				info("reckless", {
					road = where.road,
					cross = where.cross,
					district = where.district,
					heading = where.heading,
				})
			)
			expect(where.heading).toBe("eastbound")
			expect(string.find(line.text, "eastbound on Ring Road", 1, true)).toBeTruthy()
			print("[sample] " .. line.text)
		end)
	end)

	t.describe("forms", function()
		t.it("every incident type renders every form in every voice without missing keys", function()
			local rendered = 0
			for _, voice in VOICES do
				local composer = DispatchComposer.new(Rng.new(21))
				for _, def in Incidents.all() do
					for _, line in everyForm(composer, voice, info(def.id)) do
						rendered += 1
						expect(#line.text).toBeGreaterThan(3)
						expect(#line.text).toBeLessOrEqual(280)
						expect(string.find(line.text, "  ", 1, true)).toBeNil()
						expect(string.find(line.text, ",,", 1, true)).toBeNil()
						expect(string.find(line.text, " ,", 1, true)).toBeNil()
						expect(string.find(line.text, "..", 1, true)).toBeNil()
						expect(string.match(line.text, "^[%u%d]")).toBeTruthy()
						expect(string.match(line.text, "[%.%u]$")).toBeTruthy()
						expect(#line.segments).toBeGreaterThan(0)
						expect(line.priority).toBeBetween(1, 3)
						expect(line.id).toBe(0)
					end
				end
				expect(composer.missing).toEqual({})
			end
			print(
				string.format("[measure] rendered %d radio lines (10 incident types x 3 voices x every form)", rendered)
			)
		end)

		t.it("no line is longer than 280 characters even with the longest names", function()
			local long = {
				road = "Meridian Riverside Memorial Expressway Extension North",
				cross = "Old Harbour Industrial Access Boulevard East Connector",
				district = "Greater Meridian Commercial Waterfront Redevelopment",
				plate = "ABCD1234XYZ",
				color = "silver",
				class = "sports car",
				speed = Units.fromMph(160),
			}
			local longest = 0
			local cut = 0
			for seed = 1, 12 do
				for _, voice in VOICES do
					local composer = DispatchComposer.new(Rng.new(seed))
					for _, def in Incidents.all() do
						for _, line in everyForm(composer, voice, info(def.id, long)) do
							longest = math.max(longest, #line.text)
							expect(#line.text).toBeLessOrEqual(DispatchComposer.maxLength)
						end
					end
					cut += composer.truncated
				end
			end
			-- detail was dropped where needed; no sentence had to be cut short
			expect(cut).toBe(0)
			expect(DispatchComposer.maxLength).toBe(280)
			print(string.format("[measure] longest radio line with 36-character map names: %d characters", longest))
		end)

		t.it("updates name the direction of travel and the speed band", function()
			local composer = DispatchComposer.new(Rng.new(4))
			local line = composer:update("delta", "direction", info("speeding", { heading = "westbound" }))
			expect(string.sub(line.text, 1, 11)).toBe("4-Henry-21,")
			expect(firstOf(line.text, DispatchLexicon.variants("delta", "update.direction"))).toBeTruthy()
			expect(string.find(line.text, "westbound on Ring Road", 1, true)).toBeTruthy()
			expect(string.find(line.text, "over one hundred", 1, true)).toBeTruthy()
			expect(line.priority).toBe(2)

			local lost = composer:update("delta", "visual_lost", info("speeding"))
			expect(lost.priority).toBe(3)
			expect(lost.tone).toBe("alert")
			expect(firstOf(lost.text, DispatchLexicon.variants("delta", "update.visual_lost"))).toBeTruthy()
			expect(firstOf(lost.text, DispatchLexicon.variants("delta", "update.search"))).toBeTruthy()

			for level = 2, 5 do
				local leveled = composer:update("delta", "level", info("speeding", { level = level }))
				expect(firstOf(leveled.text, DispatchLexicon.variants("delta", "update.level" .. level))).toBeTruthy()
			end
			local roadblock = composer:update("delta", "roadblock_set", info("speeding"))
			expect(string.find(roadblock.text, "on Ring Road near Test Avenue", 1, true)).toBeTruthy()
			local attach = composer:update("delta", "attach", info("speeding"))
			expect(string.find(attach.text, "7-King-40", 1, true)).toBeTruthy()
			local started = composer:update("delta", "pursuit_start", info("speeding"))
			expect(string.find(started.text, "4-Henry-21", 1, true)).toBeTruthy()
			expect(string.find(started.text, "a blue coupe", 1, true)).toBeTruthy()
		end)

		t.it("unit acknowledgements are spoken by the unit", function()
			local composer = DispatchComposer.new(Rng.new(4))
			local line = composer:ack("enroute", info("speeding"))
			expect(line.speaker).toBe("unit")
			expect(line.tone).toBe("ack")
			expect(({ ["Copy, en route."] = true, ["Copy, responding."] = true })[line.text]).toBe(true)
			expect(line.segments[#line.segments]).toBe("tone.chirp.1")
			expect(line.incidentId).toBe(12)
		end)

		t.it("stop outcomes and Code 4 close the exchange", function()
			local composer = DispatchComposer.new(Rng.new(4))
			for _, outcome in DispatchComposer.stopOutcomes do
				local line = composer:stopOutcome("delta", outcome, info("speeding"))
				expect(string.sub(line.text, 1, 11)).toBe("4-Henry-21,")
				expect(firstOf(line.text, DispatchLexicon.variants("delta", "stop." .. outcome))).toBeTruthy()
			end
			local custody = composer:clear("delta", "custody", info("speeding"))
			expect(custody.tone).toBe("code4")
			expect(string.find(string.lower(custody.text), "code four", 1, true)).toBeTruthy()
			expect(firstOf(custody.text, DispatchLexicon.variants("delta", "addr.all"))).toBe(1)
			local lost = composer:clear("delta", "lost", info("speeding"))
			expect(string.find(string.lower(lost.text), "code four", 1, true)).toBeTruthy()
			local stop = composer:clear("delta", "stop", info("speeding"))
			expect(string.sub(stop.text, 1, 11)).toBe("4-Henry-21,")
			local declined = composer:decline("delta", info("speeding"))
			expect(firstOf(declined.text, DispatchLexicon.variants("delta", "decline.other_unit"))).toBe(1)
		end)

		t.it("status lines are machine readable", function()
			local composer = DispatchComposer.new(Rng.new(4))
			local line = composer:status("4-Henry-21", "EnRoute")
			expect(line.speaker).toBe("system")
			expect(line.segments).toEqual({ "status.EnRoute", "callsign.4-Henry-21" })
			expect(line.text).toBe("4-Henry-21 · EN ROUTE")
		end)

		t.it("records a missing lexicon key instead of failing", function()
			local composer = DispatchComposer.new(Rng.new(4))
			local line = composer:update("delta", "no_such_update", info("speeding"))
			expect(composer.missing).toEqual({ "update.no_such_update" })
			expect(line.text).toBeType("string")
			local unknown = composer:call("delta", info("made_up_incident"))
			expect(composer.missing).toContain("incident.unknown")
			expect(#unknown.text).toBeLessOrEqual(280)
		end)
	end)

	t.describe("variation", function()
		t.it("personalities phrase the same call differently", function()
			for _, def in Incidents.all() do
				local texts = {}
				for _, voice in VOICES do
					texts[voice] = DispatchComposer.new(Rng.new(5)):call(voice, info(def.id)).text
				end
				expect(texts.delta).never.toBe(texts.kilo)
				expect(texts.delta).never.toBe(texts.sierra)
				expect(texts.kilo).never.toBe(texts.sierra)
			end
			local composer = DispatchComposer.new(Rng.new(5))
			for _, voice in VOICES do
				print("[sample] " .. voice .. ": " .. composer:call(voice, info("speeding")).text)
				print("[sample] " .. voice .. ": " .. composer:clear(voice, "custody", info("speeding")).text)
			end
		end)

		t.it("never uses the same variant of a segment twice in a row", function()
			for _, voice in VOICES do
				local composer = DispatchComposer.new(Rng.new(9))
				local last: { [string]: string } = {}
				local checked = 0
				for step = 1, 300 do
					local def = Incidents.all()[1 + step % 3]
					local lines = {
						composer:call(voice, info(def.id)),
						composer:update(voice, "direction", info(def.id)),
						composer:clear(voice, "custody", info(def.id)),
						composer:ack("enroute", info(def.id)),
					}
					for _, line in lines do
						for _, segment in line.segments do
							local key, index = string.match(segment, "^(.+)%.(%d+)$")
							local pool = key and DispatchLexicon.variants(line.voice, key)
							if pool and #pool > 1 then
								local memory = line.voice .. "/" .. key
								expect(last[memory]).never.toBe(index)
								last[memory] = index
								checked += 1
							end
						end
					end
				end
				expect(checked).toBeGreaterThan(1500)
			end
		end)

		t.it("uses every variant over time", function()
			local composer = DispatchComposer.new(Rng.new(2))
			local seen = {}
			for _ = 1, 60 do
				for _, segment in composer:call("sierra", info("speeding")).segments do
					seen[segment] = true
				end
			end
			for _, key in { "opener.radar", "incident.speeding", "response.intercept" } do
				for index = 1, #DispatchLexicon.variants("sierra", key) do
					expect(seen[key .. "." .. index]).toBe(true)
				end
			end
		end)

		t.it("is deterministic for a seed", function()
			local function transcript(seed: number): string
				local composer = DispatchComposer.new(Rng.new(seed))
				local lines = {}
				for _, def in Incidents.all() do
					for _, line in everyForm(composer, "kilo", info(def.id)) do
						table.insert(lines, line.text .. "|" .. table.concat(line.segments, " "))
					end
				end
				return table.concat(lines, "\n")
			end
			expect(transcript(31)).toBe(transcript(31))
			expect(transcript(31)).never.toBe(transcript(32))
		end)
	end)

	t.describe("safety", function()
		t.it("call signs come from the user id, never from a name", function()
			local seen = {}
			local distinct = 0
			for userId = 1, 600 do
				local sign = CallSign.derive(userId * 7919)
				local text = CallSign.format(sign)
				expect(string.match(text, "^%d%-%u%l+%-%d%d$")).toBeTruthy()
				expect(sign.sector).toBeBetween(1, 9)
				expect(sign.beat).toBeBetween(10, 99)
				expect(table.find(DispatchLexicon.unitWords, sign.word)).toBeTruthy()
				expect(CallSign.parse(text)).toEqual(sign)
				expect(CallSign.derive(userId * 7919)).toEqual(sign)
				if not seen[text] then
					seen[text] = true
					distinct += 1
				end
			end
			expect(distinct).toBeGreaterThan(400)
			expect(CallSign.segments({ sector = 4, word = "Henry", beat = 21 })).toEqual({
				"num.4",
				"unit.henry",
				"num.2",
				"num.1",
			})
			expect(CallSign.nextBeat({ sector = 4, word = "Henry", beat = 99 }).beat).toBe(10)
			expect(CallSign.parse("xX_Sp33dy_Xx")).toBeNil()
			expect(CallSign.parse("4-Sp33dy-21")).toBeNil()
			expect(CallSign.parse("4-Nobody-21")).toBeNil()
		end)

		t.it("nothing player-entered can reach a radio line", function()
			local hostile = "xX_<b>BadWord</b>_Xx"
			local composer = DispatchComposer.new(Rng.new(6))
			local data = info("bolo", {
				callsign = hostile, -- not a call sign: ignored
				other = hostile,
				plate = "bad word!<i>", -- reduced to A-Z / 0-9
				color = hostile, -- not in the lexicon: dropped
				class = hostile, -- not in the lexicon: "vehicle"
				heading = hostile, -- not a heading: dropped
			})
			for _, voice in VOICES do
				for _, line in everyForm(composer, voice, data) do
					if line.speaker ~= "system" then
						expect(string.find(line.text, "BadWord", 1, true)).toBeNil()
						expect(string.find(line.text, "<", 1, true)).toBeNil()
						expect(string.find(line.text, "_", 1, true)).toBeNil()
						for _, segment in line.segments do
							expect(string.find(segment, "BadWord", 1, true)).toBeNil()
						end
					end
				end
			end
			local bolo = composer:call("delta", data)
			expect(string.find(bolo.text, "plate BADWORDI", 1, true)).toBeTruthy()
			expect(string.find(bolo.text, "vehicle", 1, true)).toBeTruthy()
		end)

		t.it("cleans and bounds map names", function()
			local composer = DispatchComposer.new(Rng.new(6))
			local line = composer:call(
				"delta",
				info("speeding", {
					road = "  Ring\n\tRoad  ",
					cross = string.rep("Very Long Name ", 30),
					district = "",
				})
			)
			expect(string.find(line.text, "on Ring Road near Very Long Name", 1, true)).toBeTruthy()
			expect(string.find(line.text, "\n", 1, true)).toBeNil()
			expect(#line.text).toBeLessOrEqual(280)
			-- no road at all: fall back to the district
			local offRoad = composer:call("delta", info("speeding", { road = false, cross = false }))
			expect(string.find(offRoad.text, "in Test Grounds", 1, true)).toBeTruthy()
		end)
	end)
end
