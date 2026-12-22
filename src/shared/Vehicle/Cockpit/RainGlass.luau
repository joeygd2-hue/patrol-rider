--!strict
--[[
	RainGlass — rain on the windscreen, as numbers: drops that land, grow, run
	(down when slow, up and outwards in the wind of a fast car) and are taken
	away by two wipers. Pure; Client/Cockpit/Windscreen draws it.

	The glass is a trapezoid in its own plane: x to the right and y up from the
	middle of the foot, both in studs, seen from the driver's seat.
]]

local RainGlass = {}

RainGlass.DROPS = 72 -- most drops at once
RainGlass.PER_SECOND = 46 -- landing in full rain at a standstill
RainGlass.SPEED_GAIN = 1.6 -- times more at FAST: the car drives into the rain
RainGlass.FAST = 260 -- studs/s
RainGlass.LIFE = { 1.6, 4.2 } -- seconds a drop stays when no wiper takes it
RainGlass.SIZE = { 0.035, 0.11 } -- studs across
RainGlass.REST = 4 -- degrees above the foot where the blades park
RainGlass.SWEEP = 92 -- degrees a blade travels
RainGlass.PERIOD_SLOW = 1.5 -- seconds there and back
RainGlass.PERIOD_FAST = 0.85
RainGlass.PAUSE = 2.2 -- extra seconds between strokes in light rain
RainGlass.STOP_AFTER = 4 -- seconds the wipers go on after the rain

export type Drop = { x: number, y: number, size: number, left: number, run: number, on: boolean }
export type Wiper = { x: number, y: number, length: number }
export type State = {
	height: number,
	foot: number, -- widths
	top: number,
	drops: { Drop },
	wipers: { Wiper },
	phase: number, -- 0..1 of a stroke there and back; 0 = parked
	pause: number,
	angle: number, -- degrees above the foot
	strokes: number, -- finished, for the sound
	owed: number, -- drops due to land
	dry: number, -- seconds since the last rain
	random: () -> number,
}

function RainGlass.new(height: number, foot: number, top: number, random: (() -> number)?): State
	local drops: { Drop } = {}
	for index = 1, RainGlass.DROPS do
		drops[index] = { x = 0, y = 0, size = 0.05, left = 0, run = 0, on = false }
	end
	-- both blades park to the right; the driver's reaches the pillar, the other starts at the middle
	local length = math.min(height * 0.94, foot * 0.5)
	return {
		height = height,
		foot = foot,
		top = top,
		drops = drops,
		wipers = {
			{ x = -foot * 0.36, y = 0.02, length = length },
			{ x = foot * 0.06, y = 0.02, length = length * 0.92 },
		},
		phase = 0,
		pause = 0,
		angle = RainGlass.REST,
		strokes = 0,
		owed = 0,
		dry = math.huge,
		random = random or function(): number
			return math.random()
		end,
	}
end

-- Half the width of the glass at height `y`.
function RainGlass.half(state: State, y: number): number
	return (state.foot + (state.top - state.foot) * math.clamp(y / state.height, 0, 1)) / 2
end

-- Blade angle (degrees above the foot) at stroke phase 0..1.
function RainGlass.bladeAngle(phase: number): number
	return RainGlass.REST + RainGlass.SWEEP * (0.5 - 0.5 * math.cos(phase * 2 * math.pi))
end

-- Whether a blade moving from `from` to `to` degrees passes the point.
function RainGlass.swept(wiper: Wiper, x: number, y: number, from: number, to: number): boolean
	local dx, dy = x - wiper.x, y - wiper.y
	local reach = math.sqrt(dx * dx + dy * dy)
	if reach > wiper.length or reach < 0.12 then
		return false
	end
	local angle = math.deg(math.atan2(dy, dx))
	return angle >= math.min(from, to) - 1.5 and angle <= math.max(from, to) + 1.5
end

local function land(state: State, drop: Drop)
	local random = state.random
	drop.y = random() * state.height
	drop.x = (random() * 2 - 1) * RainGlass.half(state, drop.y) * 0.97
	drop.size = RainGlass.SIZE[1] + (RainGlass.SIZE[2] - RainGlass.SIZE[1]) * random() ^ 2
	drop.left = RainGlass.LIFE[1] + (RainGlass.LIFE[2] - RainGlass.LIFE[1]) * random()
	drop.run = 0.3 + random() * 0.7
	drop.on = true
end

-- Advances by dt seconds: `rain` 0..1, `speed` of the car in studs/s.
function RainGlass.step(state: State, rain: number, speed: number, dt: number)
	local fast = math.clamp(math.abs(speed) / RainGlass.FAST, 0, 1)
	state.dry = if rain > 0.05 then 0 else state.dry + dt

	-- wipers: one stroke after another, with pauses in light rain
	local before = state.angle
	local wiping = state.dry < RainGlass.STOP_AFTER
	if state.phase > 0 or (wiping and state.pause <= 0) then
		local period = RainGlass.PERIOD_SLOW
			+ (RainGlass.PERIOD_FAST - RainGlass.PERIOD_SLOW) * math.max(fast, rain - 0.5)
		state.phase += dt / period
		if state.phase >= 1 then
			state.phase = 0
			state.strokes += 1
			state.pause = if rain < 0.5 then RainGlass.PAUSE else 0.12
		end
	else
		state.pause = math.max(0, state.pause - dt)
	end
	state.angle = RainGlass.bladeAngle(state.phase)

	state.owed = math.min(state.owed + RainGlass.PER_SECOND * rain * (1 + RainGlass.SPEED_GAIN * fast) * dt, 12)
	local moving = math.abs(state.angle - before) > 0.01
	for _, drop in state.drops do
		if not drop.on then
			if state.owed >= 1 then
				state.owed -= 1
				land(state, drop)
			end
			continue
		end
		drop.left -= dt
		-- heavier drops run first; wind wins over weight at about 90 studs/s
		local heavy = drop.size / RainGlass.SIZE[2]
		drop.y += (fast * 2.6 - 0.22) * heavy * drop.run * dt * (if fast > 0.12 then 1.4 else 1)
		drop.x += drop.x * fast * 0.5 * drop.run * dt
		if
			drop.left <= 0
			or drop.y < 0
			or drop.y > state.height
			or math.abs(drop.x) > RainGlass.half(state, drop.y)
		then
			drop.on = false
		elseif moving then
			for _, wiper in state.wipers do
				if RainGlass.swept(wiper, drop.x, drop.y, before, state.angle) then
					drop.on = false
					break
				end
			end
		end
	end
end

-- True while there is anything to draw.
function RainGlass.active(state: State): boolean
	if state.dry < RainGlass.STOP_AFTER or state.phase > 0 then
		return true
	end
	for _, drop in state.drops do
		if drop.on then
			return true
		end
	end
	return false
end

return RainGlass
