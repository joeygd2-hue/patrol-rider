--!strict
--[[
	HudLocation — where you are, above the speedometer: the road name in road
	lettering, a small line with heading, district and cross street, and the
	speed limit sign (US rectangle for mph, round red ring for km/h). The rim of
	the limit sign turns orange while the player is over the limit with
	the lights below Code 2.

		local view = HudLocation.build(root)
		HudLocation.update(view, pivot, speed, unit, lightStage)  -- writes on change
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WorldData = require(Shared.World.WorldData)

local Components = require(script.Parent.Components)
local Format = require(script.Parent.Format)
local HudLayout = require(script.Parent.HudLayout)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local HudLocation = {}

export type LocationCluster = {
	frame: Frame,
	heading: TextLabel,
	road: TextLabel,
	cross: TextLabel,
	district: TextLabel,
	limitUs: Frame,
	limitUsValue: TextLabel,
	limitRound: Frame,
	limitRoundValue: TextLabel,
	limitStroke: UIStroke,
	shown: { [string]: any }, -- write-on-change cache
}

function HudLocation.build(parent: Instance): LocationCluster
	local size = HudLayout.LOCATION_SIZE
	local m = HudLayout.MARGIN
	local frame = make("Frame", {
		Name = "Location",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -m, 1, -(m + HudLayout.CLUSTER_SIZE.Y + 12)),
		Size = UDim2.fromOffset(size.X, size.Y),
		Parent = parent,
	})
	local signWidth = 50
	local textWidth = size.X - signWidth - 14
	local road = Components.onScene({
		Name = "Road",
		Text = "",
		FontFace = Theme.Font.Sign,
		TextSize = 26,
		TextXAlignment = Enum.TextXAlignment.Right,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Position = UDim2.fromOffset(0, 2),
		Size = UDim2.fromOffset(textWidth, 30),
		Parent = frame,
	})
	local line = make("Frame", {
		Name = "Where",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(0, 33),
		Size = UDim2.fromOffset(textWidth, 20),
		Parent = frame,
	})
	Components.list(line, {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		Padding = UDim.new(0, 10),
	})
	local function part(name: string, order: number, font: Font, color: Color3): TextLabel
		return Components.onScene({
			Name = name,
			FontFace = font,
			TextSize = Theme.TextSize.Label,
			TextColor3 = color,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromScale(0, 1),
			LayoutOrder = order,
			Parent = line,
		})
	end
	local cross = part("Cross", 1, Theme.Font.Body, Color.TextDim)
	local district = part("District", 2, Theme.Font.BodyBold, Color.TextDim)
	local heading = part("Heading", 3, Theme.Font.BodyHeavy, Color.Text)

	-- US style: white rectangle "SPEED LIMIT" + number
	local limitUs = make("Frame", {
		Name = "LimitUs",
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromScale(1, 0),
		Size = UDim2.fromOffset(signWidth - 4, 56),
		Parent = frame,
	})
	Components.corner(limitUs, Theme.Radius.s)
	local limitStroke = make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color.Black,
		Thickness = 2,
		Parent = limitUs,
	})
	Components.label({
		Name = "Caption",
		Text = "SPEED\nLIMIT",
		FontFace = Theme.Font.Sign,
		TextSize = 10,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		LineHeight = 0.85,
		Position = UDim2.fromOffset(0, 3),
		Size = UDim2.new(1, 0, 0, 19),
		Parent = limitUs,
	})
	local limitUsValue = Components.label({
		Name = "Value",
		Text = "--",
		FontFace = Theme.Font.Sign,
		TextSize = 29,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Position = UDim2.fromOffset(0, 22),
		Size = UDim2.new(1, 0, 0, 32),
		Parent = limitUs,
	})

	-- metric style: white disc with a red ring
	local limitRound = make("Frame", {
		Name = "LimitRound",
		BackgroundColor3 = Color.SignWhite,
		BorderSizePixel = 0,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 3),
		Size = UDim2.fromOffset(50, 50),
		Visible = false,
		Parent = frame,
	})
	Components.corner(limitRound, 25)
	make("UIStroke", {
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Color = Color.Danger,
		Thickness = 5,
		Parent = limitRound,
	})
	local limitRoundValue = Components.label({
		Name = "Value",
		Text = "--",
		FontFace = Theme.Font.Sign,
		TextSize = 24,
		TextColor3 = Color.Black,
		TextXAlignment = Enum.TextXAlignment.Center,
		Size = UDim2.fromScale(1, 1),
		Parent = limitRound,
	})
	return {
		frame = frame,
		heading = heading,
		road = road,
		cross = cross,
		district = district,
		limitUs = limitUs,
		limitUsValue = limitUsValue,
		limitRound = limitRound,
		limitRoundValue = limitRoundValue,
		limitStroke = limitStroke,
		shown = {},
	}
end

-- Forgets what is on screen so the next update rewrites everything.
function HudLocation.reset(view: LocationCluster)
	table.clear(view.shown)
end

local function write(view: LocationCluster, key: string, label: TextLabel, text: string)
	if view.shown[key] ~= text then
		view.shown[key] = text
		label.Text = text
	end
end

-- Describes `pivot` from the road graph and shows the lane's limit in `unit`.
-- `speed` in studs/s; `lightStage` 0..3 (Code 2+ never shows the warning).
function HudLocation.update(
	view: LocationCluster,
	pivot: CFrame,
	speed: number,
	unit: Format.SpeedUnit,
	lightStage: number
)
	local shown = view.shown
	local graph = WorldData.get().graph
	local where = graph:describe(pivot.Position)
	local hit = graph:nearest(pivot.Position, 60, pivot.LookVector)
	local road = string.upper(where.road)
	local limitSps: number? = nil
	if hit then
		local lane = graph:lane(hit.laneId)
		road = string.upper(lane.roadName)
		limitSps = lane.speedLimit
	end
	write(view, "road", view.road, road)
	write(view, "cross", view.cross, if where.cross then "near " .. where.cross else "")
	write(view, "district", view.district, string.upper(where.district))
	write(view, "heading", view.heading, Format.compass(pivot.LookVector))
	local limit = if limitSps then Format.limitValue(limitSps, unit) else -1
	if limit ~= shown.limit or unit ~= shown.limitUnit then
		shown.limit = limit
		shown.limitUnit = unit
		local text = if limit > 0 then tostring(limit) else "--"
		view.limitUsValue.Text = text
		view.limitRoundValue.Text = text
		view.limitUs.Visible = unit == "mph"
		view.limitRound.Visible = unit == "kph"
	end
	local speeding = limitSps ~= nil and lightStage < 2 and math.abs(speed) > (limitSps :: number) * 1.1
	if speeding ~= shown.speeding then
		shown.speeding = speeding
		view.limitStroke.Color = if speeding then Color.Warning else Color.Black
	end
end

return HudLocation
