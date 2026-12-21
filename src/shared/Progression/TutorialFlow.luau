--!strict
--[[
	TutorialFlow — the order of the guided first shift and the rule for
	advancing through it. Pure.

	The profile stores the last step the SERVER accepted
	(profile.tutorial.step, "" before the first one). A step report is accepted
	only when it names the step that directly follows the stored one, so a
	client can neither skip ahead nor replay earlier steps for rewards.

	The default list follows GAME_DESIGN §5 ("drive, lights, radar lock, stop,
	pursuit"). The tutorial's owner can install its own order with
	ProgressService.setTutorialSteps; ids must match Check.id.
]]

local TutorialFlow = {}

TutorialFlow.defaultSteps = { "drive", "lights", "radar", "stop", "pursuit", "arrest" }

export type Verdict = "advance" | "complete" | "repeat" | "out_of_order" | "unknown" | "finished"

-- 1-based position of a step id, or nil.
function TutorialFlow.indexOf(steps: { string }, step: string): number?
	return table.find(steps, step)
end

-- The step that follows `current` ("" = not started), or nil at the end.
function TutorialFlow.nextStep(steps: { string }, current: string): string?
	if current == "" then
		return steps[1]
	end
	local index = table.find(steps, current)
	if not index then
		return steps[1] -- stored step no longer exists: restart rather than soft-lock
	end
	return steps[index + 1]
end

-- What a report of `reported` means for a profile whose stored step is
-- `current` and whose tutorial is / is not already completed.
function TutorialFlow.judge(steps: { string }, current: string, completed: boolean, reported: string): Verdict
	if completed then
		return "finished"
	end
	local reportedIndex = table.find(steps, reported)
	if not reportedIndex then
		return "unknown"
	end
	local expected = TutorialFlow.nextStep(steps, current)
	if reported == expected then
		return if reportedIndex == #steps then "complete" else "advance"
	end
	local currentIndex = if current == "" then 0 else (table.find(steps, current) or 0)
	if reportedIndex <= currentIndex then
		return "repeat"
	end
	return "out_of_order"
end

return TutorialFlow
