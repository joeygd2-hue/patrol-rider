--!strict
--[[
	Motion — the joint of a moving cockpit part (steering wheel, gear lever,
	pedals, needles), the same for part-built, uploaded and mesh-pack cars.

	A moving part hangs on the Chassis by one Weld named `Motion` instead of a
	WeldConstraint. Its joint frame is the part's pivot: position = the hinge,
	X axis = the axis it turns about. `pose` turns (and slides) the part about
	that frame; the rest frame stays in the `MotionRest` attribute. Nothing
	here runs on the server after building: CockpitController poses the
	welds on each client.

	Axis directions (contract C3): steering wheel and needles toward the
	driver, lever and pedals to the car's right. A positive angle turns
	counter-clockwise seen from the tip of the axis, so a wheel turned right
	has a negative angle, and a lever moved forward a negative one.
]]

local Motion = {}

Motion.JOINT = "Motion"
Motion.REST = "MotionRest"

-- Joint frame at `position` whose X axis is `axis` (any length; +X when zero). Pure.
function Motion.frame(position: Vector3, axis: Vector3?): CFrame
	local x = if axis and axis.Magnitude > 1e-3 then axis.Unit else Vector3.xAxis
	local helper = if math.abs(x.Y) < 0.9 then Vector3.yAxis else Vector3.zAxis
	local z = x:Cross(helper).Unit
	return CFrame.fromMatrix(position, x, z:Cross(x), z)
end

-- Joins `part` to `root` at `pivot` (world space; both parts already placed).
function Motion.join(part: BasePart, root: BasePart, pivot: CFrame): Weld
	local rest = root.CFrame:ToObjectSpace(pivot)
	local weld = Instance.new("Weld")
	weld.Name = Motion.JOINT
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = rest
	weld.C1 = part.CFrame:ToObjectSpace(pivot)
	weld:SetAttribute(Motion.REST, rest)
	weld.Parent = part
	return weld
end

-- The Motion weld of a part, nil when it has none (display cars).
function Motion.find(part: Instance?): Weld?
	local weld = part and part:FindFirstChild(Motion.JOINT)
	return if weld and weld:IsA("Weld") then weld else nil
end

-- Joint offset for `angle` radians about the axis after sliding by `offset`
-- studs (joint frame). Pure.
function Motion.offset(rest: CFrame, angle: number, slide: Vector3?): CFrame
	local base = if slide then rest * CFrame.new(slide) else rest
	return base * CFrame.Angles(angle, 0, 0)
end

return Motion
