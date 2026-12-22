--!strict
--[[
	HudLayout — where every driving-HUD widget lives, in pixels at the
	1920 x 1080 reference (Layout's UIScale maps them to the real screen; the
	root of every scaled ScreenGui is 1/scale of the safe area, so a 16:9 PC
	screen is 1920 x 1080 units and a 19.5:9 phone, 844 x 390 with the phone
	boost, is about 1612 x 745 units).

	Zones follow the owner's second reference (shares of the screen):

		rank bar        top centre, 4 % from the top
		score slot      under it (patrol score; the pursuit panel stacks below)
		action column   right edge, six tiles, 34-71 % of the height
		speedometer     bottom right, 72-99 % of the width
		money           bottom left
		minimap         top left (MinimapController)
		radar head      bottom centre-left (RadarUiController)
		dispatch        top right, inset so the action column keeps its lane
		toasts          centre-low (NotificationController)

	tests/specs/ui/HudLayout.spec.luau checks that the zones stay inside the
	screen and never overlap at 16:9 and 19.5:9. Tune here, never in the views.
]]

local HudLayout = {}

HudLayout.MARGIN = 24 -- gap to the screen edge: widgets feel cramped -> raise

-- Right-edge lane reserved for the action column. Other right-side widgets
-- (dispatch column, squad invite) keep RIGHT_INSET away from the edge.
HudLayout.TILE = 56 -- action tile size (>= 44 px on every screen)
HudLayout.TILE_PITCH = 68 -- tile + half the key pill + gap
HudLayout.ACTION_COUNT = 6
HudLayout.ACTION_CENTRE = 0.525 -- column centre as a share of the height
HudLayout.LANE = HudLayout.TILE + 8 -- the key pill may be wider than the tile
HudLayout.RIGHT_INSET = HudLayout.MARGIN + HudLayout.LANE + 14

-- Top centre.
HudLayout.RANK_TOP = 22
HudLayout.RANK_SIZE = Vector2.new(720, 44) -- rank bar: too wide on 4:3 -> lower X
HudLayout.SCORE_TOP = HudLayout.RANK_TOP + HudLayout.RANK_SIZE.Y + 10
HudLayout.SCORE_SIZE = Vector2.new(420, 120)
HudLayout.PURSUIT_TOP = HudLayout.SCORE_TOP + HudLayout.SCORE_SIZE.Y + 10 -- pursuit panel stack
HudLayout.TOUCH_SCORE_TOP = 22 -- touch: no rank bar, the score slot moves up

-- Bottom right.
HudLayout.CLUSTER_SIZE = Vector2.new(520, 150) -- speedometer
HudLayout.LOCATION_SIZE = Vector2.new(330, 104) -- road sign + speed limit, above the speedometer
HudLayout.CLUSTER_TOUCH_BOTTOM = 16

-- Bottom left.
HudLayout.MONEY_SIZE = Vector2.new(270, 52)

-- Other screens' zones (their controllers read these).
HudLayout.MINIMAP_SIZE = 264
HudLayout.UNDER_MINIMAP = HudLayout.MARGIN + HudLayout.MINIMAP_SIZE + 20 -- strips under the minimap
HudLayout.RADAR_SIZE = Vector2.new(560, 132)
HudLayout.RADAR_RIGHT = -60 -- radar head right edge, from the screen centre
HudLayout.DISPATCH_WIDTH = 440

export type Rect = { name: string, x: number, y: number, w: number, h: number }

local function rect(name: string, x: number, y: number, w: number, h: number): Rect
	return { name = name, x = x, y = y, w = w, h = h }
end

-- Absolute rectangles of the fixed HUD zones for a root of `width` x `height`
-- units. mode "default" (keyboard / gamepad) or "touch".
function HudLayout.zones(width: number, height: number, mode: string): { Rect }
	local m = HudLayout.MARGIN
	local out: { Rect } = {}
	local cluster = HudLayout.CLUSTER_SIZE
	if mode == "touch" then
		local scoreW = HudLayout.SCORE_SIZE.X
		table.insert(
			out,
			rect("Score", (width - scoreW) / 2, HudLayout.TOUCH_SCORE_TOP, scoreW, HudLayout.SCORE_SIZE.Y)
		)
		local bottom = HudLayout.CLUSTER_TOUCH_BOTTOM
		table.insert(out, rect("Cluster", (width - cluster.X) / 2, height - bottom - cluster.Y, cluster.X, cluster.Y))
		local money = HudLayout.MONEY_SIZE
		table.insert(
			out,
			rect("Money", (width - money.X) / 2, height - bottom - cluster.Y - 8 - money.Y, money.X, money.Y)
		)
		local size = HudLayout.MINIMAP_SIZE
		table.insert(out, rect("Minimap", m, m, size, size))
		local radar = HudLayout.RADAR_SIZE
		table.insert(out, rect("Radar", m, HudLayout.UNDER_MINIMAP, radar.X, radar.Y))
		return out
	end
	local rank = HudLayout.RANK_SIZE
	table.insert(out, rect("Rank", (width - rank.X) / 2, HudLayout.RANK_TOP, rank.X, rank.Y))
	local score = HudLayout.SCORE_SIZE
	table.insert(out, rect("Score", (width - score.X) / 2, HudLayout.SCORE_TOP, score.X, score.Y))
	local columnH = HudLayout.ACTION_COUNT * HudLayout.TILE_PITCH
	table.insert(
		out,
		rect(
			"Actions",
			width - m - HudLayout.LANE,
			height * HudLayout.ACTION_CENTRE - columnH / 2,
			HudLayout.LANE,
			columnH
		)
	)
	table.insert(out, rect("Cluster", width - m - cluster.X, height - m - cluster.Y, cluster.X, cluster.Y))
	local where = HudLayout.LOCATION_SIZE
	table.insert(out, rect("Location", width - m - where.X, height - m - cluster.Y - 12 - where.Y, where.X, where.Y))
	local money = HudLayout.MONEY_SIZE
	table.insert(out, rect("Money", m, height - m - money.Y, money.X, money.Y))
	local size = HudLayout.MINIMAP_SIZE
	table.insert(out, rect("Minimap", m, m, size, size))
	local radar = HudLayout.RADAR_SIZE
	table.insert(
		out,
		rect("Radar", width / 2 + HudLayout.RADAR_RIGHT - radar.X, height - m - radar.Y, radar.X, radar.Y)
	)
	return out
end

-- True when two rectangles share any area (touching edges do not count).
function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and b.x < a.x + a.w and a.y < b.y + b.h and b.y < a.y + a.h
end

return HudLayout
