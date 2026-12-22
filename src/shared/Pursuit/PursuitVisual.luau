--!strict
--[[
	PursuitVisual — visual contact with a fleeing suspect. Helper of
	PursuitLogic; pure.

		solid   somebody has eyes on the suspect (a ground unit with line of
		        sight in range, the air unit, or an active tracker dart)
		grace   nobody does; the marker flashes for Visual.graceSeconds
		search  last-known marker and a growing search ring; Resolve
		        regenerates; ESCAPED when the search timer runs out

	Air unit (L3+): keeps visual for Assets.air.holdSeconds without a ground
	unit. If the suspect is lost anyway, the search lasts
	searchSeconds * searchFactor and ends with the air unit re-acquiring the
	suspect instead of an escape — once per loss; ground visual re-arms it.
	A suspect under cover (tunnel) cannot be held or re-acquired from the air.
]]

local PursuitTypes = require(script.Parent.PursuitTypes)

type State = PursuitTypes.State
type Event = PursuitTypes.Event
type Suspect = PursuitTypes.Suspect

local PursuitVisual = {}

-- Advances the visual state. Returns true when the suspect has escaped.
function PursuitVisual.step(
	state: State,
	dt: number,
	suspect: Suspect,
	groundVisual: boolean,
	events: { Event }
): boolean
	local visual = state.config.Visual
	local air = state.config.Assets.air
	local assets = state.assets

	if state.dartLeft > 0 then
		state.dartLeft = math.max(0, state.dartLeft - dt)
	end
	local tracked = groundVisual or state.dartLeft > 0

	local airVisual = false
	if assets.air then
		if tracked then
			assets.airHold = air.holdSeconds
			assets.airReacquired = false
			assets.airHolding = false
		elseif state.visual ~= "search" and assets.airHold > 0 and not suspect.covered then
			airVisual = true
			assets.airHold = math.max(0, assets.airHold - dt)
			if not assets.airHolding then
				assets.airHolding = true
				table.insert(events, { kind = "asset", asset = "air_hold" })
			end
		else
			assets.airHolding = false
		end
	end

	if state.visual == "solid" then
		if tracked or airVisual then
			state.lastKnown = suspect.position
		else
			state.visual = "grace"
			state.graceLeft = visual.graceSeconds
			table.insert(events, { kind = "visual_grace" })
		end
	elseif state.visual == "grace" then
		if tracked or airVisual then
			state.visual = "solid"
			state.lastKnown = suspect.position
			-- value 0: the marker never left, nothing to announce
			table.insert(events, { kind = "visual_regained", value = 0 })
		else
			state.graceLeft -= dt
			if state.graceLeft <= 0 then
				state.visual = "search"
				state.searchElapsed = 0
				state.visualLosses += 1
				state.airSearch = assets.air and not assets.airReacquired
				state.searchLeft = visual.searchSeconds * (if state.airSearch then air.searchFactor else 1)
				table.insert(events, { kind = "visual_lost", position = state.lastKnown })
			end
		end
	else
		if tracked then
			state.visual = "solid"
			state.airSearch = false
			state.lastKnown = suspect.position
			table.insert(events, { kind = "visual_regained", value = 1 })
		else
			state.searchElapsed += dt
			state.searchLeft -= dt
			if state.searchLeft <= 0 then
				if not state.airSearch then
					return true
				end
				state.airSearch = false
				if suspect.covered then
					-- nothing to see from above: the rest of the search runs out
					state.searchLeft = visual.searchSeconds * (1 - air.searchFactor)
				else
					assets.airReacquired = true
					assets.airHold = air.holdSeconds
					assets.airHolding = true
					state.visual = "solid"
					state.lastKnown = suspect.position
					table.insert(events, { kind = "asset", asset = "air_reacquire" })
					table.insert(events, { kind = "visual_regained", value = 1 })
				end
			end
		end
	end
	return false
end

-- Radius of the search ring around the last known position, studs.
function PursuitVisual.searchRadius(state: State): number
	local visual = state.config.Visual
	return math.min(visual.ringMax, visual.ringBase + visual.ringGrowth * state.searchElapsed)
end

-- Seconds until ESCAPED if nothing changes; nil while somebody has visual
-- or while the air unit is about to re-acquire.
function PursuitVisual.escapeTimer(state: State): number?
	local visual = state.config.Visual
	if state.visual == "grace" then
		if state.assets.air and not state.assets.airReacquired then
			return nil
		end
		return math.max(0, state.graceLeft) + visual.searchSeconds
	elseif state.visual == "search" then
		if state.airSearch then
			return nil
		end
		return math.max(0, state.searchLeft)
	end
	return nil
end

-- What the air unit is doing, for the HUD; nil when there is none.
function PursuitVisual.airStatus(state: State): string?
	local assets = state.assets
	if assets.air then
		if state.visual == "search" then
			return if state.airSearch then "searching" else nil
		elseif assets.airHolding then
			return "holding"
		end
		return "overhead"
	elseif assets.airAt then
		return "enroute"
	end
	return nil
end

return PursuitVisual
