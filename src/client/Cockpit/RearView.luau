--!strict
--[[
	RearView — one screen that shows Cockpit/RearScene: a sky gradient and a
	ViewportFrame with one part per scene slot. Used by the three mirrors and
	the reversing camera.

		RearView.new(parent, scene, { from, yaw, pitch, fov, flank })   camera in the car's space
		RearView.draw(view, scene)                                      copy the slots
		RearView.light(view, light)                                     sky, sun and ambient colours
]]

local RearScene = require(script.Parent.RearScene)

local RearView = {}

export type Lens = {
	from: Vector3, -- the real spot on the car, chassis space
	yaw: number, -- degrees outwards, to the side `from` is on
	pitch: number, -- degrees down
	fov: number, -- vertical degrees
	flank: boolean, -- the own car's side is in the picture
}
export type Light = { top: Color3, horizon: Color3, ambient: Color3, sun: Color3, shade: number }
export type View = {
	root: Frame,
	sky: UIGradient,
	viewport: ViewportFrame,
	parts: { Part },
	sizes: { Vector3 },
	colors: { Color3 },
	shown: { boolean },
	flank: number?, -- slot kept out of the picture
}

-- Unused boxes wait far ahead of the car, behind every lens. Not below: a
-- viewport on a screen in the car belongs to the Workspace, and whatever is
-- under its FallenPartsDestroyHeight there is deleted (Studio, 23 Dec: three
-- empty mirrors).
local HIDDEN = CFrame.new(0, 0, -4000)

-- Camera pose in the swapped scene for a lens on the car. Pure.
function RearView.pose(lens: Lens): CFrame
	local at = Vector3.new(-lens.from.X, lens.from.Y, lens.from.Z)
	local side = if at.X > 0.5 then 1 elseif at.X < -0.5 then -1 else 0
	local yaw, pitch = math.rad(lens.yaw) * side, math.rad(lens.pitch)
	local look = Vector3.new(math.sin(yaw) * math.cos(pitch), -math.sin(pitch), math.cos(yaw) * math.cos(pitch))
	return CFrame.lookAt(at, at + look)
end

-- Where a point of the car's space lands in a w x h picture; nil behind the
-- lens. The picture is a mirror image: the car's right is on the right. Pure.
function RearView.project(lens: Lens, point: Vector3, w: number, h: number): (number?, number)
	local at = RearView.pose(lens):PointToObjectSpace(Vector3.new(-point.X, point.Y, point.Z))
	if at.Z > -0.05 then
		return nil, 0
	end
	local scale = h / 2 / math.tan(math.rad(lens.fov) / 2) / -at.Z
	return w / 2 + at.X * scale, h / 2 - at.Y * scale
end

function RearView.new(parent: Instance, scene: RearScene.Scene, lens: Lens): View
	local root = Instance.new("Frame")
	root.Name = "RearView"
	root.Size = UDim2.fromScale(1, 1)
	root.BackgroundColor3 = Color3.new(1, 1, 1)
	root.BorderSizePixel = 0
	root.ClipsDescendants = true
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Parent = root
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Picture"
	viewport.Size = UDim2.fromScale(1, 1)
	viewport.BackgroundTransparency = 1
	viewport.LightDirection = Vector3.new(0.3, -1, 0.4)
	viewport.Parent = root
	local camera = Instance.new("Camera")
	camera.FieldOfView = lens.fov
	camera.CFrame = RearView.pose(lens)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	local view: View = {
		root = root,
		sky = sky,
		viewport = viewport,
		parts = {},
		sizes = {},
		colors = {},
		shown = {},
		flank = if lens.flank then nil else scene.flank,
	}
	for index, slot in scene.slots do
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CastShadow = false
		part.Material = if slot.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Size = slot.size
		part.Color = slot.color
		part.CFrame = HIDDEN
		part.Parent = viewport
		view.parts[index], view.sizes[index], view.colors[index], view.shown[index] = part, slot.size, slot.color, false
	end
	root.Parent = parent
	return view
end

function RearView.draw(view: View, scene: RearScene.Scene)
	for index, slot in scene.slots do
		local part = view.parts[index]
		if slot.shown and index ~= view.flank then
			if view.sizes[index] ~= slot.size then
				view.sizes[index] = slot.size
				part.Size = slot.size
			end
			if view.colors[index] ~= slot.color then
				view.colors[index] = slot.color
				part.Color = slot.color
			end
			part.CFrame = slot.cframe
			view.shown[index] = true
		elseif view.shown[index] then
			view.shown[index] = false
			part.CFrame = HIDDEN
		end
	end
end

function RearView.light(view: View, light: Light)
	view.sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, light.top),
		ColorSequenceKeypoint.new(0.46, light.horizon),
		ColorSequenceKeypoint.new(1, light.horizon),
	})
	view.viewport.Ambient = light.ambient
	view.viewport.LightColor = light.sun
	local shade = light.shade
	view.viewport.ImageColor3 = Color3.new(shade, shade, math.min(1, shade * 1.04))
end

return RearView
