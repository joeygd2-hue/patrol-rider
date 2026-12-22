--!strict
--[[
	LightPatterns — emergency-light colours, colour schemes and flash
	patterns (data only; Vehicle/Lightbar and EmergencyLightsController
	read it).

	Colour schemes map a module's `Side` to a colour name: "L" (driver side),
	"R" (passenger side), "C" (centre modules alternate between the L and R
	colours), "W" (takedown, always white) and "A" (advisor, always amber).

	Patterns are data per stage (1 Caution, 2 Code 2, 3 Code 3; research/02
	§4.4): a list of steps, each `{ ms, "channels lit" }`. Channels:
	  L1 L2 R1 R2  roof-bar modules by side and index (1 = outer)
	  C            centre module (beacon): lit with any L/R channel
	  W            takedown (forward white)
	  XL XR        warning modules (grille, mirror, push bar)
	  SL SR        secondary rear modules (rear deck)
	  AL AR        rear amber advisor segments
	  HL HR        headlamp wig-wag;  IL IR  indicator lamps (hazards)
	Evaluation is a pure function of server time plus a per-vehicle phase, so
	every client shows the same flash without replication.
]]

export type LightColor = { on: Color3, off: Color3 }
export type Scheme = { id: string, name: string, L: string, R: string }

local LightPatterns = {}

LightPatterns.colors = {
	red = { on = Color3.fromRGB(255, 30, 30), off = Color3.fromRGB(70, 10, 12) },
	blue = { on = Color3.fromRGB(40, 90, 255), off = Color3.fromRGB(10, 20, 70) },
	white = { on = Color3.fromRGB(255, 255, 255), off = Color3.fromRGB(120, 124, 132) },
	amber = { on = Color3.fromRGB(255, 160, 20), off = Color3.fromRGB(90, 52, 8) },
	green = { on = Color3.fromRGB(40, 230, 90), off = Color3.fromRGB(10, 60, 24) },
} :: { [string]: LightColor }

LightPatterns.schemes = {
	redblue = { id = "redblue", name = "Red / Blue", L = "red", R = "blue" },
	bluered = { id = "bluered", name = "Blue / Red", L = "blue", R = "red" },
	blueblue = { id = "blueblue", name = "All Blue", L = "blue", R = "blue" },
	redred = { id = "redred", name = "All Red", L = "red", R = "red" },
	bluewhite = { id = "bluewhite", name = "Blue / White", L = "blue", R = "white" },
	redwhite = { id = "redwhite", name = "Red / White", L = "red", R = "white" },
	amberwhite = { id = "amberwhite", name = "Amber / White", L = "amber", R = "white" },
	bluegreen = { id = "bluegreen", name = "Blue / Green", L = "blue", R = "green" },
} :: { [string]: Scheme }

LightPatterns.DEFAULT_SCHEME = "redblue"

-- Colour name a module shows for a side under a scheme ("C" returns the L
-- colour; the controller swaps to R on R frames). Never yields.
function LightPatterns.colorFor(schemeId: string, side: string): string
	local scheme = LightPatterns.schemes[schemeId] or LightPatterns.schemes[LightPatterns.DEFAULT_SCHEME]
	if side == "W" then
		return "white"
	elseif side == "A" then
		return "amber"
	elseif side == "R" then
		return scheme.R
	end
	return scheme.L
end

--------------------------------------------------------------------------
-- Patterns
--------------------------------------------------------------------------

export type Step = { ms: number, on: { [string]: boolean } }
export type Pattern = { steps: { Step }, period: number } -- period in ms
export type PatternSet = { id: string, name: string, stages: { Pattern } }

-- Steps from compact rows { ms, "L1 L2 XL" }.
local function pattern(rows: { { any } }): Pattern
	local steps: { Step } = {}
	local period = 0
	for _, row in rows do
		local on: { [string]: boolean } = {}
		for channel in string.gmatch(row[2] :: string, "%S+") do
			on[channel] = true
		end
		table.insert(steps, { ms = row[1] :: number, on = on })
		period += row[1] :: number
	end
	return { steps = steps, period = period }
end

-- `n` flashes of `lit` (on/off ms each), with `always` lit throughout.
local function burst(lit: string, n: number, on: number, off: number, always: string?): { { any } }
	local rows: { { any } } = {}
	local base = always or ""
	for _ = 1, n do
		table.insert(rows, { on, lit .. " " .. base })
		table.insert(rows, { off, base })
	end
	return rows
end

local function join(...: { { any } }): { { any } }
	local out: { { any } } = {}
	for _, list in { ... } do
		for _, row in list do
			table.insert(out, row)
		end
	end
	return out
end

-- Stage 1 shared by most sets: advisor/deck alternate, hazards at 1 Hz.
local CAUTION = pattern({ { 500, "AL SL IL IR" }, { 500, "AR SR" } })

LightPatterns.sets = {
	standard = {
		id = "standard",
		name = "Standard double",
		stages = {
			CAUTION,
			pattern(
				join(burst("L1 L2 SL", 2, 150, 100), { { 250, "" } }, burst("R1 R2 SR", 2, 150, 100), { { 250, "" } })
			),
			pattern(join(burst("L1 L2 XL HL", 4, 55, 45, "W"), burst("R1 R2 XR HR", 4, 55, 45, "W"))),
		},
	},
	wigwag = {
		id = "wigwag",
		name = "Wig-wag",
		stages = {
			CAUTION,
			pattern({ { 420, "L1 L2 SL" }, { 420, "R1 R2 SR" } }),
			pattern({ { 180, "L1 L2 XL HL W" }, { 180, "R1 R2 XR HR W" } }),
		},
	},
	quad = {
		id = "quad",
		name = "Quad flash",
		stages = {
			CAUTION,
			pattern(join(burst("L1 L2 SL", 3, 90, 70), { { 200, "" } }, burst("R1 R2 SR", 3, 90, 70), { { 200, "" } })),
			pattern(
				join(
					burst("L1 L2 XL HL", 4, 45, 40),
					burst("R1 R2 XR HR", 4, 45, 40),
					burst("L1 L2 R1 R2 W", 2, 45, 40)
				)
			),
		},
	},
	sweep = {
		id = "sweep",
		name = "Sweep",
		stages = {
			pattern({ { 350, "AL SL IL IR" }, { 350, "AL AR" }, { 350, "AR SR" }, { 350, "" } }),
			pattern({ { 160, "L1" }, { 160, "L2" }, { 160, "R2" }, { 160, "R1" }, { 160, "R2" }, { 160, "L2" } }),
			pattern({
				{ 80, "L1 XL HL W" },
				{ 80, "L2 XL HL W" },
				{ 80, "R2 XR HR W" },
				{ 80, "R1 XR HR W" },
				{ 80, "R2 XR HR" },
				{ 80, "L2 XL HL" },
			}),
		},
	},
	steady = {
		id = "steady",
		name = "Steady burn",
		stages = {
			pattern({ { 1000, "L2 R2 AL AR IL IR" }, { 1000, "L2 R2" } }),
			pattern({ { 400, "L1 L2 R2 SL" }, { 400, "L2 R1 R2 SR" } }),
			pattern(join(burst("L1 XL HL", 3, 60, 50, "L2 R2 W"), burst("R1 XR HR", 3, 60, 50, "L2 R2 W"))),
		},
	},
	crossfire = {
		id = "crossfire",
		name = "Crossfire",
		stages = {
			CAUTION,
			pattern(join(burst("L1 R2 SL", 2, 140, 90), burst("R1 L2 SR", 2, 140, 90))),
			pattern(join(burst("L1 R2 XL HL", 3, 50, 40, "W"), burst("R1 L2 XR HR", 3, 50, 40, "W"))),
		},
	},
	split = {
		id = "split",
		name = "Inner / outer split",
		stages = {
			CAUTION,
			pattern({ { 300, "L1 R1 SL SR" }, { 300, "L2 R2" } }),
			pattern(join(burst("L1 R1 XL XR HL", 3, 50, 45, "W"), burst("L2 R2 HR", 3, 50, 45, "W"))),
		},
	},
	strobe = {
		id = "strobe",
		name = "Pursuit strobe",
		stages = {
			CAUTION,
			pattern(join(burst("L1 L2 SL", 5, 35, 35), burst("R1 R2 SR", 5, 35, 35))),
			pattern(join(burst("L1 L2 XL HL", 6, 30, 30, "W"), burst("R1 R2 XR HR", 6, 30, 30, "W"))),
		},
	},
} :: { [string]: PatternSet }

LightPatterns.DEFAULT_SET = "standard"

-- Reduced-flashing variants (Settings.reducedFlashing): every channel turns
-- on at most 3 times per second; no headlamp wig-wag.
LightPatterns.reduced = {
	pattern({ { 600, "AL SL IL IR" }, { 600, "AR SR" } }),
	pattern({ { 500, "L1 L2 SL" }, { 500, "R1 R2 SR" } }),
	pattern({ { 350, "L1 L2 XL W" }, { 350, "R1 R2 XR W" } }),
} :: { Pattern }

LightPatterns.MAX_REDUCED_FLASHES = 3

-- The pattern for a set and stage (1..3), the reduced variant when asked;
-- nil for stage 0 or unknown stages. Never yields.
function LightPatterns.get(setId: string?, stage: number, reduced: boolean): Pattern?
	if stage < 1 or stage > 3 then
		return nil
	end
	if reduced then
		return LightPatterns.reduced[stage]
	end
	local set = (setId and LightPatterns.sets[setId]) or LightPatterns.sets[LightPatterns.DEFAULT_SET]
	return set.stages[stage]
end

local NONE: { [string]: boolean } = {}

-- Channels lit at `time` seconds (server time) with a per-vehicle phase in
-- ms. Pure; returns a shared table, do not mutate.
function LightPatterns.frameAt(p: Pattern?, time: number, phaseMs: number): { [string]: boolean }
	if not p or p.period <= 0 then
		return NONE
	end
	local t = (time * 1000 + phaseMs) % p.period
	for _, step in p.steps do
		if t < step.ms then
			return step.on
		end
		t -= step.ms
	end
	return p.steps[#p.steps].on
end

-- The channel a light module answers to, from its attributes. Pure.
function LightPatterns.channelOf(group: string, side: string, pos: string, index: number): string
	if group == "takedown" or side == "W" then
		return "W"
	elseif group == "warning" then
		return "X" .. pos
	elseif group == "secondary" then
		return (if side == "A" then "A" else "S") .. pos
	elseif side == "C" then
		return "C"
	end
	return pos .. tostring(math.clamp(index, 1, 2))
end

-- Whether a channel is lit in a frame ("C" follows any roof channel), and
-- whether the lit colour is the L-side colour (false means the R colour).
function LightPatterns.isLit(frame: { [string]: boolean }, channel: string): (boolean, boolean)
	if channel == "C" then
		local left = frame.L1 or frame.L2
		local right = frame.R1 or frame.R2
		return (left or right) == true, left == true
	end
	return frame[channel] == true, true
end

-- How many times per second `channel` switches on over one period. Pure.
function LightPatterns.flashesPerSecond(p: Pattern, channel: string): number
	local count = 0
	local n = #p.steps
	for i, step in p.steps do
		local before = p.steps[(i - 2) % n + 1]
		local now = LightPatterns.isLit(step.on, channel)
		local was = LightPatterns.isLit(before.on, channel)
		if now and not was then
			count += 1
		end
	end
	return count / (p.period / 1000)
end

-- Deterministic per-vehicle phase (ms) from any stable key.
function LightPatterns.phaseFor(key: string): number
	local h = 0
	for i = 1, #key do
		h = (h * 31 + string.byte(key, i)) % 100003
	end
	return h % 1000
end

LightPatterns.CHANNELS =
	{ "L1", "L2", "R1", "R2", "C", "W", "XL", "XR", "SL", "SR", "AL", "AR", "HL", "HR", "IL", "IR" }

return LightPatterns
