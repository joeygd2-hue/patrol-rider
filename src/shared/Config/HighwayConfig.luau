--!strict
--[[
	HighwayConfig — the highway run: points for passing traffic fast and close
	while on patrol. The rules are in Highway/HighwayRun, the server side in
	Services/HighwayService.

	One pass pays   PASS_POINTS x speed x closeness x combo   (x code 3).
	Too few points for good driving -> raise PASS_POINTS. Fast cars run away
	with the boards -> raise Speed.per or lower Speed.max.
]]

local Units = require(script.Parent.Parent.Core.Units)

local HighwayConfig = {}

HighwayConfig.PASS_POINTS = 100

-- What counts as a pass (PursuitPasses settings). A lane is about 12.5 studs
-- wide: the next lane is "close", squeezing between two cars is "precision".
HighwayConfig.Pass = {
	minSpeed = Units.fromMph(65),
	minRelativeSpeed = 14, -- studs/s faster than the car that is passed
	closeLateral = 16,
	precisionLateral = 10.5,
	contactLateral = 5,
	settleSeconds = 0.6, -- a hit within this long after the pass voids it
	scanRadius = 110, -- studs around the player that are looked at
}

-- Speed factor: 1 at `from`, +1 for every `per` mph above.
HighwayConfig.Speed = { from = 65, per = 11, max = 14 }

-- Closeness factor: 1 at a normal lane gap, `max` when mirrors almost touch.
-- Every pass pulls it halfway to its own value; it fades by `fade` a second.
HighwayConfig.Close = { gapFar = 13, gapNear = 6.5, max = 3, pull = 0.5, fade = 0.2 }

-- Combo factor: +`perPass` for every pass in the run.
HighwayConfig.Combo = { perPass = 0.1, max = 25 }

-- Lights and siren on: everyone hears you coming, and it pays.
HighwayConfig.CODE3 = 1.25

-- A run ends well when the player has not passed anyone for `hold` seconds or
-- drives slower than `slowSpeed` for `slowSeconds`; it ends badly on a hit.
HighwayConfig.Run = {
	hold = 9,
	slowSpeed = Units.fromMph(45),
	slowSeconds = 3,
	minPasses = 3, -- shorter runs end without a message
}

-- Pay: credits = root of the points x creditRoot. A hit keeps `crashShare`.
HighwayConfig.Pay = { creditRoot = 2, xpRoot = 0.25, maxCredits = 4000, maxXp = 400, crashShare = 0.5 }

HighwayConfig.STEP = 0.1 -- seconds between looks at the traffic
HighwayConfig.SEND_INTERVAL = 0.25 -- seconds between HUD updates while a run is on

return HighwayConfig
