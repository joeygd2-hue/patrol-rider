--!strict
--[[
	HudActions — the HUD's right-edge column of action tiles (lights, siren,
	radar, camera, map, menu): small dark tiles with a drawn icon and the key
	in the corner; lights and siren also have a state tag on the tile's left
	("CODE 3", "YELP") and a coloured rim while they are on.

		local column = HudActions.build(root)
		HudActions.applyKeys(column, InputController.getBindingText)
		HudActions.applyEmergency(column, stage, tone)   -- writes on change
]]

local Components = require(script.Parent.Components)
local HudLayout = require(script.Parent.HudLayout)
local Icons = require(script.Parent.Icons)
local Theme = require(script.Parent.Theme)

local make = Components.make
local Color = Theme.Color

local HudActions = {}

HudActions.LIGHT_TEXT = { [0] = "LIGHTS OFF", [1] = "CRUISE", [2] = "CODE 2", [3] = "CODE 3" }
HudActions.LIGHT_COLOR = { [0] = Color.TextDim, [1] = Color.Warning, [2] = Color.PoliceBlue, [3] = Color.PoliceRed }

export type ActionDef = { id: string, icon: string, action: string, tag: boolean? }

-- Top to bottom. `action` is the InputController action a click fires.
HudActions.ACTIONS = {
	{ id = "Lights", icon = "lights", action = "LightsUp", tag = true },
	{ id = "Siren", icon = "siren", action = "SirenCycle", tag = true },
	{ id = "Radar", icon = "radar", action = "RadarLock" },
	{ id = "Camera", icon = "camera", action = "CameraCycle" },
	{ id = "Map", icon = "map", action = "Map" },
	{ id = "Menu", icon = "menu", action = "Menu" },
} :: { ActionDef }

export type ActionTile = {
	def: ActionDef,
	button: TextButton,
	icon: Frame,
	rim: UIStroke,
	key: Frame,
	keyText: TextLabel,
	tag: Frame?, -- state tag (lights / siren only)
	tagText: TextLabel?,
}

export type ActionColumn = {
	frame: Frame,
	tiles: { [string]: ActionTile },
	shown: { stage: number, siren: string }, -- write-on-change cache
}

function HudActions.build(parent: Instance): ActionColumn
	local m = HudLayout.MARGIN
	local tile = HudLayout.TILE
	local pitch = HudLayout.TILE_PITCH
	local count = #HudActions.ACTIONS
	local frame = make("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -m, HudLayout.ACTION_CENTRE, 0),
		Size = UDim2.fromOffset(HudLayout.LANE, count * pitch),
		Parent = parent,
	})
	local tiles: { [string]: ActionTile } = {}
	for index, def in HudActions.ACTIONS do
		local button = make("TextButton", {
			Name = "Action" .. def.id,
			AutoButtonColor = false,
			Text = "",
			AutoLocalize = false,
			Selectable = false, -- driving: the gamepad steers, it does not navigate tiles
			BackgroundColor3 = Color.Tile,
			BackgroundTransparency = Theme.Transparency.Hud,
			BorderSizePixel = 0,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, (index - 1) * pitch),
			Size = UDim2.fromOffset(tile, tile),
			Parent = frame,
		})
		Components.corner(button, Theme.Radius.m)
		local rim = Components.stroke(button, Color.Black, 1, 1)
		local icon = Icons.make(def.icon, {
			Name = "Icon",
			size = math.floor(tile * 0.54),
			color = Color.Text,
			Position = UDim2.fromScale(0.5, 0.42),
			Parent = button,
		})
		local key, keyText = Components.keyGlyph({
			text = "",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 1),
			Position = UDim2.fromScale(0.5, 1),
			AutomaticSize = Enum.AutomaticSize.None,
			Size = UDim2.new(1, 0, 0, 14),
			ZIndex = 2,
			Parent = button,
		})
		keyText.ZIndex = 2
		local padding = key:FindFirstChildOfClass("UIPadding") :: UIPadding
		padding.PaddingLeft, padding.PaddingRight = UDim.new(0, 0), UDim.new(0, 0)
		keyText.AutomaticSize = Enum.AutomaticSize.None -- fills the tile, so the letter is centred
		keyText.Size = UDim2.fromScale(1, 1)
		keyText.TextColor3 = Color.TextDim
		local tag: Frame?, tagText: TextLabel? = nil, nil
		if def.tag then
			local frameTag = make("Frame", {
				Name = "Tag",
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(0, -10, 0.5, 0),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 24),
				Visible = false,
				Parent = button,
			})
			tagText = Components.onScene({
				Name = "Text",
				Text = "",
				FontFace = Theme.Font.HeadingUpright,
				TextSize = Theme.TextSize.Label,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromScale(0, 1),
				Parent = frameTag,
			})
			tag = frameTag
		end
		tiles[def.id] = {
			def = def,
			button = button,
			icon = icon,
			rim = rim,
			key = key,
			keyText = keyText,
			tag = tag,
			tagText = tagText,
		}
	end
	return { frame = frame, tiles = tiles, shown = { stage = -1, siren = "-" } }
end

-- Writes each tile's key pill (hidden when the device has no binding text).
function HudActions.applyKeys(column: ActionColumn, bindingText: (actionId: string) -> string)
	for _, tile in column.tiles do
		local text = bindingText(tile.def.action)
		if tile.keyText.Text ~= text then
			tile.keyText.Text = text
		end
		tile.key.Visible = text ~= ""
	end
end

local function setTag(tile: ActionTile, text: string, color: Color3?)
	local tag, tagText = tile.tag, tile.tagText
	if not tag or not tagText then
		return
	end
	local on = text ~= ""
	if tag.Visible ~= on then
		tag.Visible = on
	end
	if on and tagText.Text ~= text then
		tagText.Text = text
	end
	if color and tagText.TextColor3 ~= Theme.readable(color) then
		tagText.TextColor3 = Theme.readable(color)
	end
	local rimColor = color or Color.Black
	if tile.rim.Color ~= rimColor then
		tile.rim.Color = rimColor
		tile.rim.Thickness = if color then 2 else 1
		tile.rim.Transparency = if color then 0 else 1
	end
end

-- Shows the light stage (0..3) and siren tone ("off" or a tone id) on the
-- lights and siren tiles; the lamps take the police colours from Code 2.
function HudActions.applyEmergency(column: ActionColumn, stage: number, tone: string)
	local shown = column.shown
	if stage ~= shown.stage then
		shown.stage = stage
		local tile = column.tiles.Lights
		setTag(
			tile,
			if stage > 0 then HudActions.LIGHT_TEXT[stage] or "" else "",
			if stage > 0 then HudActions.LIGHT_COLOR[stage] else nil
		)
		local left = tile.icon:FindFirstChild("LampL") :: Frame?
		local right = tile.icon:FindFirstChild("LampR") :: Frame?
		if left and right then
			left.BackgroundColor3 = if stage >= 2
				then Color.PoliceRed
				elseif stage == 1 then Color.Warning
				else Color.Text
			right.BackgroundColor3 = if stage >= 2
				then Color.PoliceBlue
				elseif stage == 1 then Color.Warning
				else Color.Text
		end
	end
	local siren = if tone == "off" or stage < 3 then "" else string.upper(tone)
	if siren ~= shown.siren then
		shown.siren = siren
		setTag(column.tiles.Siren, siren, if siren ~= "" then Color.PoliceRed else nil)
	end
end

return HudActions
