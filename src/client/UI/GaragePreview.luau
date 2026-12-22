--!strict
--[[
	GaragePreview — the cars inside the garage's ViewportFrames:

		showroom    the selected car in its paint, parts and style, rebuilt
		            only when the car changes (new looks on the same body are
		            applied in place), turned by the controller
		thumbnails  the car's ready-made picture (CarPicture); a car without
		            one gets a static display model, built the first time its
		            card is shown and kept until the garage closes. BURST at
		            once, the rest one per step so that opening a grid of 28
		            cars does not freeze a phone

	Models come from VehicleBuilder.build(def, loadout, { display = true });
	a failed build is logged and leaves the frame empty, never breaks the
	screen.

		GaragePreview.show(viewport, camera, def, wear, angle) -> Model?
		GaragePreview.thumbs({ { card, def, wear } })   -- the cards on show
		GaragePreview.step()                            -- builds one waiting still
		GaragePreview.turn(angle); GaragePreview.clear()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local Types = require(Shared.Types)
local StyleApply = require(Shared.Vehicle.StyleApply)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local VehicleStyle = require(Shared.Config.VehicleStyle)

local CarPicture = require(script.Parent.CarPicture)

local log = Log.scope("Garage")

local GaragePreview = {}

-- Three-quarter front views (the car's nose points to -Z).
GaragePreview.VIEW = Vector3.new(1, 0.36, -1.25)
GaragePreview.THUMB_VIEW = Vector3.new(1.15, 0.34, -1)
GaragePreview.MARGIN = 1.06 -- framing: car clipped -> raise; too small -> lower

-- Width / height of the frames, set by the controller from the layout.
GaragePreview.aspects = { preview = 1.4, thumb = 2.3 }
GaragePreview.BURST = 4 -- stills built at once; grid opens with a hitch -> lower

-- What a car wears in the garage.
export type Wear = { loadout: Types.Loadout, style: { [string]: string }, plate: string? }
export type ThumbCard = { thumb: ViewportFrame, picture: ImageLabel, camera: Camera }
export type Still = { card: ThumbCard, def: VehicleCatalog.VehicleDef, wear: Wear }

local showroom: Model? = nil
local showroomKey = ""
local stills: { [string]: Model } = {}
local waiting: { Still } = {}

-- Distance from which a box of `size` fits a frame of `aspect` (width /
-- height), seen from `direction`. `turning`: fits at every yaw. Pure.
function GaragePreview.distance(
	size: Vector3,
	direction: Vector3,
	fov: number,
	aspect: number,
	turning: boolean
): number
	local view = CFrame.lookAt(direction.Unit, Vector3.zero)
	local tan = math.tan(math.rad(fov) / 2)
	local need = 0
	local steps = if turning then 12 else 1
	for step = 0, steps - 1 do
		local yaw = CFrame.Angles(0, step / steps * math.pi, 0)
		for corner = 0, 7 do
			local x = if corner % 2 == 0 then -0.5 else 0.5
			local y = if corner % 4 < 2 then -0.5 else 0.5
			local z = if corner < 4 then -0.5 else 0.5
			local at = view:VectorToObjectSpace(yaw * Vector3.new(x * size.X, y * size.Y, z * size.Z))
			need = math.max(need, at.Z + math.max(math.abs(at.Y) / tan, math.abs(at.X) / (tan * aspect)))
		end
	end
	return need
end

-- Points `camera` at `model` from `direction`, filling the frame.
function GaragePreview.fit(camera: Camera, model: Model, direction: Vector3, aspect: number, turning: boolean)
	local ok, cframe, size = pcall(function(): (CFrame, Vector3)
		return model:GetBoundingBox()
	end)
	local centre = if ok then cframe.Position else Vector3.new(0, 3, 0)
	local extents = if ok then size else Vector3.new(7, 5, 17)
	local distance = GaragePreview.distance(extents, direction, camera.FieldOfView, aspect, turning)
	camera.CFrame = CFrame.lookAt(centre + direction.Unit * distance * GaragePreview.MARGIN, centre)
end

local function build(def: VehicleCatalog.VehicleDef, wear: Wear): Model?
	local ok, result = pcall(function(): Model
		local model = VehicleBuilder.build(def, wear.loadout, { display = true, plate = wear.plate } :: any)
		if next(wear.style) ~= nil then
			StyleApply.dress(model, def, wear.loadout, wear.style)
		end
		return model
	end)
	if not ok then
		log.warn("preview of %s failed: %s", def.id, tostring(result))
		return nil
	end
	local model = result :: Model
	model:SetAttribute("VehicleId", def.id)
	return model
end

local function keyOf(id: string, wear: Wear): string
	local slots = {}
	for slot, item in wear.loadout do
		table.insert(slots, slot .. "=" .. item)
	end
	table.sort(slots)
	return table.concat({ id, wear.plate or "", VehicleStyle.encode(wear.style), table.concat(slots, "|") }, "|")
end

-- The selected car in the big frame. Returns the model shown (nil on failure).
function GaragePreview.show(
	viewport: ViewportFrame,
	camera: Camera,
	def: VehicleCatalog.VehicleDef,
	wear: Wear,
	angle: number
): Model?
	local key = keyOf(def.id, wear)
	local current = showroom
	if key == showroomKey and current and current.Parent then
		return current
	end
	showroomKey = key
	if current and current:GetAttribute("VehicleId") == def.id then
		-- same body: dress it in place (cheaper than a rebuild)
		if pcall(StyleApply.dress, current, def, wear.loadout, wear.style, nil) then
			return current
		end
	end
	if current then
		current:Destroy()
		showroom = nil
	end
	local model = build(def, wear)
	if not model then
		return nil
	end
	model:PivotTo(CFrame.Angles(0, angle, 0))
	model.Parent = viewport
	showroom = model
	GaragePreview.fit(camera, model, GaragePreview.VIEW, GaragePreview.aspects.preview, true)
	return model
end

local function buildStill(still: Still)
	local picture = still.card.picture
	if picture.Visible then
		return
	elseif CarPicture.apply(picture, still.def.id) then
		picture.Visible = true
		return
	end
	local model = build(still.def, still.wear)
	if not model then
		return
	end
	model:PivotTo(CFrame.new())
	model.Parent = still.card.thumb
	stills[still.def.id] = model
	GaragePreview.fit(still.card.camera, model, GaragePreview.THUMB_VIEW, GaragePreview.aspects.thumb, false)
end

-- The cards on show, in grid order: missing stills are built, the first BURST
-- now and the rest by `step`. Replaces what was still waiting.
function GaragePreview.thumbs(list: { Still })
	table.clear(waiting)
	local built = 0
	for _, still in list do
		if stills[still.def.id] or still.card.picture.Visible then
			continue
		elseif built < GaragePreview.BURST then
			built += 1
			buildStill(still)
		else
			table.insert(waiting, still)
		end
	end
end

-- Builds the next waiting still (once per frame while the garage is open).
function GaragePreview.step()
	local still = table.remove(waiting, 1)
	if still then
		buildStill(still)
	end
end

-- Shows the picture of car `id` in place of the showroom model while
-- `pending` (its meshes are still being built), the model otherwise.
function GaragePreview.standIn(viewport: ViewportFrame, picture: ImageLabel, id: string, pending: boolean)
	local shown = pending and CarPicture.apply(picture, id)
	picture.Visible = shown
	viewport.ImageTransparency = if shown then 1 else 0
end

-- Turns the showroom car to `angle` radians.
function GaragePreview.turn(angle: number)
	local model = showroom
	if model then
		model:PivotTo(CFrame.Angles(0, angle, 0))
	end
end

function GaragePreview.getShowroom(): Model?
	return showroom
end

-- Number of thumbnail models alive (budget checks).
function GaragePreview.thumbCount(): number
	local count = 0
	for _ in stills do
		count += 1
	end
	return count
end

-- Takes the car out of the showroom.
function GaragePreview.empty()
	if showroom then
		(showroom :: Model):Destroy()
		showroom = nil
	end
	showroomKey = ""
end

-- Destroys every model (garage closed).
function GaragePreview.clear()
	GaragePreview.empty()
	table.clear(waiting)
	for id, model in stills do
		model:Destroy()
		stills[id] = nil
	end
end

return GaragePreview
