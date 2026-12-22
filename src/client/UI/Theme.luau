--!strict
--[[
	Theme — the single visual language of every PATROLRIDER screen
	("Meridian night glass"). Structure and colour roles follow the owner's
	reference recordings (docs/studio/2026-12-22-owner-recording-2/notes.md);
	the art, names and logo are our own.

	Surfaces   dark navy glass, slightly translucent, a lighter top tone that
	           fades towards near-black (UIGradient), a thin rim that is
	           brighter at the top. Corners 4-8 px (automotive, not bubbly).
	Identity   the lightbar stripe: a thin red | white | blue rule under the
	           logo and titles, on the active tab and over the speedometer.
	           The logo is heavy italic caps with a chrome gradient.
	Meanings   one accent per meaning, never mixed:
	             Go        lime      deploy, confirm, buy, available
	             Money     green     credits and credits gained
	             Points    cream     the patrol score bar (dark text on it)
	             Progress  blue      XP, progress bars, info, the MHP brand
	             Multiply  purple    pay / score multipliers (blue -> purple pill)
	             Key       magenta   key-hint pills under buttons
	             Warning   orange    over the limit, losing the suspect
	             Danger    red       pursuit, close, error, redline
	             Rank      gold      promotions, commendations
	           Police red / blue appear only in the lightbar stripe and the
	           lights tile.
	Type       heavy italic Montserrat caps for titles and buttons, BuilderSans
	           ExtraBold for numbers (speed, money, score cells), BuilderSans
	           for body text, RobotoMono for radar digits / plates,
	           HighwayGothic for road signs. Sizes are pixels at the
	           1920 x 1080 reference; Layout's UIScale maps them to the screen.
	Motion     0.18 s Quad Out in, 0.12 s out, 0.08 s hover; no bounce;
	           skipped when GuiService.ReducedMotionEnabled is on (UI/Motion).

	Tuning by eye in Studio: the comment beside each value names the symptom
	it fixes ("panels too see-through over bright streets -> lower
	Transparency.Panel").
]]

local Theme = {}

local function family(name: string): string
	return "rbxasset://fonts/families/" .. name .. ".json"
end

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

Theme.Reference = Vector2.new(1920, 1080)

Theme.Color = {
	-- glass surfaces. Panel is the TOP tone; the panel gradient darkens it
	-- towards the bottom (panels look flat -> darken Gradient.Panel's end).
	Panel = rgb(22, 27, 38),
	PanelRaised = rgb(32, 39, 54), -- cards and rows inside a panel
	PanelHover = rgb(46, 57, 80), -- hovered / selected rows
	PanelSunken = rgb(6, 8, 13), -- wells (viewports, inputs, minimap base)
	Scrim = rgb(3, 5, 10),
	Stroke = rgb(255, 255, 255),
	Outline = rgb(70, 198, 206), -- thin teal outline of secondary menu buttons
	Text = rgb(244, 247, 252),
	TextDim = rgb(178, 190, 208), -- captions: 4.5:1 on HUD glass over a white sky (HudReadability)
	TextFaint = rgb(92, 104, 124),
	TextOnLight = rgb(14, 16, 22), -- dark text on lime / cream / white fills
	Track = rgb(44, 52, 68), -- empty part of bars, gauges and segments
	Tile = rgb(240, 243, 248), -- white action tiles (HUD right column)

	-- one accent per meaning (see the header)
	Go = rgb(150, 234, 52), -- lime: PATROL / confirm / buy
	Money = rgb(92, 228, 118),
	Points = rgb(255, 234, 168),
	Progress = rgb(56, 150, 255),
	ProgressDeep = rgb(30, 104, 226), -- fills under white text (primary buttons)
	Multiply = rgb(146, 96, 255),
	Key = rgb(196, 36, 156), -- deep enough for white key text at 4.5:1
	Warning = rgb(255, 150, 44),
	Danger = rgb(240, 54, 70),
	DangerDeep = rgb(200, 30, 50), -- fills under white text (danger buttons)
	Rank = rgb(240, 196, 96),
	PoliceRed = rgb(255, 40, 64),
	PoliceBlue = rgb(40, 116, 255),
	Focus = rgb(120, 214, 255), -- gamepad selection ring, hovered rims

	-- aliases kept for older screens (same meanings)
	Accent = rgb(56, 150, 255), -- = Progress (the MHP blue)
	Pursuit = rgb(240, 54, 70), -- = Danger
	Success = rgb(92, 228, 118), -- = Money / done (green)
	Gold = rgb(240, 196, 96), -- = Rank
	Redline = rgb(255, 72, 58),
	EmergencyRed = rgb(255, 40, 64),
	EmergencyBlue = rgb(40, 116, 255),

	-- road signs (functional colours, not accents)
	SignGreen = rgb(0, 112, 66),
	SignWhite = rgb(242, 244, 238),
	Black = rgb(0, 0, 0),
	White = rgb(255, 255, 255),
}

local Color = Theme.Color

Theme.Transparency = {
	Panel = 0.18, -- glass over the world: too see-through -> lower; too heavy -> raise
	PanelNight = 0.12, -- slightly more opaque for night contrast
	PanelSoft = 0.42, -- secondary strips that sit over the world (no text on them)
	Hud = 0.1, -- driving HUD glass under text: washes out at midday -> lower (keep 4.5:1, HudReadability)
	Row = 0.45, -- rows / cards inside a panel
	Stroke = 0.86, -- the glass rim (top of the rim gradient is brighter)
	StrokeStrong = 0.55,
	Scrim = 0.35, -- full-screen dim behind menus
}

-- Gradients (ColorSequences multiply the fill colour; NumberSequences add transparency).
Theme.Gradient = {
	-- panel fill: top tone -> darker bottom (multiplier on Color.Panel)
	Panel = ColorSequence.new(rgb(255, 255, 255), rgb(112, 122, 146)),
	-- glass rim: brighter at the top edge, almost gone at the bottom
	Rim = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 0.55),
		NumberSequenceKeypoint.new(1, 0.8),
	}),
	-- filled buttons: lit top, deeper bottom (multiplier on the style colour)
	Button = ColorSequence.new(rgb(255, 255, 255), rgb(186, 190, 198)),
	-- the identity stripe
	Lightbar = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 40, 64)),
		ColorSequenceKeypoint.new(0.45, rgb(255, 40, 64)),
		ColorSequenceKeypoint.new(0.5, rgb(255, 255, 255)),
		ColorSequenceKeypoint.new(0.55, rgb(40, 116, 255)),
		ColorSequenceKeypoint.new(1, rgb(40, 116, 255)),
	}),
	-- multiplier pill: blue -> purple
	Multiply = ColorSequence.new(rgb(30, 104, 226), rgb(118, 60, 228)), -- deep: white text sits on it
	-- chrome logo lettering (light top, dark band, bright lower lip)
	Chrome = ColorSequence.new({
		ColorSequenceKeypoint.new(0, rgb(255, 255, 255)),
		ColorSequenceKeypoint.new(0.42, rgb(214, 222, 236)),
		ColorSequenceKeypoint.new(0.5, rgb(108, 120, 144)),
		ColorSequenceKeypoint.new(0.6, rgb(236, 242, 250)),
		ColorSequenceKeypoint.new(1, rgb(150, 162, 186)),
	}),
}

-- Night map (minimap and the full map): a deep navy base, roads that glow
-- brighter by class, the route in lime. Roads hard to tell apart at night
-- -> spread the class colours; the base too bright -> darken Base.
Theme.Map = {
	Base = rgb(7, 11, 19),
	BaseTransparency = 0.06,
	Grid = rgb(20, 30, 46),
	Road = {
		Highway = rgb(150, 212, 255),
		Ramp = rgb(118, 176, 228),
		Arterial = rgb(104, 124, 158),
		Street = rgb(58, 72, 96),
	} :: { [string]: Color3 },
	RoadTransparency = { Highway = 0, Ramp = 0.05, Arterial = 0.1, Street = 0.2 } :: { [string]: number },
	Glow = 0.55, -- highway glow stroke transparency: no glow -> lower
	Route = rgb(150, 234, 52),
	-- district washes on the full map, by district kind
	District = {
		Downtown = rgb(56, 150, 255),
		Commercial = rgb(146, 96, 255),
		Residential = rgb(92, 228, 118),
		Industrial = rgb(255, 150, 44),
		Civic = rgb(240, 196, 96),
		Highway = rgb(70, 198, 206),
	} :: { [string]: Color3 },
	DistrictTransparency = 0.9,
}

-- Italic faces: if Studio shows upright text, the family has no italic face
-- and the engine fell back; switch HEADING_FAMILY to one that ships italics.
local HEADING_FAMILY = "Montserrat"

Theme.Font = {
	Brand = Font.new(family(HEADING_FAMILY), Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
	Heading = Font.new(family(HEADING_FAMILY), Enum.FontWeight.Bold, Enum.FontStyle.Italic),
	HeadingHeavy = Font.new(family(HEADING_FAMILY), Enum.FontWeight.Heavy, Enum.FontStyle.Italic),
	HeadingUpright = Font.new(family(HEADING_FAMILY), Enum.FontWeight.Bold),
	-- heavy upright caps with an outline: the customisation bay
	Block = Font.new(family(HEADING_FAMILY), Enum.FontWeight.Heavy),
	Number = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold),
	-- speedometer digits (right-aligned so a changing width never moves them;
	-- digits jitter in Studio -> use Mono here)
	Speed = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold),
	-- Display / DisplayHeavy: numbers and short titles on older screens
	Display = Font.new(family("BuilderSans"), Enum.FontWeight.Bold),
	DisplayHeavy = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold),
	Body = Font.new(family("BuilderSans"), Enum.FontWeight.Medium),
	BodyBold = Font.new(family("BuilderSans"), Enum.FontWeight.Bold),
	BodyHeavy = Font.new(family("BuilderSans"), Enum.FontWeight.ExtraBold),
	Mono = Font.new(family("RobotoMono"), Enum.FontWeight.Bold),
	Sign = Font.new(family("HighwayGothic"), Enum.FontWeight.Regular),
}

Theme.TextSize = {
	Speed = 64, -- speedometer digits: hard to read at a glance -> raise
	Huge = 64,
	Logo = 92,
	Title = 34,
	Heading = 24,
	Toast = 26,
	Units = 18,
	Body = 18,
	Label = 16,
	Small = 13,
	Caption = 12, -- caps captions over values
}

-- Spacing scale (px at reference resolution).
Theme.Space = { xs = 4, s = 8, m = 12, l = 16, xl = 24, xxl = 32, xxxl = 48 }

-- Corner radii: rounder looks toy-like, sharper looks automotive.
Theme.Radius = { xs = 3, s = 5, m = 8, l = 12, xl = 16, pill = 999 }

Theme.Motion = {
	In = 0.18,
	Out = 0.12,
	Hover = 0.1, -- rim light on hover / selection
	Slow = 0.35,
	Style = Enum.EasingStyle.Quad,
	-- press feedback: buttons dip to PressScale in Press seconds and spring
	-- back in Hover. Feels mushy -> lower Press; too jumpy -> PressScale nearer 1.
	Press = 0.06,
	PressScale = 0.94,
	-- toasts ease in over Toast seconds with ToastStyle (fast start, soft land)
	Toast = 0.3,
	ToastStyle = Enum.EasingStyle.Quint,
}

-- Button styles: fill colour and label colour.
local BUTTON_FILL: { [string]: Color3 } = {
	primary = Color.ProgressDeep,
	go = Color.Go,
	success = Color.Go,
	money = Color.Money,
	danger = Color.DangerDeep,
	secondary = Color.PanelRaised,
	ghost = Color.Panel,
	outline = rgb(8, 11, 17), -- near-black with the teal Outline rim (menu row)
}
local BUTTON_TEXT: { [string]: Color3 } = {
	go = Color.TextOnLight, -- black heavy italic on lime
	success = Color.TextOnLight,
	money = Color.TextOnLight,
}
Theme.ButtonFill = BUTTON_FILL
Theme.ButtonText = BUTTON_TEXT

-- Toast / notification kinds -> accent.
local KIND_COLOR: { [string]: Color3 } = {
	info = Color.Progress,
	success = Color.Success,
	warning = Color.Warning,
	error = Color.Danger,
	reward = Color.Money,
	rank = Color.Rank,
	achievement = Color.Rank,
	pursuit = Color.Danger,
}

-- Accent colour for a state / toast kind; the patrol blue when unknown.
function Theme.kindColor(kind: string): Color3
	return KIND_COLOR[kind] or Color.Progress
end

-- Unit status -> chip colour (DispatchController statuses).
local STATUS_COLOR: { [string]: Color3 } = {
	Available = Color.Success,
	EnRoute = Color.Progress,
	OnScene = Color.Warning,
	Busy = Color.TextDim,
	Pursuit = Color.Danger,
	Stop = Color.Warning,
}

-- Chip colour for a unit status.
function Theme.statusColor(status: string): Color3
	return STATUS_COLOR[status] or Color.TextDim
end

-- Linear blend of two colours, t in 0..1.
function Theme.mix(a: Color3, b: Color3, t: number): Color3
	return a:Lerp(b, math.clamp(t, 0, 1))
end

-- A colour lifted towards white by t (hover states, lit tops).
function Theme.lift(color: Color3, t: number): Color3
	return color:Lerp(Color.White, math.clamp(t, 0, 1))
end

-- Readability (WCAG 2): HUD text must keep MIN_CONTRAST over its panel
-- composited on a white sky and on a black night (tests/specs/ui/HudReadability).
Theme.MIN_CONTRAST = 4.5

-- Relative luminance of a colour, 0 (black) .. 1 (white). Pure.
function Theme.luminance(color: Color3): number
	local function channel(c: number): number
		return if c <= 0.04045 then c / 12.92 else ((c + 0.055) / 1.055) ^ 2.4
	end
	return 0.2126 * channel(color.R) + 0.7152 * channel(color.G) + 0.0722 * channel(color.B)
end

-- Contrast ratio of two colours, 1 .. 21. Pure.
function Theme.contrast(a: Color3, b: Color3): number
	local la, lb = Theme.luminance(a), Theme.luminance(b)
	return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05)
end

-- `top` drawn with `transparency` over `bottom`. Pure.
function Theme.over(top: Color3, transparency: number, bottom: Color3): Color3
	return bottom:Lerp(top, 1 - math.clamp(transparency, 0, 1))
end

-- The lightest background HUD text can sit on: HUD glass over a white sky.
function Theme.hudWorst(): Color3
	return Theme.over(Color.Panel, Theme.Transparency.Hud, Color.White)
end

-- `color` lifted towards white just enough to keep MIN_CONTRAST over the
-- HUD glass on a white sky (status colours used as text). Pure.
function Theme.readable(color: Color3): Color3
	local worst = Theme.hudWorst()
	local out = color
	for step = 1, 20 do
		if Theme.contrast(out, worst) >= Theme.MIN_CONTRAST then
			break
		end
		out = color:Lerp(Color.White, step * 0.05)
	end
	return out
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
