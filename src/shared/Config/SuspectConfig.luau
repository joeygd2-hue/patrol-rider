--!strict
--[[
	SuspectConfig — how a fleeing suspect fights back (Pursuit/SuspectDriver).

	Every move is announced a moment before it happens (`tell`): on the car
	itself and on the pursuit HUD. An officer who reads it and is still in
	position afterwards has BEATEN the move: it takes Resolve off the suspect
	and builds Focus. An officer who is shaken off loses time and the suspect
	recovers a little. A suspect who is beaten often, or nearly done, makes
	mistakes: a slip is the opening to close in.

	Rows with five numbers are by difficulty 1..5. Units: studs, studs/s,
	studs/s², seconds. Outcomes measured with tools/pursuit/chase.luau are in
	docs/reports/pursuit.md: change a number, run it again, update the report.
]]

local SuspectConfig = {}

export type Style = {
	label: string, -- on the HUD
	weights: { [string]: number }, -- how much it likes each move
	exit: number, -- chance to dive into an exit it can reach
	slip: number, -- multiplier on the chance of a mistake
	pause: number, -- multiplier on the time between moves
	odds: { number }, -- how common this driver is, by difficulty
}

SuspectConfig.Styles = {
	-- flat out and straight on
	runner = {
		label = "RUNNER",
		weights = { run = 5, cut = 2, juke = 1, brake = 1, swipe = 0.5 },
		exit = 0.25,
		slip = 1.0,
		pause = 1.0,
		odds = { 3, 3, 2, 2, 2 },
	},
	-- never in one lane for long
	weaver = {
		label = "WEAVER",
		weights = { run = 1.5, cut = 4, juke = 3, brake = 1, swipe = 0.5 },
		exit = 0.3,
		slip = 1.1,
		pause = 0.85,
		odds = { 2, 3, 3, 3, 2 },
	},
	-- comes after the police car
	brawler = {
		label = "BRAWLER",
		weights = { run = 1.5, cut = 1, juke = 1, brake = 4, swipe = 5 },
		exit = 0.1,
		slip = 1.0,
		pause = 0.95,
		odds = { 1, 2, 3, 3, 2 },
	},
	-- gone the moment you blink
	ghost = {
		label = "GHOST",
		weights = { run = 3, cut = 2, juke = 3, brake = 1.5, swipe = 0.3 },
		exit = 0.75,
		slip = 0.8,
		pause = 1.0,
		odds = { 0, 1, 2, 3, 3 },
	},
	-- scared, does everything a little wrong
	rookie = {
		label = "ROOKIE",
		weights = { run = 3, cut = 2, juke = 0.5, brake = 1.5, swipe = 0.3 },
		exit = 0.2,
		slip = 1.8,
		pause = 1.15,
		odds = { 5, 2, 0.5, 0, 0 },
	},
	-- everything, and nearly no mistakes
	ace = {
		label = "ACE",
		weights = { run = 3, cut = 3, juke = 3, brake = 3, swipe = 2 },
		exit = 0.5,
		slip = 0.5,
		pause = 0.85,
		odds = { 0, 0, 0.5, 1.5, 3 },
	},
} :: { [string]: Style }
-- A fixed order, so that a seed always gives the same driver.
SuspectConfig.StyleOrder = { "runner", "weaver", "brawler", "ghost", "rookie", "ace" }

-- Drivers some incidents are known for (Config/Incidents id -> style).
SuspectConfig.ByIncident = {
	impaired = "rookie",
	street_racing = "weaver",
} :: { [string]: string }

SuspectConfig.FirstMove = 5 -- seconds of plain running before the first move
-- Seconds between two moves, drawn from this range...
SuspectConfig.Pause = { { 7, 11 }, { 6, 9.5 }, { 5, 8 }, { 4, 7 }, { 3.2, 6 } }
SuspectConfig.PausePerLevel = 0.94 -- ...times this for every pursuit level
SuspectConfig.ExitPause = 25 -- at least this long between two exit dives

-- Warning before a move.
SuspectConfig.Tell = { 0.9, 0.78, 0.68, 0.6, 0.52 }
SuspectConfig.Judge = 0.7 -- the officer has this long after a move to be back in position

-- With every officer further back than `gap` for `after` seconds the suspect
-- floors it to get away for good, every `pause` seconds.
SuspectConfig.Breakaway = { gap = 140, after = 2.5, pause = 9 }

-- Out of sight: after a while the suspect blends in with the traffic, so an
-- officer who searches in the right direction finds it again. It may also
-- have left the highway meanwhile (added to the style's `exit` chance).
SuspectConfig.Hiding = { after = 7, speed = 0.7, exit = 0.25 }

-- A move is only worth it with police near: their distance behind / beside.
SuspectConfig.Audience = 260
SuspectConfig.Brake = { near = 12, far = 95, lateral = 11, minSpeed = 95 }
SuspectConfig.Swipe = { along = 24, lateralNear = 7, lateralFar = 24 }

-- How hard each move is.
SuspectConfig.Moves = {
	run = {
		seconds = { 5, 5.5, 6, 6.5, 7 },
		speed = { 1.08, 1.1, 1.12, 1.14, 1.16 }, -- times its current top speed
		power = { 18, 22, 27, 32, 38 },
	},
	brake = {
		seconds = { 0.8, 0.85, 0.9, 0.95, 1.0 },
		power = { 26, 31, 36, 41, 46 },
		floor = { 0.75, 0.7, 0.65, 0.6, 0.55 },
	},
	cut = { seconds = 1.6, changeTime = { 1.15, 1.0, 0.9, 0.8, 0.7 } },
	juke = { seconds = 1.8, changeTime = { 1.05, 0.95, 0.85, 0.75, 0.65 } },
	swipe = { seconds = 1.1 },
	exit = {
		seconds = 3,
		changeTime = { 0.8, 0.75, 0.7, 0.65, 0.6 },
		spare = { 0.75, 0.65, 0.55, 0.48, 0.42 }, -- seconds of exit lane it leaves unused
	},
	slip = { seconds = 2.2, power = 24, floor = 0.55, speed = 0.62 },
}

-- What beating a move is worth: Resolve points, Focus and a toast.
SuspectConfig.Beaten = {
	resolve = { run = 4, brake = 4, cut = 2.5, juke = 3, swipe = 3.5, exit = 6 } :: { [string]: number },
	focus = 0.1,
	credits = 25,
	xp = 12,
	share = 0.5, -- of the move the officer must have been in contact
	label = "STAYED ON",
}
SuspectConfig.Shaken = 2.5 -- Resolve the suspect recovers when nobody kept up

-- Mistakes: chance per move, more with every move beaten in a row and as
-- Resolve runs out.
SuspectConfig.Slip = {
	base = { 0.1, 0.08, 0.06, 0.05, 0.04 },
	perBeaten = 0.07,
	tired = 0.22, -- added as Resolve goes from full to empty
	max = 0.5,
	opening = 4, -- seconds in which pressure counts...
	bonus = 1.75, -- ...this many times
}

-- Everyday driving of a fleeing suspect: how hard it pulls away, and how
-- quickly it threads from lane to lane (0.85 s is 2.2 g sideways, about what
-- the officer's car can do as well).
SuspectConfig.Accel = { 14, 17, 21, 26, 31 }
SuspectConfig.ChangeTime = { 1.25, 1.12, 1.0, 0.92, 0.85 }

return SuspectConfig
