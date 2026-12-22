--!strict
--[[
	Colouring — applies a resolved Look (Styles/Looks) to the parts of a car.

	The only place that turns `Skin` / `Panel` attributes into colours,
	materials and reflectance: VehicleBuilder uses it for the part-built car
	and uploaded meshes, CarMeshController for mesh packs, so every paint,
	livery, finish, tint and rim item looks the same on all of them.

	Skins: "paint" (with `Panel`), "glass", "rim", "tire", "seat", "dash",
	"interior", "wheel", "ambient", "plate" (see `plates`), "cabin" and
	"vertex" (mesh parts with baked vertex colours; the part colour
	multiplies them). Other skins keep the colour they were built with.
]]

local Looks = require(script.Parent.Looks)

type Look = Looks.Look

local Colouring = {}

local BLACK = Color3.fromRGB(22, 23, 26)
Colouring.CABIN_TINT = 0.35 -- share of the seat colour's hue on a baked interior

-- White shifted toward the hue of `color` (its brightest channel scaled to 1),
-- so multiplying baked colours tints them without darkening. Pure.
function Colouring.tint(color: Color3, amount: number): Color3
	local peak = math.max(color.R, color.G, color.B)
	if peak < 1e-3 then
		return Color3.new(1, 1, 1)
	end
	return Color3.new(1, 1, 1):Lerp(Color3.new(color.R / peak, color.G / peak, color.B / peak), amount)
end

-- Colours one part by its `Skin` attribute.
function Colouring.part(part: BasePart, look: Look)
	local skin = part:GetAttribute("Skin")
	if skin == "paint" then
		local panel = part:GetAttribute("Panel") :: string? or "body"
		local source = look.livery[panel] or "primary"
		part.Color = if source == "secondary" then look.secondary elseif source == "black" then BLACK else look.paint
		part.Material = Looks.material(look.paintMaterial, Enum.Material.SmoothPlastic)
		part.Reflectance = look.paintReflectance
	elseif skin == "glass" then
		part.Color = look.glass
		part.Transparency = look.glassTransparency
	elseif skin == "rim" then
		part.Color = look.rim
		part.Material = Looks.material(look.rimMaterial, Enum.Material.Metal)
		part.Reflectance = look.rimReflectance
		-- a cylinder rim grows with the look; a modelled one keeps its size
		local tire = not part:IsA("MeshPart") and part.Parent and part.Parent:FindFirstChild("Tire")
		if tire and tire:IsA("BasePart") then
			local d = tire.Size.Y * look.rimRatio
			part.Size = Vector3.new(part.Size.X, d, d)
		end
	elseif skin == "tire" then
		part.Color = look.tire
	elseif skin == "seat" then
		part.Color = look.seat
		part.Material = Looks.material(look.seatMaterial, Enum.Material.Leather)
	elseif skin == "dash" then
		part.Color = look.dash
	elseif skin == "interior" then
		part.Color = look.interior
	elseif skin == "wheel" then
		part.Color = look.wheel
	elseif skin == "ambient" then
		part.Color = look.ambient
	elseif skin == "cabin" then
		part.Color = Colouring.tint(look.seat, Colouring.CABIN_TINT)
	end
end

-- Colours every part under `root`.
function Colouring.all(root: Instance, look: Look)
	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			Colouring.part(descendant, look)
		end
	end
end

-- Colours one plate carrier: a SurfaceGui, or a part holding one.
function Colouring.plate(carrier: Instance, look: Look)
	local gui = if carrier:IsA("SurfaceGui") then carrier else carrier:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		label.TextColor3 = look.plateInk
		if label.BackgroundTransparency < 1 then
			label.BackgroundColor3 = look.plate
		end
	end
	if carrier:IsA("BasePart") then
		carrier.Color = look.plate
	end
end

-- Colours the front and rear plate of a car.
function Colouring.plates(model: Instance, look: Look)
	for _, name in { "PlateFront", "PlateRear" } do
		local carrier = model:FindFirstChild(name, true)
		if carrier then
			Colouring.plate(carrier, look)
		end
	end
end

return Colouring
