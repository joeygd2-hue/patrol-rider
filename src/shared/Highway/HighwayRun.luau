--!strict
--[[
	HighwayRun — one player's highway run: points, the three factors shown on
	the HUD (speed, closeness, combo) and how a run ends. Pure; the server
	feeds it (Services/HighwayService), specs drive it directly.

		local run = HighwayRun.new()
		HighwayRun.step(run, dt, speed)            -> "banked" | nil
		HighwayRun.pass(run, gap, speed, code3)    -> points of this pass
		HighwayRun.crash(run)                      -> true when a run was on
		HighwayRun.view(run, speed, code3)         what the HUD shows
		HighwayRun.pay(points, crashed)            -> credits, xp
		HighwayRun.reset(run)
]]

local HighwayConfig = require(script.Parent.Parent.Config.HighwayConfig)
local Units = require(script.Parent.Parent.Core.Units)

export type Run = {
	points: number,
	passes: number,
	close: number, -- closeness factor, fades to 1
	since: number, -- seconds since the last pass
	slow: number, -- seconds below the slow limit
}

export type View = {
	points: number,
	passes: number,
	speedX: number,
	closeX: number,
	comboX: number,
	total: number,
	hold: number, -- 1 right after a pass .. 0 when the run ends
}

local HighwayRun = {}

function HighwayRun.new(): Run
	return { points = 0, passes = 0, close = 1, since = 0, slow = 0 }
end

function HighwayRun.reset(run: Run)
	run.points, run.passes, run.close, run.since, run.slow = 0, 0, 1, 0, 0
end

function HighwayRun.active(run: Run): boolean
	return run.passes > 0
end

function HighwayRun.speedFactor(speed: number): number
	local S = HighwayConfig.Speed
	return math.clamp(1 + (Units.toMph(speed) - S.from) / S.per, 1, S.max)
end

-- Closeness factor of a single pass from the sideways gap (centre to centre).
function HighwayRun.gapFactor(gap: number): number
	local C = HighwayConfig.Close
	local near = math.clamp((C.gapFar - gap) / (C.gapFar - C.gapNear), 0, 1)
	return 1 + (C.max - 1) * near
end

function HighwayRun.comboFactor(passes: number): number
	local C = HighwayConfig.Combo
	return math.min(1 + passes * C.perPass, C.max)
end

function HighwayRun.step(run: Run, dt: number, speed: number): "banked" | nil
	if run.passes == 0 then
		return nil
	end
	local R = HighwayConfig.Run
	run.since += dt
	run.close = math.max(1, run.close - HighwayConfig.Close.fade * dt)
	run.slow = if speed < R.slowSpeed then run.slow + dt else 0
	if run.since >= R.hold or run.slow >= R.slowSeconds then
		return "banked"
	end
	return nil
end

function HighwayRun.pass(run: Run, gap: number, speed: number, code3: boolean): number
	local C = HighwayConfig.Close
	run.passes += 1
	run.since = 0
	run.close += (HighwayRun.gapFactor(gap) - run.close) * C.pull
	local points = math.floor(HighwayConfig.PASS_POINTS * HighwayRun.view(run, speed, code3).total + 0.5)
	run.points += points
	return points
end

function HighwayRun.crash(run: Run): boolean
	return run.passes > 0
end

function HighwayRun.view(run: Run, speed: number, code3: boolean): View
	local speedX = HighwayRun.speedFactor(speed)
	local comboX = HighwayRun.comboFactor(run.passes)
	return {
		points = run.points,
		passes = run.passes,
		speedX = speedX,
		closeX = run.close,
		comboX = comboX,
		total = speedX * run.close * comboX * (if code3 then HighwayConfig.CODE3 else 1),
		hold = math.clamp(1 - run.since / HighwayConfig.Run.hold, 0, 1),
	}
end

function HighwayRun.pay(points: number, crashed: boolean): (number, number)
	local P = HighwayConfig.Pay
	local root = math.sqrt(math.max(points, 0)) * (if crashed then P.crashShare else 1)
	return math.min(math.floor(root * P.creditRoot), P.maxCredits), math.min(math.floor(root * P.xpRoot), P.maxXp)
end

return HighwayRun
