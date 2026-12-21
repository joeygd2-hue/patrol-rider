--!strict
--[[
	AchievementLogic — decides which commendations (Config/Achievements) a
	player has earned. Pure: it looks at a small view of the profile and never
	mutates anything; ProgressService records the unlock and pays the reward.
]]

local Achievements = require(script.Parent.Parent.Config.Achievements)

export type View = {
	stats: { [string]: number },
	rank: number,
	conduct: number,
	streak: number,
	tutorialCompleted: boolean,
}

local AchievementLogic = {}

-- Current value and goal of an achievement for a progress bar.
function AchievementLogic.progress(def: Achievements.AchievementDef, view: View): (number, number)
	if def.kind == "stat" then
		return math.min(view.stats[def.stat or ""] or 0, def.goal), def.goal
	elseif def.kind == "rank" then
		return math.min(view.rank, def.goal), def.goal
	elseif def.kind == "conduct" then
		return math.min(view.conduct, def.goal), def.goal
	elseif def.kind == "streak" then
		return math.min(view.streak, def.goal), def.goal
	end
	return if view.tutorialCompleted then 1 else 0, 1
end

-- Whether the achievement's condition holds right now.
function AchievementLogic.isMet(def: Achievements.AchievementDef, view: View): boolean
	if def.kind == "stat" then
		return (view.stats[def.stat or ""] or 0) >= def.goal
	elseif def.kind == "rank" then
		return view.rank >= def.goal
	elseif def.kind == "conduct" then
		return view.conduct >= def.goal and (view.stats.arrest or 0) >= (def.minArrests or 0)
	elseif def.kind == "streak" then
		return view.streak >= def.goal
	end
	return view.tutorialCompleted
end

-- Achievements whose condition holds and that are not in `unlocked` yet, in
-- config order.
function AchievementLogic.newlyUnlocked(view: View, unlocked: { [string]: number }): { Achievements.AchievementDef }
	local found: { Achievements.AchievementDef } = {}
	for _, def in Achievements.list do
		if unlocked[def.id] == nil and AchievementLogic.isMet(def, view) then
			table.insert(found, def)
		end
	end
	return found
end

return AchievementLogic
