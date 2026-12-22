--!strict
--[[
	Kit — the part factory used by every world builder. Creates anchored,
	non-touching parts with explicit physical/render flags, groups them into
	spatial chunk Models per category (World/<Category>/<cx>_<cz>) for
	streaming, and counts parts per category for the budget report.
]]

local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

export type PartProps = {
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	name: string?,
	collide: boolean?, -- default false (decoration)
	query: boolean?, -- default = collide
	shadow: boolean?, -- default false
	transparency: number?,
	reflectance: number?,
	shape: Enum.PartType?,
	className: string?, -- "Part" (default), "WedgePart", "SpawnLocation"
	parent: Instance?, -- explicit parent instead of the chunk model
}

export type Kit = {
	root: Instance,
	counts: { [string]: number },
	total: number,
	part: (self: Kit, category: string, props: PartProps) -> BasePart,
	chunk: (self: Kit, category: string, position: Vector3) -> Model,
	slab: (
		self: Kit,
		category: string,
		a: Vector3,
		b: Vector3,
		width: number,
		thickness: number,
		props: SlabProps
	) -> { BasePart },
	text: (
		self: Kit,
		part: BasePart,
		face: Enum.NormalId,
		text: string,
		textColor: Color3,
		background: Color3?
	) -> SurfaceGui,
	count: (self: Kit, category: string, amount: number) -> (),
}

export type SlabProps = {
	color: Color3,
	material: Enum.Material,
	collide: boolean?,
	lateral: number?, -- shift to the right of a->b
	raise: number?, -- extra lift of the top surface
	extend: number?, -- extra length at both ends
	name: string?,
	shadow: boolean?,
	transparency: number?,
}

local CHUNK = 1024
local MAX_LENGTH = WorldConfig.Build.maxPartLength

local Kit = {}
Kit.__index = Kit

function Kit.new(root: Instance): Kit
	local self = setmetatable({ root = root, counts = {}, total = 0, _folders = {}, _chunks = {} }, Kit)
	return (self :: any) :: Kit
end

-- The chunk Model of a category containing `position` (created on demand).
function Kit.chunk(self: any, category: string, position: Vector3): Model
	local cx, cz = math.floor(position.X / CHUNK), math.floor(position.Z / CHUNK)
	local key = `{category}:{cx}:{cz}`
	local model = self._chunks[key]
	if model then
		return model
	end
	local folder = self._folders[category]
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = category
		folder.Parent = self.root
		self._folders[category] = folder
	end
	model = Instance.new("Model")
	model.Name = `{cx}_{cz}`
	model.Parent = folder
	self._chunks[key] = model
	return model
end

function Kit.count(self: any, category: string, amount: number)
	self.counts[category] = (self.counts[category] or 0) + amount
	self.total += amount
end

-- Creates one anchored part. Parent is the category chunk unless given.
function Kit.part(self: any, category: string, props: PartProps): BasePart
	local part = Instance.new((props.className or "Part") :: any) :: BasePart
	part.Name = props.name or category
	part.Anchored = true
	part.Size = props.size
	part.CFrame = props.cframe
	part.Color = props.color
	part.Material = props.material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	local collide = props.collide == true
	part.CanCollide = collide
	part.CanQuery = if props.query ~= nil then props.query else collide
	part.CanTouch = false
	part.CastShadow = props.shadow == true
	part.CollisionGroup = "Default"
	if props.transparency then
		part.Transparency = props.transparency
	end
	if props.reflectance then
		part.Reflectance = props.reflectance
	end
	if props.shape and part:IsA("Part") then
		(part :: Part).Shape = props.shape
	end
	part.Parent = props.parent or self:chunk(category, props.cframe.Position)
	self:count(category, 1)
	return part
end

-- Flat strips whose top surface runs along a->b (shifted `lateral` to the
-- right), split so no part exceeds the maximum part length.
function Kit.slab(
	self: any,
	category: string,
	a: Vector3,
	b: Vector3,
	width: number,
	thickness: number,
	props: SlabProps
): { BasePart }
	local parts: { BasePart } = {}
	local delta = b - a
	local length = delta.Magnitude
	if length < 0.05 then
		return parts
	end
	local flat = Vector3.new(delta.X, 0, delta.Z)
	local right = if flat.Magnitude > 1e-6 then Vector3.new(-flat.Z, 0, flat.X).Unit else Vector3.new(1, 0, 0)
	local shift = right * (props.lateral or 0)
	local pieces = math.ceil((length + 2 * (props.extend or 0)) / (MAX_LENGTH - 8))
	local extend = props.extend or 0
	for piece = 1, pieces do
		local t0, t1 = (piece - 1) / pieces, piece / pieces
		local p0 = a + delta * t0 + shift
		local p1 = a + delta * t1 + shift
		local pieceLength = length / pieces
			+ (if piece == 1 then extend else 0)
			+ (if piece == pieces then extend else 0)
		local centre = (p0 + p1) / 2
			+ delta.Unit * ((if piece == pieces then extend else 0) - (if piece == 1 then extend else 0)) / 2
		local cframe = CFrame.lookAt(centre, centre + delta) * CFrame.new(0, (props.raise or 0) - thickness / 2, 0)
		local made: BasePart = self:part(category, {
			size = Vector3.new(width, thickness, pieceLength),
			cframe = cframe,
			color = props.color,
			material = props.material,
			collide = props.collide,
			name = props.name,
			shadow = props.shadow,
			transparency = props.transparency,
		})
		table.insert(parts, made)
	end
	return parts
end

-- Self-lit text on one face of a part (every layout property set).
function Kit.text(
	self: any,
	part: BasePart,
	face: Enum.NormalId,
	text: string,
	textColor: Color3,
	background: Color3?
): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Text"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 16
	gui.LightInfluence = 0
	gui.Brightness = 2.5 -- self-lit, blooms slightly at night (retroreflective look)
	gui.AlwaysOnTop = false
	gui.MaxDistance = 900
	gui.ZOffset = 0
	gui.ClipsDescendants = true
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.Position = UDim2.fromScale(0, 0)
	label.AnchorPoint = Vector2.new(0, 0)
	label.BackgroundColor3 = background or Color3.new(0, 0, 0)
	label.BackgroundTransparency = if background then 0 else 1
	label.BorderSizePixel = 0
	label.FontFace = Font.fromName("HighwayGothic") -- no Gotham family ships (research/05 §11.3)
	label.Text = text
	label.TextColor3 = textColor
	label.TextScaled = true
	label.TextSize = 48
	label.TextWrapped = true
	label.RichText = false
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextStrokeTransparency = 1
	label.TextTransparency = 0
	label.Parent = gui
	gui.Parent = part
	self.counts.Gui = (self.counts.Gui or 0) + 1
	return gui
end

return Kit
