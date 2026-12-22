--!strict
--[[
	HudLayout — where every driving-HUD widget lives, in pixels at the
	1920 x 1080 reference (Layout's UIScale maps them to the real screen; the
	root of every scaled ScreenGui is 1/scale of the safe area, so a 16:9 PC
	screen is 1920 x 1080 units and a 19.5:9 phone, 844 x 390 with the phone
	boost, is about 1612 x 745 units).

	Zones follow the owner's second reference (shares of the screen), kept
	small: together they cover about a tenth of the picture, and only the
	radar strip, the minimap and the tiles have a surface of their own.

		rank line       top centre, one line of text
		score slot      under it (patrol score; the pursuit panel stacks below)
		action column   right edge, six tiles, 34-71 % of the height
		speedometer     bottom right, the road name and limit above it
		money           bottom left; the radar strip and its stop prompt
		                stack above it
		minimap         top left, round (MinimapController)
		dispatch        top right, inset so the action column keeps its lane
		toasts          centre, above the clear road band (NotificationController)

	The lower centre is the player's own car (chase camera: rear bumper at
	60-78 % of the height): nothing may cover CLEAR_X0..CLEAR_X1 of the width
	below CLEAR_Y of the height. Widgets that would reach into it on narrow
	screens shrink (UIScale "FitScale") instead of moving in.

	Touch (phones): minimap, MENU and the radar head along the top left, the
	speedometer and credits under the minimap, the steering pad bottom left,
	pedals and the action buttons bottom right (TouchControlsController),
	no rank bar, tiles or road sign; the score slot only while a highway run
	is on (TOUCH_STRIP_TOP).

	tests/specs/ui/HudReadability.spec.luau checks the zones stay inside the
	screen, never overlap and keep the clear band at 16:9, 4:3, 19.5:9 and on
	phones. Tune here, never in the views.
]]

local Layout = require(script.Parent.Layout)

local HudLayout = {}

HudLayout.MARGIN = 28 -- gap to the screen edge: widgets feel cramped -> raise

-- Right-edge lane reserved for the action column. Other right-side widgets
-- (dispatch column, squad invite) keep RIGHT_INSET away from the edge.
HudLayout.TILE = 46 -- action tile size (>= 44 px on every screen)
HudLayout.TILE_PITCH = 54 -- tile + gap
HudLayout.ACTION_COUNT = 6
HudLayout.ACTION_CENTRE = 0.525 -- column centre as a share of the height
HudLayout.LANE = HudLayout.TILE
HudLayout.RIGHT_INSET = HudLayout.MARGIN + HudLayout.LANE + 14

-- Top centre.
HudLayout.RANK_TOP = 16
HudLayout.RANK_SIZE = Vector2.new(560, 24) -- rank bar: too wide on 4:3 -> lower X
HudLayout.SCORE_TOP = HudLayout.RANK_TOP + HudLayout.RANK_SIZE.Y + 8
HudLayout.SCORE_SIZE = Vector2.new(336, 92)
HudLayout.PURSUIT_TOP = HudLayout.SCORE_TOP + HudLayout.SCORE_SIZE.Y + 10 -- pursuit panel stack

-- Bottom right.
HudLayout.CLUSTER_SIZE = Vector2.new(400, 116) -- speedometer
HudLayout.LOCATION_SIZE = Vector2.new(400, 58) -- road name + speed limit, above the speedometer

-- Bottom left.
HudLayout.MONEY_SIZE = Vector2.new(270, 32)

-- Other screens' zones (their controllers read these).
HudLayout.MINIMAP_SIZE = 224
HudLayout.UNDER_MINIMAP = HudLayout.MARGIN + HudLayout.MINIMAP_SIZE + 20 -- strips under the minimap
HudLayout.RADAR_SIZE = Vector2.new(392, 70)
HudLayout.STOP_SIZE = Vector2.new(392, 48) -- radar's initiate-stop prompt
HudLayout.DISPATCH_WIDTH = 440

-- The car's band: no widget inside these shares of the screen.
HudLayout.CLEAR_X0 = 0.35
HudLayout.CLEAR_X1 = 0.65
HudLayout.CLEAR_Y = 0.8
HudLayout.CLEAR_GAP = 16 -- breathing room kept around the band

-- Touch (TouchControlsController builds these; the HUD keeps out of them).
HudLayout.TOUCH_MARGIN = 28
HudLayout.TOUCH_PAD_SIZE = Vector2.new(400, 150) -- steering pad, bottom left
HudLayout.TOUCH_BUTTON = 72 -- round action buttons, two columns over the pedals
HudLayout.TOUCH_MENU = 56 -- MENU button beside the minimap
HudLayout.TOUCH_RADAR_SCALE = 1 -- radar head on phones: crowds the top -> lower
HudLayout.TOUCH_CLUSTER_SCALE = 1 -- speedometer on phones: hard to read -> raise (column room permitting)
HudLayout.TOUCH_DISPATCH_SCALE = 0.8 -- dispatch column on phones: too small to read -> raise (it must fit its zone)
HudLayout.DISPATCH_WIDTH_FULL = 440 -- = DispatchViews.WIDTH (the column's design width)
HudLayout.TOUCH_STRIP_TOP = 192 -- tutorial card / activity strip: top centre, under the radar row

-- A widget's visual rectangle in root units; `scale` is its FitScale and
-- `ax`/`ay` the screen edge it hugs (its AnchorPoint).
export type Rect = { name: string, x: number, y: number, w: number, h: number, scale: number, ax: number, ay: number }

local function rect(
	name: string,
	x: number,
	y: number,
	w: number,
	h: number,
	ax: number?,
	ay: number?,
	scale: number?
): Rect
	return { name = name, x = x, y = y, w = w, h = h, scale = scale or 1, ax = ax or 0, ay = ay or 0 }
end

-- The band the car needs, for a root of `width` x `height` units.
function HudLayout.clearRect(width: number, height: number): Rect
	return rect(
		"Clear",
		width * HudLayout.CLEAR_X0,
		height * HudLayout.CLEAR_Y,
		width * (HudLayout.CLEAR_X1 - HudLayout.CLEAR_X0),
		height * (1 - HudLayout.CLEAR_Y)
	)
end

local function touchZones(width: number, height: number): { Rect }
	local m = HudLayout.MARGIN
	local out: { Rect } = {}
	local map = HudLayout.MINIMAP_SIZE
	table.insert(out, rect("Minimap", m, m, map, map))
	local menuX = m + map + 16
	table.insert(out, rect("MenuButton", menuX, m, HudLayout.TOUCH_MENU, HudLayout.TOUCH_MENU))
	local rs = HudLayout.TOUCH_RADAR_SCALE
	local radar, stop = HudLayout.RADAR_SIZE * rs, HudLayout.STOP_SIZE * rs
	local radarX = menuX + HudLayout.TOUCH_MENU + 12
	table.insert(out, rect("Radar", radarX, m, radar.X, radar.Y, 0, 0, rs))
	table.insert(out, rect("StopPrompt", radarX, m + radar.Y + 8, stop.X, stop.Y, 0, 0, rs))
	-- the left column between the minimap and the steering pad
	local tm = HudLayout.TOUCH_MARGIN
	local pad = HudLayout.TOUCH_PAD_SIZE
	local money = HudLayout.MONEY_SIZE
	local columnTop = HudLayout.UNDER_MINIMAP
	local columnBottom = height - tm - pad.Y - 12
	local cs = HudLayout.TOUCH_CLUSTER_SCALE
	local cluster = HudLayout.CLUSTER_SIZE
	local room = columnBottom - columnTop - 8 - money.Y
	cs = math.max(0.5, math.min(cs, room / cluster.Y))
	table.insert(out, rect("Cluster", m, columnTop, cluster.X * cs, cluster.Y * cs, 0, 0, cs))
	table.insert(out, rect("Money", m, columnTop + cluster.Y * cs + 8, money.X, money.Y))
	table.insert(out, rect("Pad", tm, height - tm - pad.Y, pad.X, pad.Y, 0, 1))
	-- throttle (124 x 220) at the edge, brake (124 x 150) and e-brake (124 x 62) beside it
	table.insert(out, rect("Pedals", width - tm - 124 - 16 - 124, height - tm - 220, 124 + 16 + 124, 220, 1, 1))
	local b = HudLayout.TOUCH_BUTTON
	local rowsTop = height - (tm + 220 + 24 + b / 2 + 3 * (b + 12)) - b / 2
	local columnsLeft = width - (tm + 62 + (b + 14)) - b / 2
	local buttons = rect("Buttons", columnsLeft, rowsTop, (b + 14) + b, 3 * (b + 12) + b, 1, 1)
	table.insert(out, buttons)
	-- dispatch column: left of the button grid; under the radar row when the
	-- two would meet; down to whatever it meets first (band, pedals, buttons)
	local ds = HudLayout.TOUCH_DISPATCH_SCALE
	local dw = HudLayout.DISPATCH_WIDTH_FULL * ds
	local gap = HudLayout.CLEAR_GAP
	local right = columnsLeft - gap
	local dx = right - dw
	local radarRight = radarX + radar.X
	local dy = if dx < radarRight + gap then m + radar.Y + 8 + stop.Y + 12 else m
	local bottom = height - m
	local function limit(x0: number, x1: number, top: number)
		if dx < x1 and dx + dw > x0 then
			bottom = math.min(bottom, top - 12)
		end
	end
	limit(width * HudLayout.CLEAR_X0 - gap, width * HudLayout.CLEAR_X1 + gap, height * HudLayout.CLEAR_Y)
	limit(width - tm - 124 - 16 - 124, width - tm, height - tm - 220)
	limit(buttons.x, buttons.x + buttons.w, buttons.y)
	table.insert(out, rect("Dispatch", dx, dy, dw, bottom - dy, 0, 0, ds))
	return out
end

-- Absolute rectangles of the fixed HUD zones for a root of `width` x `height`
-- units. mode "default" (keyboard / gamepad) or "touch".
function HudLayout.zones(width: number, height: number, mode: string): { Rect }
	if mode == "touch" then
		return touchZones(width, height)
	end
	local m = HudLayout.MARGIN
	local gap = HudLayout.CLEAR_GAP
	local out: { Rect } = {}
	local rank = HudLayout.RANK_SIZE
	table.insert(out, rect("Rank", (width - rank.X) / 2, HudLayout.RANK_TOP, rank.X, rank.Y, 0.5, 0))
	local score = HudLayout.SCORE_SIZE
	table.insert(out, rect("Score", (width - score.X) / 2, HudLayout.SCORE_TOP, score.X, score.Y, 0.5, 0))
	local columnH = HudLayout.ACTION_COUNT * HudLayout.TILE_PITCH
	table.insert(
		out,
		rect(
			"Actions",
			width - m - HudLayout.LANE,
			height * HudLayout.ACTION_CENTRE - columnH / 2,
			HudLayout.LANE,
			columnH,
			1,
			0.5
		)
	)
	-- speedometer: shrinks rather than reach into the clear band
	local cluster = HudLayout.CLUSTER_SIZE
	local clearRight = width * HudLayout.CLEAR_X1 + gap
	local cs = math.clamp((width - m - clearRight) / cluster.X, 0.5, 1)
	local cw, ch = cluster.X * cs, cluster.Y * cs
	table.insert(out, rect("Cluster", width - m - cw, height - m - ch, cw, ch, 1, 1, cs))
	local where = HudLayout.LOCATION_SIZE
	table.insert(out, rect("Location", width - m - where.X, height - m - ch - 12 - where.Y, where.X, where.Y, 1, 1))
	local money = HudLayout.MONEY_SIZE
	local moneyY = height - m - money.Y
	table.insert(out, rect("Money", m, moneyY, money.X, money.Y, 0, 1))
	-- radar head and its stop prompt stack over the credits, left of the band
	local clearLeft = width * HudLayout.CLEAR_X0 - gap
	local rs = math.clamp((clearLeft - m) / HudLayout.RADAR_SIZE.X, 0.5, 1)
	local radar, stop = HudLayout.RADAR_SIZE * rs, HudLayout.STOP_SIZE * rs
	local radarY = moneyY - 12 - radar.Y
	table.insert(out, rect("Radar", m, radarY, radar.X, radar.Y, 0, 1, rs))
	table.insert(out, rect("StopPrompt", m, radarY - 8 - stop.Y, stop.X, stop.Y, 0, 1, rs))
	local size = HudLayout.MINIMAP_SIZE
	table.insert(out, rect("Minimap", m, m, size, size))
	return out
end

-- The zone called `name` (nil when the mode has none).
function HudLayout.zone(width: number, height: number, mode: string, name: string): Rect?
	for _, zone in HudLayout.zones(width, height, mode) do
		if zone.name == name then
			return zone
		end
	end
	return nil
end

-- Root size in units (the scaled root is 1/scale of the screen).
function HudLayout.rootSize(): Vector2
	local scale = Layout.current()
	return Layout.viewport() / (if scale > 0 then scale else 1)
end

-- Puts `frame` (designed at its full size) into `zone`: edge anchor, offset
-- from that edge, and a FitScale UIScale when the zone shrinks it.
function HudLayout.apply(frame: GuiObject, zone: Rect, width: number, height: number)
	frame.AnchorPoint = Vector2.new(zone.ax, zone.ay)
	-- offsets are whole pixels (UDim.Offset is an integer)
	frame.Position = UDim2.new(
		zone.ax,
		math.floor(zone.x + zone.ax * zone.w - zone.ax * width + 0.5),
		zone.ay,
		math.floor(zone.y + zone.ay * zone.h - zone.ay * height + 0.5)
	)
	local fit = frame:FindFirstChild("FitScale")
	if zone.scale ~= 1 or fit then
		if not fit then
			local made = Instance.new("UIScale")
			made.Name = "FitScale"
			made.Parent = frame
			fit = made
		end
		(fit :: UIScale).Scale = zone.scale
	end
end

-- True when two rectangles share any area (touching edges do not count).
function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

return HudLayout
