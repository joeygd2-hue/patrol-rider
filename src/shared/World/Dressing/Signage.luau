--!strict
--[[
	Signage — SurfaceGui content for dressing signs: made-up brand panels
	(DressingConfig.Brands), name boards, plain words, the orange work-zone
	diamond and the call-box plate. Text and shapes only (Frames, gradients,
	corners); no images, so nothing to upload.

		local gui, count = Signage.build(part, spec)   -- parented to part
		Signage.setNight(gui, night)                   -- brightness by time of day

	Built on the client by DressingController; `count` is the number of
	instances created (budget accounting).
]]

local Pieces = require(script.Parent.Pieces)
local DressingConfig = require(script.Parent.Parent.Parent.Config.DressingConfig)

type GuiSpec = Pieces.GuiSpec

local Signage = {}

local function font(name: string?, weight: Enum.FontWeight?): Font
	return Font.fromName(name or "HighwayGothic", weight or Enum.FontWeight.Bold)
end

local function label(parent: Instance, text: string, f: Font, ink: Color3, position: UDim2, size: UDim2): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.BorderSizePixel = 0
	l.Position = position
	l.Size = size
	l.AnchorPoint = Vector2.new(0, 0)
	l.FontFace = f
	l.Text = text
	l.TextColor3 = ink
	l.TextScaled = true
	l.TextSize = 48
	l.TextWrapped = true
	l.RichText = false
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.TextYAlignment = Enum.TextYAlignment.Center
	l.TextStrokeTransparency = 1
	l.Parent = parent
	return l
end

local function frame(parent: Instance, color: Color3, position: UDim2, size: UDim2, rotation: number?): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = 0
	f.BorderSizePixel = 0
	f.Position = position
	f.Size = size
	f.Rotation = rotation or 0
	f.Parent = parent
	return f
end

local function newGui(face: Enum.NormalId): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = DressingConfig.guiPixelsPerStud
	gui.LightInfluence = 0
	gui.Brightness = DressingConfig.guiBrightnessDay
	gui.AlwaysOnTop = false
	gui.MaxDistance = DressingConfig.guiMaxDistance
	gui.ZOffset = 0
	gui.ClipsDescendants = true
	return gui
end

-- Brand panel: gradient background, an accent shape, name and tagline.
local function brand(gui: SurfaceGui, b: DressingConfig.Brand): number
	local back = frame(gui, b.back, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(b.back, b.back2)
	gradient.Rotation = 90
	gradient.Parent = back
	local count = 2
	if b.shape == "circle" then
		local disc = frame(back, b.accent, UDim2.fromScale(0.04, 0.14), UDim2.fromScale(0.2, 0.72))
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = disc
		count += 2
	elseif b.shape == "chevron" then
		for k = 0, 1 do
			frame(back, b.accent, UDim2.fromScale(0.03 + k * 0.07, 0.3), UDim2.fromScale(0.05, 0.4), 45)
		end
		count += 2
	elseif b.shape == "wave" then
		frame(back, b.accent, UDim2.fromScale(-0.05, 0.82), UDim2.fromScale(1.1, 0.06), -3)
		count += 1
	else
		frame(back, b.accent, UDim2.fromScale(0, 0.86), UDim2.fromScale(1, 0.08))
		count += 1
	end
	local left = if b.shape == "circle" or b.shape == "chevron" then 0.24 else 0.05
	label(
		back,
		b.name,
		font(b.font, Enum.FontWeight.Heavy),
		b.ink,
		UDim2.fromScale(left, 0.08),
		UDim2.fromScale(0.95 - left, 0.56)
	)
	label(back, b.tagline, font(b.font), b.ink, UDim2.fromScale(left, 0.62), UDim2.fromScale(0.95 - left, 0.2))
	return count + 2
end

-- Builds the SurfaceGui for `spec` on `part`; returns it and the number of
-- instances created. Never yields.
function Signage.build(part: BasePart, spec: GuiSpec): (SurfaceGui, number)
	local gui = newGui(spec.face)
	local count = 1
	local ink = spec.ink or Color3.new(1, 1, 1)
	if spec.kind == "brand" then
		local list = DressingConfig.Brands
		local b = list[((spec.brand or 1) - 1) % #list + 1]
		count += brand(gui, b)
	elseif spec.kind == "board" then
		local back = frame(gui, spec.back or Color3.fromRGB(16, 18, 24), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		label(
			back,
			spec.text or "",
			font(spec.font, Enum.FontWeight.Heavy),
			ink,
			UDim2.fromScale(0.04, 0.06),
			UDim2.fromScale(0.92, 0.6)
		)
		label(back, spec.sub or "", font(spec.font), ink, UDim2.fromScale(0.06, 0.68), UDim2.fromScale(0.88, 0.26))
		count += 3
	elseif spec.kind == "diamond" then
		label(
			gui,
			spec.text or "ROAD WORK AHEAD",
			font("HighwayGothic"),
			Color3.fromRGB(20, 20, 20),
			UDim2.fromScale(0.15, 0.15),
			UDim2.fromScale(0.7, 0.7)
		).Rotation =
			-45
		count += 1
	elseif spec.kind == "callbox" then
		local back = frame(gui, Color3.fromRGB(30, 60, 130), UDim2.fromScale(0.1, 0.1), UDim2.fromScale(0.8, 0.5))
		label(back, "SOS", font("HighwayGothic"), Color3.new(1, 1, 1), UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		label(
			gui,
			spec.text or "CALL BOX",
			font("HighwayGothic"),
			Color3.fromRGB(20, 20, 20),
			UDim2.fromScale(0.05, 0.64),
			UDim2.fromScale(0.9, 0.3)
		)
		count += 3
	else
		label(
			gui,
			spec.text or "",
			font(spec.font, Enum.FontWeight.Heavy),
			ink,
			UDim2.fromScale(0.03, 0.05),
			UDim2.fromScale(0.94, 0.9)
		)
		count += 1
	end
	gui.Parent = part
	return gui, count
end

-- Self-lit brightness for the time of day.
function Signage.setNight(gui: SurfaceGui, night: boolean)
	gui.Brightness = if night then DressingConfig.guiBrightnessNight else DressingConfig.guiBrightnessDay
end

-- Instances a spec creates (budget accounting without building it).
function Signage.instanceCount(spec: GuiSpec): number
	if spec.kind == "brand" then
		local list = DressingConfig.Brands
		local b = list[((spec.brand or 1) - 1) % #list + 1]
		local shape = if b.shape == "circle" or b.shape == "chevron" then 2 else 1
		return 1 + 2 + shape + 2
	elseif spec.kind == "board" then
		return 4
	elseif spec.kind == "callbox" then
		return 4
	end
	return 2
end

return Signage
