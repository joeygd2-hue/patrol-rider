--!strict
--[[
	Console — the police terminal on a car's `DashScreen`. Tabs at the top pick
	a page: the traffic radar (target red, fast / lock amber, patrol speed
	green, as on real units), the map, the radio log, the plate reader
	(Cockpit/ScreenPages). The light stage and siren keys stay at the bottom.
	In reverse the reversing camera takes the whole screen.

		local view = Console.build(part, theme, onPick)
		Console.update(view, info, dt)
		Console.reversing(view, lens, mount)  /  Console.reversing(view, nil)
		Console.destroy(view)

	Shows the real state it is given; decides nothing. Refreshed at HZ,
	writing only what changed. 400 design pixels high, laid out to the width
	of the screen (at least MIN_WIDTH). Only the open page exists.
]]

local Draw = require(script.Parent.Draw)
local RearView = require(script.Parent.RearView)
local ScreenPages = require(script.Parent.ScreenPages)

local Console = {}

Console.MIN_WIDTH = 560
Console.HEIGHT = 400
Console.HZ = 10
Console.PAGES = { "radar", "map", "radio", "plate" }
local TAB_Y, TAB_HEIGHT = 32, 36
local PAGE_TOP, PAGE_BOTTOM = 56, 326
local KEY_Y, KEY_HEIGHT = 363, 62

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
	page: string, -- one of Console.PAGES
	log: { ScreenPages.LogLine },
	reads: { ScreenPages.PlateLine },
	map: ScreenPages.MapInfo?, -- filled while the map is open
	reverse: ScreenPages.ReverseInfo?, -- filled while reversing
}
type Key = { frame: Frame, label: TextLabel, on: boolean?, color: Color3 }
export type View = {
	gui: SurfaceGui,
	root: Frame,
	width: number,
	keys: { [string]: Key },
	tabs: { [string]: TextButton },
	accent: Color3,
	open: string, -- page shown now
	page: ScreenPages.Page?,
	reverse: ScreenPages.Page?,
	timer: number,
}

local rgb = Color3.fromRGB
local RED = rgb(255, 60, 48)
local AMBER = rgb(255, 178, 50)
local GREEN = rgb(80, 236, 120)
local OFF = rgb(26, 30, 38)
local DIM = rgb(110, 120, 138)
local INK = rgb(232, 236, 242)

local MARGIN = 14
local GAP = 8

local KEYS = {
	{ "stage1", "1", rgb(60, 110, 255) },
	{ "stage2", "2", rgb(60, 110, 255) },
	{ "stage3", "3", RED },
	{ "wail", "WAIL", AMBER },
	{ "yelp", "YELP", AMBER },
	{ "phaser", "PHSR", AMBER },
	{ "hilo", "HI-LO", AMBER },
	{ "horn", "HRN", GREEN },
} :: { { any } }

local function set(label: TextLabel, text: string)
	if label.Text ~= text then
		label.Text = text
	end
end

local function number(value: number?): string
	return if value then tostring(math.floor(math.abs(value) + 0.5)) else ""
end

local STATUS = { [0] = "STANDBY", "CODE 1", "CODE 2", "CODE 3" }

-- The radar page: three read-outs, the plate ahead and the light status.
local function radarPage(root: Instance, x: number, y: number, w: number, h: number): ScreenPages.Page
	local frame = Draw.box(root, "Radar", x, y, w, h, rgb(7, 9, 13))
	local labels: { [string]: TextLabel } = {}
	local pitch = (w - MARGIN) / 3
	for index, entry in
		{
			{ "target", "TARGET", RED },
			{ "lock", "FAST / LOCK", AMBER },
			{ "patrol", "PATROL", GREEN },
		} :: { { any } }
	do
		local at = MARGIN / 2 + pitch * (index - 0.5)
		local window = Draw.box(frame, "Window", at, 78, pitch - MARGIN, 126, rgb(12, 14, 18))
		Draw.round(window, 8)
		Draw.outline(window, rgb(48, 54, 66), 2)
		Draw.text(frame, "Title", at, 30, pitch - MARGIN, 18, entry[2], DIM)
		labels[entry[1]] = Draw.text(frame, entry[1], at, 88, pitch - MARGIN, 82, "", entry[3], Enum.Font.Code)
	end
	local left = Enum.TextXAlignment.Left
	local antenna = Draw.text(frame, "Antenna", MARGIN + 100, 176, 200, 22, "FRONT", DIM, nil, left)
	Draw.text(frame, "PlateTitle", w / 2 - 30, 176, 100, 22, "PLATE", DIM, nil, left)
	local plate = Draw.text(frame, "Plate", w / 2 + 130, 176, 200, 30, "- - -", INK, Enum.Font.Code, left)
	local status = Draw.text(frame, "Status", w / 2, 232, w - 40, 28, "", INK)
	local function update(info: Info)
		set(labels.target, number(info.target))
		set(labels.lock, number(info.lock or info.fast))
		set(labels.patrol, number(info.patrol))
		set(antenna, info.antenna .. (if info.locked then "  LOCK" else ""))
		set(plate, if info.plate ~= "" then info.plate else "- - -")
		plate.TextColor3 = if info.suspect then RED else INK
		set(status, STATUS[math.clamp(info.stage, 0, 3)] or "")
	end
	return { frame = frame, update = update }
end

local BUILDERS = {
	radar = radarPage,
	map = ScreenPages.map,
	radio = ScreenPages.radio,
	plate = ScreenPages.plate,
}

local function show(view: View, name: string)
	if view.page then
		view.page.frame:Destroy()
	end
	view.open = name
	local height = PAGE_BOTTOM - PAGE_TOP
	view.page = BUILDERS[name](view.root, view.width / 2, PAGE_TOP + height / 2, view.width, height)
	for id, tab in view.tabs do
		tab.BackgroundColor3 = if id == name then view.accent else OFF
		tab.TextColor3 = if id == name then rgb(255, 255, 255) else DIM
	end
end

-- Draws the console on `part`; `onPick(page)` is told of a clicked tab. Never yields.
function Console.build(part: BasePart, accent: Color3, onPick: ((page: string) -> ())?): View
	local width = Draw.widthFor(part.Size, Console.HEIGHT, Console.MIN_WIDTH)
	local gui, root = Draw.surface(part, "Console", width, Console.HEIGHT, rgb(7, 9, 13))
	local view: View = {
		gui = gui,
		root = root,
		width = width,
		keys = {},
		tabs = {},
		accent = accent,
		open = "",
		page = nil,
		reverse = nil,
		timer = 0,
	}
	Draw.box(root, "Strip", width / 2, 5, width, 10, accent)
	local pitch = (width - MARGIN) / #Console.PAGES
	for index, id in Console.PAGES do
		local tab = Instance.new("TextButton")
		tab.Name = "Tab_" .. id
		tab.AnchorPoint = Vector2.new(0.5, 0.5)
		tab.Position = UDim2.fromOffset(MARGIN / 2 + pitch * (index - 0.5), TAB_Y)
		tab.Size = UDim2.fromOffset(pitch - GAP, TAB_HEIGHT)
		tab.BorderSizePixel = 0
		tab.AutoButtonColor = false
		tab.Font = Draw.BOLD
		tab.TextSize = 20
		tab.Text = string.upper(id)
		tab.Parent = root
		view.tabs[id] = tab
		if onPick then
			tab.Activated:Connect(function()
				onPick(id)
			end)
		end
	end
	-- a row of keys: the digits narrow, the words 1.5 times as wide
	local shares = 0
	for _, entry in KEYS do
		shares += if #entry[2] > 1 then 1.5 else 1
	end
	local unit = (width - MARGIN - GAP * #KEYS) / shares
	local x = MARGIN / 2 + GAP / 2
	for _, entry in KEYS do
		local wide = #entry[2] > 1
		local size = if wide then unit * 1.5 else unit
		local frame = Draw.box(root, entry[1], x + size / 2, KEY_Y, size, KEY_HEIGHT, OFF)
		Draw.round(frame, 8)
		local label = Draw.text(frame, "Text", size / 2, KEY_HEIGHT / 2, size, if wide then 20 else 34, entry[2], DIM)
		view.keys[entry[1]] = { frame = frame, label = label, on = nil, color = entry[3] }
		x += size + GAP
	end
	show(view, "radar")
	gui.Parent = part
	return view
end

local function key(view: View, name: string, on: boolean)
	local entry = view.keys[name]
	if entry.on ~= on then
		entry.on = on
		entry.frame.BackgroundColor3 = if on then entry.color else OFF
		entry.label.TextColor3 = if on then rgb(10, 12, 16) else DIM
	end
end

-- The page after `page`. Pure.
function Console.nextPage(page: string): string
	local index = table.find(Console.PAGES, page) or 0
	return Console.PAGES[index % #Console.PAGES + 1]
end

-- Opens the reversing picture (`mount` puts it into a frame), or closes it.
function Console.reversing(view: View, lens: RearView.Lens?, mount: ((parent: Instance) -> ())?)
	if view.reverse then
		view.reverse.frame:Destroy()
		view.reverse = nil
	end
	if lens and mount then
		view.reverse = ScreenPages.reversing(view.root, view.width, Console.HEIGHT, lens, mount)
		view.timer = 0
	end
end

-- Shows the state (throttled). Never yields.
function Console.update(view: View, info: Info, dt: number)
	view.timer -= dt
	if view.timer > 0 and view.open == info.page then
		return
	end
	view.timer = 1 / Console.HZ
	if view.open ~= info.page and (BUILDERS :: any)[info.page] then
		show(view, info.page)
	end
	if view.reverse then
		view.reverse.update(info)
		return
	end
	if view.page then
		view.page.update(info)
	end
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
