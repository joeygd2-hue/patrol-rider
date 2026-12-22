--!strict
--[[
	AmbientLight — the thin light strips across the dashboard and along the
	doors of the player's own car, in the two colours of the dash theme. They
	lie on lines measured from the car's mesh (Config/CockpitFit), so a car
	without a measured cockpit has none. Cockpit view only.

		local view = AmbientLight.new(vehicleId, model, chassis, chassisY, glow)
		AmbientLight.dim(view, daylight)     weaker by day (0 night .. 1 day)
		AmbientLight.destroy(view)
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CockpitFit = require(Shared.Config.CockpitFit)
local GameConfig = require(Shared.Config.GameConfig)

local AmbientLight = {}

AmbientLight.THICK = 0.028 -- studs; not visible from the seat -> raise
AmbientLight.DAY = 0.55 -- share of the colour left at noon

type Bar = { part: Part, color: Color3 }
export type View = { bars: { Bar }, shade: number }

function AmbientLight.new(vehicleId: string, model: Model, chassis: BasePart, chassisY: number, glow: { Color3 }): View?
	local fit = CockpitFit[vehicleId]
	if not fit then
		return nil
	end
	local view: View = { bars = {}, shade = -1 }
	local function strip(row: { number }?, mirror: number, half: number)
		if not row then
			return
		end
		local last: Vector3? = nil
		for index = 1, #row - 2, 3 do
			local point = Vector3.new(row[index] * mirror, row[index + 1] - chassisY, row[index + 2])
			local from = last
			last = point
			if not from then
				continue
			end
			local middle = (from + point) / 2
			local pose = CFrame.lookAt(middle, point)
			local part = Instance.new("Part")
			part.Name = "AmbientStrip"
			part.Size =
				Vector3.new(AmbientLight.THICK, AmbientLight.THICK, (point - from).Magnitude + AmbientLight.THICK)
			part.Material = Enum.Material.Neon
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Massless = true
			part.CastShadow = false
			part.CollisionGroup = GameConfig.CollisionGroups.VehicleDetail
			part.CFrame = chassis.CFrame * pose
			local weld = Instance.new("Weld")
			weld.Part0 = chassis
			weld.Part1 = part
			weld.C0 = pose
			weld.Parent = part
			part.Parent = model
			-- one colour on the left, the other on the right, blending across the dash
			local share = math.clamp(middle.X / half * 0.5 + 0.5, 0, 1)
			table.insert(view.bars, { part = part, color = glow[1]:Lerp(glow[2], share) })
		end
	end
	strip(fit.dashLeft, 1, 2.4)
	strip(fit.dashRight, 1, 2.4)
	strip(fit.door, 1, 2.4)
	strip(fit.door, -1, 2.4)
	AmbientLight.dim(view, 0)
	return view
end

function AmbientLight.dim(view: View, daylight: number)
	local shade = math.floor((1 + (AmbientLight.DAY - 1) * math.clamp(daylight, 0, 1)) * 20 + 0.5) / 20
	if shade == view.shade then
		return
	end
	view.shade = shade
	for _, bar in view.bars do
		bar.part.Color = Color3.new(bar.color.R * shade, bar.color.G * shade, bar.color.B * shade)
	end
end

function AmbientLight.destroy(view: View)
	for _, bar in view.bars do
		bar.part:Destroy()
	end
	table.clear(view.bars)
end

return AmbientLight
