--!strict
--[[
	Console — the police terminal on a car's `DashScreen`: the traffic radar
	(target red, fast / lock amber, patrol speed green, as on real units), the
	plate ahead, the light stage and siren tone keys.

		local view = Console.build(part, theme)
		Console.update(view, info, dt)
		Console.destroy(view)

	Shows the real state of RadarController and the car's LightStage /
	SirenTone / Horn attributes; decides nothing. Refreshed at HZ, writing
	only what changed.
]]

local Draw = require(script.Parent.Draw)

local Console = {}

Console.WIDTH = 640
Console.HEIGHT = 400
Console.HZ = 10

export type Info = {
	target: number?, -- display units (mph or km/h)
	fast: number?,
	lock: number?,
	locked: boolean,
	antenna: string, -- "FRONT" | "REAR"
	patrol: number,
	plate: string,
	suspect: boolean,
	stage: number,
	tone: string, -- "off" or a siren tone id
	horn: boolean,
}
type Key = { frame: Frame, label: TextLabel, on: boolean?, color: Color3 }
export type View = { gui: SurfaceGui, labels: { [string]: TextLabel }, keys: { [string]: Key }, timer: number }

local rgb = Color3.fromRGB
local RED = rgb(255, 60, 48)
local AMBER = rgb(255, 178, 50)
local GREEN = rgb(80, 236, 120)
local OFF = rgb(26, 30, 38)
local DIM = rgb(110, 120, 138)

local KEYS = {
	{ "stage1", "1", 58, rgb(60, 110, 255) },
	{ "stage2", "2", 118, rgb(60, 110, 255) },
	{ "stage3", "3", 178, RED },
	{ "wail", "WAIL", 262, AMBER },
	{ "yelp", "YELP", 350, AMBER },
	{ "phaser", "PHSR", 438, AMBER },
	{ "hilo", "HI-LO", 526, AMBER },
	{ "horn", "HRN", 600, GREEN },
} :: { { any } }

-- Draws the console on `part`. Never yields.
function Console.build(part: BasePart, accent: Color3): View
	local gui, root = Draw.surface(part, "Console", Console.WIDTH, Console.HEIGHT, rgb(7, 9, 13))
	local view: View = { gui = gui, labels = {}, keys = {}, timer = 0 }
	Draw.box(root, "Strip", 320, 5, 640, 10, accent)
	for index, entry in
		{
			{ "target", "TARGET", RED },
			{ "lock", "FAST / LOCK", AMBER },
			{ "patrol", "PATROL", GREEN },
		} :: { { any } }
	do
		local x = 112 + (index - 1) * 208
		local window = Draw.box(root, "Window", x, 106, 194, 132, rgb(12, 14, 18))
		Draw.round(window, 8)
		Draw.outline(window, rgb(48, 54, 66), 2)
		Draw.text(root, "Title", x, 58, 190, 18, entry[2], DIM)
		view.labels[entry[1]] = Draw.text(root, entry[1], x, 118, 190, 82, "", entry[3], Enum.Font.Code)
	end
	local left = Enum.TextXAlignment.Left
	view.labels.antenna = Draw.text(root, "Antenna", 120, 198, 200, 22, "FRONT", DIM, nil, left)
	Draw.text(root, "PlateTitle", 300, 198, 120, 22, "PLATE", DIM, nil, left)
	view.labels.plate = Draw.text(root, "Plate", 490, 198, 240, 30, "- - -", rgb(232, 236, 242), Enum.Font.Code, left)
	view.labels.status = Draw.text(root, "Status", 320, 246, 600, 28, "", rgb(232, 236, 242))
	for _, entry in KEYS do
		local wide = #entry[2] > 1
		local frame = Draw.box(root, entry[1], entry[3], 330, if wide then 78 else 52, 84, OFF)
		Draw.round(frame, 8)
		local label = Draw.text(frame, "Text", if wide then 39 else 26, 42, 78, if wide then 20 else 34, entry[2], DIM)
		view.keys[entry[1]] = { frame = frame, label = label, on = nil, color = entry[4] }
	end
	gui.Parent = part
	return view
end

local function set(view: View, name: string, text: string)
	local label = view.labels[name]
	if label.Text ~= text then
		label.Text = text
	end
end

local function key(view: View, name: string, on: boolean)
	local entry = view.keys[name]
	if entry.on ~= on then
		entry.on = on
		entry.frame.BackgroundColor3 = if on then entry.color else OFF
		entry.label.TextColor3 = if on then rgb(10, 12, 16) else DIM
	end
end

local function number(value: number?): string
	return if value then tostring(math.floor(math.abs(value) + 0.5)) else ""
end

local STATUS = { [0] = "STANDBY", "CODE 1", "CODE 2", "CODE 3" }

-- Shows the state (throttled). Never yields.
function Console.update(view: View, info: Info, dt: number)
	view.timer -= dt
	if view.timer > 0 then
		return
	end
	view.timer = 1 / Console.HZ
	set(view, "target", number(info.target))
	set(view, "lock", number(info.lock or info.fast))
	set(view, "patrol", number(info.patrol))
	set(view, "antenna", info.antenna .. (if info.locked then "  LOCK" else ""))
	set(view, "plate", if info.plate ~= "" then info.plate else "- - -")
	view.labels.plate.TextColor3 = if info.suspect then RED else rgb(232, 236, 242)
	set(view, "status", STATUS[math.clamp(info.stage, 0, 3)] or "")
	for stage = 1, 3 do
		key(view, "stage" .. stage, info.stage == stage)
	end
	for _, tone in { "wail", "yelp", "phaser", "hilo" } do
		key(view, tone, info.tone == tone)
	end
	key(view, "horn", info.horn)
end

function Console.destroy(view: View)
	view.gui:Destroy()
end

return Console
