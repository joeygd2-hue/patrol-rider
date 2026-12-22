--!strict
--[[
	BodyStyles — silhouette profiles for the nine body styles. Pure data.

	A profile turns a Types.BodySpec (overall dimensions) into a shape: how
	long the hood and deck are, where the beltline sits, how raked the glass
	is. Fractions are of the car's length (`hood`, `deck`) or height (`belt`);
	rakes are horizontal run per unit of greenhouse height (1.73 = 60 degrees
	from vertical). Proportions follow the graphics library, note 17.
]]

export type Profile = {
	hood: number, -- front of the car to the windscreen base, fraction of length
	deck: number, -- rear of the car to the rear-glass base, fraction of length
	belt: number, -- window sill height, fraction of height
	rake: number, -- windscreen run per unit greenhouse height
	rearRake: number, -- rear glass run per unit greenhouse height
	tumble: number, -- greenhouse inset per side, fraction of width
	roof: number, -- roof slab thickness (studs)
	nose: number, -- hood rise from the nose to the cowl (studs)
	archGap: number, -- clearance between tyre top and wheel arch (studs)
	lip: number, -- dark lower valance height under the bumpers (studs)
	doors: number, -- 2 or 4 (B-pillar placement, door cards)
	hatch: boolean, -- tailgate instead of a boot lid
	lamp: string, -- signature lamp graphic: "bar" | "twin" | "slat" | "slim"
	seatRake: number, -- seat back lean (radians from vertical)
}

local BodyStyles = {}

BodyStyles.profiles = {
	sedan = {
		hood = 0.27,
		deck = 0.2,
		belt = 0.58,
		rake = 1.55,
		rearRake = 1.2,
		tumble = 0.05,
		roof = 0.2,
		nose = 0.18,
		archGap = 0.25,
		lip = 0.3,
		doors = 4,
		hatch = false,
		lamp = "twin",
		seatRake = 0.22,
	},
	compact = {
		hood = 0.22,
		deck = 0.07,
		belt = 0.56,
		rake = 1.5,
		rearRake = 0.45,
		tumble = 0.055,
		roof = 0.2,
		nose = 0.15,
		archGap = 0.25,
		lip = 0.28,
		doors = 4,
		hatch = true,
		lamp = "slim",
		seatRake = 0.22,
	},
	suv = {
		hood = 0.24,
		deck = 0.03,
		belt = 0.58,
		rake = 1.15,
		rearRake = 0.25,
		tumble = 0.045,
		roof = 0.22,
		nose = 0.12,
		archGap = 0.4,
		lip = 0.4,
		doors = 4,
		hatch = true,
		lamp = "bar",
		seatRake = 0.18,
	},
	muscle = {
		hood = 0.34,
		deck = 0.19,
		belt = 0.62,
		rake = 1.7,
		rearRake = 1.9,
		tumble = 0.07,
		roof = 0.18,
		nose = 0.1,
		archGap = 0.22,
		lip = 0.28,
		doors = 2,
		hatch = false,
		lamp = "slat",
		seatRake = 0.26,
	},
	sport = {
		hood = 0.31,
		deck = 0.15,
		belt = 0.62,
		rake = 1.95,
		rearRake = 1.8,
		tumble = 0.06,
		roof = 0.18,
		nose = 0.16,
		archGap = 0.2,
		lip = 0.26,
		doors = 4,
		hatch = false,
		lamp = "slim",
		seatRake = 0.26,
	},
	gt = {
		hood = 0.36,
		deck = 0.12,
		belt = 0.6,
		rake = 1.85,
		rearRake = 2.4,
		tumble = 0.07,
		roof = 0.18,
		nose = 0.14,
		archGap = 0.2,
		lip = 0.24,
		doors = 2,
		hatch = false,
		lamp = "bar",
		seatRake = 0.3,
	},
	super = {
		hood = 0.21,
		deck = 0.26,
		belt = 0.62,
		rake = 2.0,
		rearRake = 2.2,
		tumble = 0.08,
		roof = 0.18,
		nose = 0.2,
		archGap = 0.18,
		lip = 0.22,
		doors = 2,
		hatch = false,
		lamp = "slim",
		seatRake = 0.34,
	},
	wagon = { -- a sport sedan's nose with the roof carried to the tailgate
		hood = 0.29,
		deck = 0.03,
		belt = 0.61,
		rake = 1.75,
		rearRake = 0.75,
		tumble = 0.055,
		roof = 0.18,
		nose = 0.16,
		archGap = 0.2,
		lip = 0.26,
		doors = 4,
		hatch = true,
		lamp = "bar",
		seatRake = 0.24,
	},
	pickup = { -- crew cab in the middle, a long flat deck at belt height for the bed
		hood = 0.24,
		deck = 0.31,
		belt = 0.62,
		rake = 1.1,
		rearRake = 0.12,
		tumble = 0.045,
		roof = 0.22,
		nose = 0.08,
		archGap = 0.5,
		lip = 0.45,
		doors = 4,
		hatch = false,
		lamp = "bar",
		seatRake = 0.16,
	},
} :: { [string]: Profile }

BodyStyles.styles = { "sedan", "compact", "suv", "muscle", "sport", "gt", "super", "wagon", "pickup" }

-- Profile for a body style; unknown styles fall back to the sedan. Never yields.
function BodyStyles.get(style: string): Profile
	return BodyStyles.profiles[style] or BodyStyles.profiles.sedan
end

return BodyStyles
