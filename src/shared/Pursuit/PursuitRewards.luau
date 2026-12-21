--!strict
--[[
	PursuitRewards — who gets what when an incident ends. Helper of
	PursuitLogic; pure.

	Credit is by contribution with a floor: the officer who contributed most
	receives the whole payout, everyone else who took part receives between
	Credit.floor and 100% of it. Nothing is divided, so helping never costs
	the officer who was there first, and a late assist still pays.

	The summary is a list of lines that add up exactly to the totals:
		base · level · clean bonus · precision · speed · conduct (contact
		penalty) · assist share · squad bonus
	EconomyService applies account-level bonuses (rank, conduct, passes) on
	top when it grants the totals.
]]

local Types = require(script.Parent.Parent.Types)
local PursuitTypes = require(script.Parent.PursuitTypes)

type State = PursuitTypes.State
type Officer = PursuitTypes.Officer

export type Pay = { credits: number, xp: number }

export type Context = {
	title: string, -- incident title, e.g. "Speeding"
	arrest: Pay, -- base arrest payout at difficulty 1, in Economy units (IncidentView.rewardContext)
	warning: Pay?, -- traffic stop concluded with a warning
	citation: Pay?,
	squadMates: number?, -- squadmates on the same incident (bonus hook)
}

local PursuitRewards = {}

local function round(value: number): number
	return math.floor(value + 0.5)
end

-- The officer with the highest contribution among those attached, if any.
function PursuitRewards.primary(state: State): number?
	local best: Officer? = nil
	for _, officerId in state.order do
		local officer = state.officers[officerId]
		if officer.attached and (best == nil or officer.contribution > best.contribution) then
			best = officer
		end
	end
	return if best then best.id else nil
end

-- Share of the full payout an officer receives: 1 for the top contributor,
-- Credit.floor..1 for everyone else who contributed, 0 for bystanders.
function PursuitRewards.share(state: State, officerId: number): number
	local officer = state.officers[officerId]
	if not officer or not officer.attached or officer.contribution <= 0 then
		return 0
	end
	local top = 0
	for _, other in state.officers do
		if other.attached then
			top = math.max(top, other.contribution)
		end
	end
	if top <= 0 then
		return 0
	end
	local floor = state.config.Credit.floor
	return floor + (1 - floor) * math.clamp(officer.contribution / top, 0, 1)
end

-- Base arrest payout for this incident at its difficulty (before bonuses).
function PursuitRewards.basePay(state: State, context: Context): Pay
	local reward = state.config.Reward
	local scale = reward.difficultyScale[state.difficulty] or 1
	local xpScale = if reward.xpScale then reward.xpScale[state.difficulty] or scale else scale
	return { credits = round(context.arrest.credits * scale), xp = round(context.arrest.xp * xpScale) }
end

local function grade(state: State, officer: Officer): string
	local par = state.config.Reward.parSeconds[state.difficulty] or 120
	if officer.contacts >= 3 then
		return "C"
	elseif officer.cleanScore >= 0.999 and state.pursuitTime <= par then
		return "S"
	elseif officer.cleanScore >= 0.66 and state.pursuitTime <= par * 1.5 then
		return "A"
	end
	return "B"
end

local function finish(
	title: string,
	result: "resolved" | "escaped" | "expired" | "cancelled",
	lines: { Types.RewardLine },
	letter: string?
): Types.RewardSummary
	local credits, xp = 0, 0
	for _, line in lines do
		credits += line.credits
		xp += line.xp
	end
	return {
		title = title,
		result = result,
		lines = lines,
		totalCredits = credits,
		totalXp = xp,
		rankBefore = 0, -- filled in by EconomyService
		rankAfter = 0,
		grade = letter,
	}
end

local function arrestSummary(state: State, officer: Officer, context: Context): Types.RewardSummary
	local reward = state.config.Reward
	local base = PursuitRewards.basePay(state, context)
	local lines: { Types.RewardLine } = {}
	local function add(label: string, factor: number)
		local credits, xp = round(base.credits * factor), round(base.xp * factor)
		if credits ~= 0 or xp ~= 0 then
			table.insert(lines, { label = label, credits = credits, xp = xp })
		end
	end

	table.insert(lines, { label = "Arrest: " .. context.title, credits = base.credits, xp = base.xp })
	if state.peakLevel > 1 then
		add(string.format("Pursuit level %d", state.peakLevel), reward.levelBonus * (state.peakLevel - 1))
	end
	if officer.cleanScore > 0 then
		add("Clean pursuit", reward.cleanBonus * officer.cleanScore)
	end
	if officer.multiplier > 1 then
		add(string.format("Precision x%.2f", officer.multiplier), officer.multiplier - 1)
	end
	local par = reward.parSeconds[state.difficulty] or 120
	local quick = math.clamp((2 * par - state.pursuitTime) / par, 0, 1)
	if quick > 0 then
		add("Quick stop", reward.speedBonus * quick)
	end
	if officer.contacts > 0 then
		add("Contact penalty", -math.min(reward.contactPenaltyCap, reward.contactPenalty * officer.contacts))
	end

	local subtotal = finish("", "resolved", lines, nil)
	local share = PursuitRewards.share(state, officer.id)
	local credits, xp = subtotal.totalCredits, subtotal.totalXp
	if share < 1 then
		local cutCredits, cutXp = -round(credits * (1 - share)), -round(xp * (1 - share))
		table.insert(lines, {
			label = string.format("Assist share %d%%", round(share * 100)),
			credits = cutCredits,
			xp = cutXp,
		})
		credits += cutCredits
		xp += cutXp
	end
	local mates = math.max(0, context.squadMates or 0)
	if mates > 0 and share > 0 then
		local bonus = math.min(state.config.Credit.squadCap, state.config.Credit.squadPerMate * mates)
		table.insert(lines, {
			label = string.format("Squad bonus +%d%%", round(bonus * 100)),
			credits = round(credits * bonus),
			xp = round(xp * bonus),
		})
	end
	return finish("Suspect in custody", "resolved", lines, if share > 0 then grade(state, officer) else nil)
end

-- End-of-incident breakdown for one officer. The lines always add up to
-- the totals and the totals are never negative.
function PursuitRewards.summary(state: State, officerId: number, context: Context): Types.RewardSummary
	local officer = state.officers[officerId]
	local outcome = state.outcome
	if not officer then
		return finish(context.title, "cancelled", {}, nil)
	end

	if outcome == "arrested" then
		return arrestSummary(state, officer, context)
	elseif outcome == "warning" or outcome == "citation" then
		-- A citation pays more; a warning builds Conduct faster (ProgressService).
		local warning = context.warning or { credits = 0, xp = 0 }
		local lines: { Types.RewardLine } = {
			{ label = "Traffic stop: " .. context.title, credits = warning.credits, xp = warning.xp },
		}
		if outcome == "citation" then
			local citation = context.citation or warning
			table.insert(lines, {
				label = "Citation issued",
				credits = math.max(0, citation.credits - warning.credits),
				xp = math.max(0, citation.xp - warning.xp),
			})
		else
			table.insert(lines, { label = "Warning issued", credits = 0, xp = 0 })
		end
		return finish("Traffic stop complete", "resolved", lines, nil)
	elseif outcome == "escaped" then
		local base = PursuitRewards.basePay(state, context)
		local taken = 1 - state.resolve / state.config.Resolve.max
		local effort = if officer.contribution > 0 then round(base.xp * state.config.Reward.escapeXp * taken) else 0
		return finish("Suspect escaped", "escaped", {
			{ label = "Suspect lost: " .. context.title, credits = 0, xp = 0 },
			{ label = "Pursuit effort", credits = 0, xp = effort },
		}, nil)
	elseif outcome == "abandoned" then
		return finish("Stop abandoned", "expired", {
			{ label = "Driver left: " .. context.title, credits = 0, xp = 0 },
		}, nil)
	end
	return finish("Call cancelled", "cancelled", {
		{ label = context.title, credits = 0, xp = 0 },
	}, nil)
end

return PursuitRewards
