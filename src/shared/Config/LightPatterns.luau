--!strict
--[[
	LightPatterns — emergency-light colours, colour schemes and flash
	patterns (data only; Vehicle/Lightbar and EmergencyLightsController
	read it).

	Colour schemes map a module's `Side` to a colour name: "L" (driver side),
	"R" (passenger side), "C" (centre modules alternate between the L and R
	colours), "W" (takedown, always white) and "A" (advisor, always amber).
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

return LightPatterns
