--!strict
--[[
	MenuScene — the live 3D scene behind the main menu: the player's active
	car, built client-side on the staging area (World/Build/Staging.show) and
	lit like a showroom (a warm key light from the front, a cool MHP-blue rim
	behind), filmed low from its front corner by a camera that swings slowly
	from side to side, always with the skyline behind the car. Sub-pages (garage, settings, career, daily) add a
	blur that pushes the scene back.

	Only this client sees the scene: the car is anchored, never collides,
	never queries, and is removed the moment the player deploys.

		MenuScene.show(def, loadout, plate, anchor, style?)  -- (re)builds the car
		MenuScene.pose(centre, angle): CFrame        -- pure camera pose
		MenuScene.angle(anchor, phase): number       -- pure camera angle for `phase` (radians)
		MenuScene.view(phase): CFrame?               -- camera pose now, nil without a car
		MenuScene.setBlur(on) / MenuScene.clear()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local StyleApply = require(Shared.Vehicle.StyleApply)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)

local Components = require(script.Parent.Components)
local Theme = require(script.Parent.Theme)

local make = Components.make
local log = Log.scope("MenuScene")

local MenuScene = {}

-- Camera: the car framed slightly right of centre (the logo owns the top left).
MenuScene.RADIUS = 15 -- studs from the car: car too small -> lower
MenuScene.HEIGHT = 2.6 -- eye height over the car's centre: too top-down -> lower
MenuScene.SHIFT = 2.2 -- studs the look-at point moves left so the car sits right of centre
MenuScene.PERIOD = 48 -- seconds per swing there and back: too busy -> raise
-- Degrees from the car's nose to the camera, and how far it swings each way.
-- Picked from renders: the towers and the raised road fill the background, no
-- lamp post stands behind the roof. Something in the way -> change SIDE first.
MenuScene.SIDE = -38
MenuScene.SWING = 16
-- Post effects (local to this client, under the camera).
MenuScene.FOCUS_RADIUS = 7 -- studs around the car kept sharp
MenuScene.FAR_BLUR = 0.22 -- background softness: the skyline is part of the picture; too busy -> raise
MenuScene.PAGE_BLUR = 14 -- BlurEffect size behind full-screen pages
-- Showroom lights.
MenuScene.KEY_COLOR = Color3.fromRGB(255, 236, 210)
MenuScene.KEY_BRIGHTNESS = 2.2
MenuScene.RIM_COLOR = Theme.Color.PoliceBlue
MenuScene.RIM_BRIGHTNESS = 3

local FOLDER = "PatrolriderMenuScene"

local scene: Folder? = nil
local car: Model? = nil
local shownKey = ""
local centre: Vector3? = nil
local stand: CFrame? = nil
local dof: DepthOfFieldEffect? = nil
local blur: BlurEffect? = nil
local wanted = { active = false, page = false }

-- Camera pose of the menu orbit at `angle` radians around `target`. Pure.
function MenuScene.pose(target: Vector3, angle: number): CFrame
	local eye = target
		+ Vector3.new(math.cos(angle) * MenuScene.RADIUS, MenuScene.HEIGHT, math.sin(angle) * MenuScene.RADIUS)
	local forward = (target - eye).Unit
	local right = forward:Cross(Vector3.yAxis).Unit
	return CFrame.lookAt(eye, target - right * MenuScene.SHIFT + Vector3.new(0, 0.4, 0))
end

-- Camera angle around a car standing at `anchor`, `phase` radians into the swing. Pure.
function MenuScene.angle(anchor: CFrame, phase: number): number
	local nose = anchor.LookVector
	return math.atan2(nose.Z, nose.X) + math.rad(MenuScene.SIDE + MenuScene.SWING * math.sin(phase))
end

-- Camera pose for the shown car, nil without one.
function MenuScene.view(phase: number): CFrame?
	if centre and stand then
		return MenuScene.pose(centre, MenuScene.angle(stand, phase))
	end
	return nil
end

-- Centre of the showcased car (nil until one is built).
function MenuScene.centre(): Vector3?
	return centre
end

local function effects(): (DepthOfFieldEffect?, BlurEffect?)
	local camera = workspace.CurrentCamera
	if not camera then
		return nil, nil
	end
	if not dof or dof.Parent ~= camera then
		dof = make("DepthOfFieldEffect", {
			Name = "PatrolriderMenuFocus",
			FocusDistance = MenuScene.RADIUS,
			InFocusRadius = MenuScene.FOCUS_RADIUS,
			FarIntensity = MenuScene.FAR_BLUR,
			NearIntensity = 0,
			Enabled = false,
			Parent = camera,
		})
	end
	if not blur or blur.Parent ~= camera then
		blur = make("BlurEffect", { Name = "PatrolriderMenuBlur", Size = 0, Enabled = false, Parent = camera })
	end
	return dof, blur
end

-- Depth of field on while the scene is shown; `page` adds the page blur.
function MenuScene.setBlur(active: boolean, page: boolean?)
	wanted.active, wanted.page = active, page == true
	local focus, soft = effects()
	if focus then
		focus.Enabled = active and car ~= nil
	end
	if soft then
		soft.Enabled = active and page == true
		soft.Size = if active and page then MenuScene.PAGE_BLUR else 0
	end
end

-- What setBlur last asked for: scene shown, page blur.
function MenuScene.getBlur(): (boolean, boolean)
	return wanted.active, wanted.page
end

local function light(parent: Instance, name: string, cframe: CFrame, kind: string, color: Color3, brightness: number)
	local holder = make("Part", {
		Name = name,
		Anchored = true,
		CanCollide = false,
		CanQuery = false,
		CanTouch = false,
		CastShadow = false,
		Transparency = 1,
		Size = Vector3.new(0.2, 0.2, 0.2),
		CFrame = cframe,
		Parent = parent,
	})
	if kind == "spot" then
		make("SpotLight", {
			Color = color,
			Brightness = brightness,
			Range = 34,
			Angle = 75,
			Face = Enum.NormalId.Front,
			Shadows = true,
			Parent = holder,
		})
	else
		make("PointLight", { Color = color, Brightness = brightness, Range = 22, Shadows = false, Parent = holder })
	end
end

-- Builds (or keeps) the showcased car. `anchor` is the spawn CFrame on the
-- ground; the car stands at its centre-of-mass height like a deployed one.
-- Returns false when the car could not be built (the menu still works).
function MenuScene.show(def: any, loadout: any, plate: string?, anchor: CFrame, style: any): boolean
	local key = string.format("%s|%s|%s|%s", def.id, tostring(plate), tostring(loadout), tostring(style))
	if car and car.Parent and key == shownKey then
		return true
	end
	MenuScene.clear()
	local ok, result = pcall(VehicleBuilder.build, def, loadout, { display = true, plate = plate } :: any)
	if not ok then
		log.warn("menu car %s failed: %s", tostring(def.id), tostring(result))
		return false
	end
	local model = result :: Model
	if style and next(style) ~= nil then
		local dressed, err = pcall(StyleApply.dress, model, def, loadout, style)
		if not dressed then
			log.warn("menu car %s style failed: %s", tostring(def.id), tostring(err))
		end
	end
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
	end
	local height = if def.chassis and def.chassis.geometry then def.chassis.geometry.comHeight else 2
	local pose = anchor * CFrame.new(0, height, 0)
	model:PivotTo(pose)
	local folder = make("Folder", { Name = FOLDER })
	model.Parent = folder
	light(
		folder,
		"Key",
		CFrame.lookAt((pose * CFrame.new(0, 9, -11)).Position, pose.Position),
		"spot",
		MenuScene.KEY_COLOR,
		MenuScene.KEY_BRIGHTNESS
	)
	light(folder, "Rim", pose * CFrame.new(0, 4, 8), "point", MenuScene.RIM_COLOR, MenuScene.RIM_BRIGHTNESS)
	folder.Parent = workspace
	scene = folder
	car = model
	shownKey = key
	centre = pose.Position
	stand = pose
	MenuScene.setBlur(wanted.active, wanted.page)
	return true
end

-- Removes the car, lights and post effects (on deploy).
function MenuScene.clear()
	if scene then
		scene:Destroy()
	end
	scene, car, centre, stand, shownKey = nil, nil, nil, nil, ""
	local focus, soft = effects()
	if focus then
		focus.Enabled = false
	end
	if soft then
		soft.Enabled = false
	end
end

-- The showcased car model (tests).
function MenuScene.getCar(): Model?
	return car
end

return MenuScene
