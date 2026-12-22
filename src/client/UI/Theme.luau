--!strict
--[[
	Theme — the single visual language of every PATROLRIDER screen.

	Dark translucent panels, one accent colour per state, a condensed display
	face for numbers (Sarpanch), BuilderSans for body text, RobotoMono for
	instrument digits (radar, plates) and HighwayGothic for anything that
	reads like a road sign. Sizes are pixels at the 1920 x 1080 reference;
	Layout's UIScale maps them to the real viewport and the HUD-scale setting.

	Rules every component follows (vault note 24):
	  * nothing opaque in the centre third of the screen while driving;
	  * one accent per state (blue patrol, red pursuit, green money/success,
	    amber warning, gold rank/achievement);
	  * motion 0.18 s Quad Out in, 0.12 s out, no bounce; skipped entirely
	    when GuiService.ReducedMotionEnabled is on (UI/Motion).
]]

local Theme = {}

local function family(name: string): string
	return "rbxasset://fonts/families/" .. name .. ".json"
end

Theme.Reference = Vector2.new(1920, 1080)

Theme.Color = {
	Panel = Color3.fromRGB(12, 14, 18),
	PanelRaised = Color3.fromRGB(22, 26, 33),
	PanelSunken = Color3.fromRGB(6, 8, 11),
	Stroke = Color3.fromRGB(255, 255, 255),
	Text = Color3.fromRGB(240, 244, 250),
	TextDim = Color3.fromRGB(150, 160, 175),
	TextFaint = Color3.fromRGB(92, 101, 116),
	Track = Color3.fromRGB(46, 52, 62), -- empty part of bars and rings
	Accent = Color3.fromRGB(40, 140, 255), -- Meridian Highway Patrol blue
	Pursuit = Color3.fromRGB(255, 60, 60),
	Success = Color3.fromRGB(60, 220, 130),
	Warning = Color3.fromRGB(255, 190, 40),
	Gold = Color3.fromRGB(226, 182, 76),
	Redline = Color3.fromRGB(255, 72, 58),
	EmergencyRed = Color3.fromRGB(255, 40, 40),
	EmergencyBlue = Color3.fromRGB(46, 100, 255),
	SignGreen = Color3.fromRGB(0, 105, 62),
	SignWhite = Color3.fromRGB(240, 242, 236),
	Black = Color3.fromRGB(0, 0, 0),
	White = Color3.fromRGB(255, 255, 255),
}

Theme.Transparency = {
	Panel = 0.25, -- day
	PanelNight = 0.18, -- slightly more opaque at night for contrast
	PanelSoft = 0.45, -- secondary strips that sit over the world
	Stroke = 0.85,
	StrokeStrong = 0.6,
	Scrim = 0.35, -- full-screen dim behind menus
}

Theme.Font = {
	Display = Font.new(family("Sarpanch"), Enum.FontWeight.Bold),
	DisplayHeavy = Font.new(family("Sarpanch"), Enum.FontWeight.ExtraBold),
	Body = Font.new(family("BuilderSans"), Enum.FontWeight.Medium),
	BodyBold = Font.new(family("BuilderSans"), Enum.FontWeight.Bold),
	BodyHeavy = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold),
	Mono = Font.new(family("RobotoMono"), Enum.FontWeight.Bold),
	Sign = Font.new(family("HighwayGothic"), Enum.FontWeight.Regular),
}

Theme.TextSize = {
	Speed = 96,
	Huge = 64,
	Title = 34,
	Heading = 24,
	Toast = 26,
	Units = 22,
	Body = 18,
	Label = 16,
	Small = 13,
}

-- Spacing scale (px at reference resolution).
Theme.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32, xxxl = 48 }

Theme.Radius = { s = 6, m = 10, l = 14, pill = 999 }

Theme.Motion = {
	In = 0.18,
	Out = 0.12,
	Slow = 0.35,
	Style = Enum.EasingStyle.Quad,
}

-- Toast / notification kinds -> accent.
local KIND_COLOR: { [string]: Color3 } = {
	info = Theme.Color.Accent,
	success = Theme.Color.Success,
	warning = Theme.Color.Warning,
	error = Theme.Color.Pursuit,
	reward = Theme.Color.Success,
	rank = Theme.Color.Gold,
	achievement = Theme.Color.Gold,
	pursuit = Theme.Color.Pursuit,
}

-- Accent colour for a state / toast kind; the patrol blue when unknown.
function Theme.kindColor(kind: string): Color3
	return KIND_COLOR[kind] or Theme.Color.Accent
end

-- Unit status -> chip colour (DispatchController statuses).
local STATUS_COLOR: { [string]: Color3 } = {
	Available = Theme.Color.Success,
	EnRoute = Theme.Color.Accent,
	OnScene = Theme.Color.Warning,
	Busy = Theme.Color.TextDim,
	Pursuit = Theme.Color.Pursuit,
}

-- Chip colour for a unit status.
function Theme.statusColor(status: string): Color3
	return STATUS_COLOR[status] or Theme.Color.TextDim
end

-- Linear blend of two colours, t in 0..1.
function Theme.mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

-- "#RRGGBB" for RichText colour tags.
function Theme.hex(color: Color3): string
	return string.format(
		"#%02X%02X%02X",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

return Theme
