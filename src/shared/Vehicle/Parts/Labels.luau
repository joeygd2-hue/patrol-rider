--!strict
--[[
	Labels — text drawn on vehicle surfaces with SurfaceGui + TextLabel
	(no image assets, ART brief).

	Named text carriers on every drivable car:
	  PlateFront / PlateRear — SurfaceGui on the front / rear fascia whose
	                           TextLabel "Text" is the plate (mesh cars: a
	                           SurfaceGui "Gui" on the PlateFront/PlateRear quad)
	  UnitNumber             — SurfaceGui on the roof (Top face) > TextLabel "Text"
	Use `Labels.setText(model, name, text)` rather than walking the tree.
]]

local Geometry = require(script.Parent.Geometry)

type Layout = Geometry.Layout

local Labels = {}

Labels.PLATE_SIZE = Vector3.new(1.3, 0.65, 0.05)
local PLATE = Color3.fromRGB(242, 242, 236)
local INK = Color3.fromRGB(24, 34, 80)
local PPS = 80 -- SurfaceGui pixels per stud

-- SurfaceGui with one scaled TextLabel named "Text" (every layout property set).
function Labels.gui(name: string, face: Enum.NormalId, text: string, ink: Color3, maxDistance: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Name = name
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = PPS
	gui.LightInfluence = 1
	gui.AlwaysOnTop = false
	gui.MaxDistance = maxDistance
	gui.ZOffset = 0
	gui.ClipsDescendants = true
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.Size = UDim2.fromScale(0.92, 0.8)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.BackgroundTransparency = 1
	label.BorderSizePixel = 0
	label.Font = Enum.Font.GothamBold
	label.Text = text
	label.TextColor3 = ink
	label.TextScaled = true
	label.TextSize = 48
	label.TextWrapped = false
	label.RichText = false
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextStrokeTransparency = 1
	label.TextTransparency = 0
	label.Parent = gui
	return gui
end

-- A plate drawn on a fascia face: a SurfaceGui named after the plate whose
-- TextLabel is the plate itself (background = plate colour). Costs two
-- instances instead of a part, a joint, a gui and a label.
local function plate(fascia: BasePart, name: string, face: Enum.NormalId, text: string, fromTop: number)
	local gui = Labels.gui(name, face, text, INK, 90)
	local label = gui:FindFirstChild("Text") :: TextLabel
	label.Size = UDim2.fromOffset(Labels.PLATE_SIZE.X * PPS, Labels.PLATE_SIZE.Y * PPS)
	label.Position = UDim2.fromScale(0.5, math.clamp(fromTop, 0.1, 0.9))
	label.BackgroundColor3 = PLATE
	label.BackgroundTransparency = 0
	gui.Parent = fascia
end

-- Plates on both fascias and the unit number on the roof. Never yields.
function Labels.build(body: Model, g: Layout, plateText: string, unitText: string)
	local fasciaH = g.archTop - g.lipTop
	local fromTop = (g.archTop - (g.lipTop + 0.5)) / fasciaH
	local front = body:FindFirstChild("FrontFascia")
	if front and front:IsA("BasePart") then
		plate(front, "PlateFront", Enum.NormalId.Front, plateText, fromTop)
	end
	local rear = body:FindFirstChild("RearFascia")
	if rear and rear:IsA("BasePart") then
		plate(rear, "PlateRear", Enum.NormalId.Back, plateText, fromTop - 0.05 / fasciaH)
	end
	local roof = body:FindFirstChild("Roof")
	if roof then
		local gui = Labels.gui("UnitNumber", Enum.NormalId.Top, unitText, Color3.fromRGB(16, 16, 18), 400)
		gui.Parent = roof
	end
end

-- Finds a text carrier (PlateFront, PlateRear, UnitNumber) anywhere in the
-- vehicle and sets its text. Returns false when the carrier is missing.
function Labels.setText(model: Instance, name: string, text: string): boolean
	local carrier = model:FindFirstChild(name, true)
	if not carrier then
		return false
	end
	local gui = if carrier:IsA("SurfaceGui") then carrier else carrier:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.Text = text
		return true
	end
	return false
end

-- The text currently shown on a carrier, or nil.
function Labels.getText(model: Instance, name: string): string?
	local carrier = model:FindFirstChild(name, true)
	if not carrier then
		return nil
	end
	local gui = if carrier:IsA("SurfaceGui") then carrier else carrier:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		return label.Text
	end
	return nil
end

return Labels
