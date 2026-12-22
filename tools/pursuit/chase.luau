--[[
	How hard is a suspect to catch? Runs whole pursuits (tests/sim/Chase) for
	officers of different skill in different cars and prints the averages.

		tools/check.sh build && lune run tools/pursuit/chase.luau [runs] [skill|all] [difficulty|0] [plain|<style>]
]]

local process = require("@lune/process")
local Env = require("../../tests/harness/Env")
require("../../tests/harness/ext/world").install(Env)
local Chase = require("../../tests/sim/Chase")

local runs = tonumber(process.args[1]) or 12
local onlySkill, onlyDifficulty = process.args[2], tonumber(process.args[3])
if onlySkill == "all" then
	onlySkill = nil
end
if onlyDifficulty == 0 then
	onlyDifficulty = nil
end
local mode = process.args[4] -- "plain": a suspect without evasive moves
local env = Env.new({ side = "server" })

-- the car an officer owns by the time dispatch hands out that difficulty
local CARS = { "sentinel", "patrolman", "warden", "stratos", "vantor" }

print("| D | Car | Officer | caught % | escaped % | caught after s (p20 / median / p80) | in contact % | bumps | traffic hits | moves (beaten) | slips | exits (missed) | lost sight |")
print("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
for difficulty = 1, 5 do
	for _, skill in { "beginner", "average", "good", "expert" } do
		if (onlySkill and onlySkill ~= skill) or (onlyDifficulty and onlyDifficulty ~= difficulty) then
			continue
		end
		local caught, escaped = 0, 0
		local times = {}
		local pressure, contacts, traffic = 0, 0, 0
		local moves, beaten, slips, exits, missed, losses = 0, 0, 0, 0, 0, 0
		for seed = 1, runs do
			local result = Chase.new(env, {
				seed = seed,
				difficulty = difficulty,
				car = CARS[difficulty],
				skill = skill,
				tactics = mode ~= "plain",
				style = if mode ~= "plain" then mode else nil,
			}):run()
			if result.outcome == "arrested" then
				caught += 1
				table.insert(times, result.time)
			elseif result.outcome == "escaped" then
				escaped += 1
			end
			pressure += result.pressure
			contacts += result.contacts
			traffic += result.traffic
			moves += result.moves
			beaten += result.beaten
			slips += result.slips
			exits += result.exits
			missed += result.missed
			losses += result.losses
		end
		table.sort(times)
		local function at(share: number): number
			return if #times == 0 then 0 else times[math.clamp(math.ceil(share * #times), 1, #times)]
		end
		print(
			string.format(
				"| %d | %s | %s | %d | %d | %.0f / %.0f / %.0f | %d | %.1f | %.1f | %.1f (%.1f) | %.1f | %.1f (%.1f) | %.1f |",
				difficulty,
				CARS[difficulty],
				skill,
				100 * caught / runs,
				100 * escaped / runs,
				at(0.2),
				at(0.5),
				at(0.8),
				100 * pressure / runs,
				contacts / runs,
				traffic / runs,
				moves / runs,
				beaten / runs,
				slips / runs,
				exits / runs,
				missed / runs,
				losses / runs
			)
		)
	end
end
