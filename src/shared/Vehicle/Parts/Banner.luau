--!strict
--[[
	Banner — the sticker along the top of the windscreen (VehicleStyle options
	`banner` and `bannerColor`): one dark strip with one line of text on its
	outer face. Placed on the part-built glass by the layout; a modelled car
	has its own place, measured from its mesh (Config/CockpitFit).
	Build space: studs, ground y = 0, forward -Z.
]]

local CockpitFit = require(script.Parent.Parent.Parent.Config.CockpitFit)
local Geometry = require(script.Parent.Geometry)
local Kit = require(script.Parent.Kit)
local Labels = require(script.Parent.Labels)

local Banner = {}

Banner.NAME = "WindowBanner"
Banner.THICK = 0.03
Banner.STRIP = Color3.fromRGB(12, 12, 14)
local CLEAR = 0.012 -- studs between the glass and the strip
local HEIGHT = 0.4
local SHARE = 0.72 -- of the greenhouse width, part-built cars

local function pose(centre: Vector3, outward: Vector3): CFrame
	-- the Front face (-Z of the part) looks outward, text upright from there
	local out = outward.Unit
	local back = -out
	return CFrame.fromMatrix(centre + out * (CLEAR + Banner.THICK / 2), Vector3.xAxis, back:Cross(Vector3.xAxis), back)
end

-- Place and size on the part-built windscreen. Pure.
function Banner.built(g: Geometry.Layout): (CFrame, Vector3)
	local run, rise = g.wsTop - g.wsBase, g.gh
	local length = math.sqrt(run * run + rise * rise)
	local outward = Vector3.new(0, run, -rise) / length
	local up = Vector3.new(0, rise, run) / length
	local top = Vector3.new(0, g.belt + g.gh, g.wsTop)
	return pose(top - up * (0.1 * length + HEIGHT / 2), outward), Vector3.new(g.gw * SHARE, HEIGHT, Banner.THICK)
end

-- Place and size on a modelled car, nil when it was not measured. Pure.
function Banner.measured(vehicleId: string): (CFrame?, Vector3?)
	local fit = CockpitFit[vehicleId]
	local b = fit and fit.banner
	if not b then
		return nil, nil
	end
	return pose(Vector3.new(b[1], b[2], b[3]), Vector3.new(b[4], b[5], b[6])), Vector3.new(b[7], b[8], Banner.THICK)
end

-- Letters for a strip of this size.
function Banner.fit(part: BasePart)
	local gui = part:FindFirstChildOfClass("SurfaceGui")
	local label = gui and gui:FindFirstChild("Text")
	if label and label:IsA("TextLabel") then
		Labels.fit(label, #label.Text, part.Size.X, part.Size.Y)
	end
end

function Banner.add(kit: Kit.Kit, body: Instance, g: Geometry.Layout, text: string, ink: Color3)
	local at, size = Banner.built(g)
	local part = Kit.part(
		kit,
		body,
		Banner.NAME,
		size,
		at,
		Banner.STRIP,
		Enum.Material.SmoothPlastic,
		{ optional = "accessory", shadow = false }
	)
	local gui = Labels.gui("Gui", Enum.NormalId.Front, text, ink, 160)
	gui.Parent = part
	Banner.fit(part)
end

return Banner
