--!strict
--[[
	Skyline — a small persistent model (graphics notes 13, 27) so the horizon
	never empties when distant districts stream out:

	  * the `towers` tallest towers as their massing (shaft + setback) 0.3
	    studs inside the real tower, their crowns (slanted wedge or stepped
	    tiers, from Towers.crownPieces, sunk 0.4 inside the real ones) and a
	    red aviation beacon (tagged, so it blinks with the others) inside the
	    real one;
	  * the port cranes' beam and boom;
	  * a ring of low hills beyond the Beltway and the interchange terminals.

	`Model.ModelStreamingMode = Persistent` is set before parenting (server).
	Nothing here collides or is queryable. ≤ WorldConfig.Skyline.maxParts parts.
]]

local Kit = require(script.Parent.Kit)
local PlanTypes = require(script.Parent.Parent.PlanTypes)
local Towers = require(script.Parent.Towers)
local WorldConfig = require(script.Parent.Parent.Parent.Config.WorldConfig)

type Kit = Kit.Kit
type Plan = PlanTypes.Plan

local S = WorldConfig.Skyline
local B = WorldConfig.Buildings

local Skyline = {}

-- Builds the Skyline model under kit.root; returns it. Does not yield.
function Skyline.build(kit: Kit, plan: Plan): Model
	local model = Instance.new("Model")
	model.Name = "Skyline"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local function piece(
		size: Vector3,
		cframe: CFrame,
		color: Color3,
		material: Enum.Material,
		name: string,
		shape: Enum.PartType?,
		className: string?
	): BasePart
		return kit:part("Skyline", {
			size = size,
			cframe = cframe,
			color = color,
			material = material,
			name = name,
			shape = shape,
			className = className,
			parent = model,
		})
	end

	-- tallest towers, inset 0.3 inside the detailed massing
	local towers: { PlanTypes.Block } = {}
	for _, block in plan.blocks do
		if block.kind == "Tower" then
			table.insert(towers, block)
		end
	end
	table.sort(towers, function(a: PlanTypes.Block, b: PlanTypes.Block): boolean
		if a.size.Y == b.size.Y then
			return a.id < b.id
		end
		return a.size.Y > b.size.Y
	end)
	for index = 1, math.min(S.towers, #towers) do
		local block = towers[index]
		local shape = Towers.shape(block, plan.seed)
		local base = CFrame.new(block.center.X, 0, block.center.Z)
		local inset = 0.6
		piece(
			Vector3.new(shape.x - inset, shape.lower - 0.3, shape.z - inset),
			base * CFrame.new(0, (shape.lower - 0.3) / 2, 0),
			S.towerColor,
			Enum.Material.Concrete,
			"SkylineTower"
		)
		if shape.lower < shape.height then
			local h = shape.height - shape.lower - 0.3
			piece(
				Vector3.new(shape.ux - inset, h, shape.uz - inset),
				base * CFrame.new(0, shape.lower + h / 2, 0),
				S.towerColor,
				Enum.Material.Concrete,
				"SkylineTower"
			)
		end
		for _, crown in Towers.crownPieces(shape) do
			-- same slope, 0.3 smaller on every side and sunk 0.4: inside the real crown
			local size = crown.size
			local shrink = if crown.wedge then (size.Z - 0.6) / size.Z else 1
			piece(
				Vector3.new(size.X - 0.6, size.Y * shrink, size.Z - 0.6),
				base * CFrame.new(0, -0.4, 0) * crown.cframe,
				S.towerColor,
				Enum.Material.Concrete,
				"SkylineCrown",
				nil,
				if crown.wedge then "WedgePart" else nil
			)
		end
		if shape.beacon then
			local beacon = piece(
				Vector3.new(0.9, 0.9, 0.9),
				base * CFrame.new(0, shape.mastBase + B.mastHeight + 0.5, 0),
				WorldConfig.Windows.beaconOff,
				Enum.Material.SmoothPlastic,
				"SkylineBeacon",
				Enum.PartType.Ball
			)
			beacon:AddTag(WorldConfig.Tags.Beacon)
		end
	end

	-- port cranes (beam + boom, inside the detailed ones)
	for _, block in plan.blocks do
		if block.kind == "Port" and block.id % 2 == 0 then
			local base = CFrame.new(block.center.X, 0, block.center.Z)
			local x = block.size.X - 10
			piece(
				Vector3.new(5.6, 5.6, 33.6),
				base * CFrame.new(x / 2 - 10, 73, 0),
				S.craneColor,
				Enum.Material.Metal,
				"SkylineCrane"
			)
			piece(
				Vector3.new(119.6, 3.6, 5.6),
				base * CFrame.new(x / 2 + 50, 73, 0),
				S.craneColor,
				Enum.Material.Metal,
				"SkylineCrane"
			)
		end
	end

	-- low hills beyond the Beltway: big balls sunk into the ground
	local count = S.hills
	for index = 1, count do
		local t = (index - 0.5) / count
		local angle = t * math.pi * 2
		local radius = S.hillRadius[1] + (S.hillRadius[2] - S.hillRadius[1]) * ((index * 7) % count) / count
		local x = math.cos(angle) * (plan.max.X - radius - 60)
		local z = math.sin(angle) * (plan.max.Z - radius - 60)
		-- push to the rectangle's edge (beyond the loop and its outer terminals)
		local edgeX, edgeZ = plan.max.X - radius * 0.55, plan.max.Z - radius * 0.55
		local scale = math.min(edgeX / math.max(math.abs(x), 1e-6), edgeZ / math.max(math.abs(z), 1e-6))
		x, z = x * scale, z * scale
		local sink = radius * (1 - S.hillRise)
		piece(
			Vector3.new(radius * 2, radius * 2, radius * 2),
			CFrame.new(x, -sink, z),
			S.hillColor,
			Enum.Material.Grass,
			"SkylineHill",
			Enum.PartType.Ball
		)
	end

	model.Parent = kit.root
	return model
end

return Skyline
