--!strict
--[[
	GaragePreview — the cars inside the garage's ViewportFrames:

		showroom    the selected car, rebuilt only when the car or its loadout
		            changes (a loadout change on the same body is applied in
		            place), turned by the controller
		thumbnails  one static display model per grid card, built the first
		            time the card is shown and kept until the garage closes

	Models come from VehicleBuilder.build(def, loadout, { display = true });
	a failed build is logged and leaves the frame empty, never breaks the
	screen.

		GaragePreview.show(viewport, camera, def, loadout, plate?) -> Model?
		GaragePreview.thumb(card, def, loadout, plate?)
		GaragePreview.turn(angle); GaragePreview.clear()
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Log = require(Shared.Core.Log)
local Types = require(Shared.Types)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local log = Log.scope("Garage")

local GaragePreview = {}

-- Three-quarter front view (x right, y up, z towards the camera).
GaragePreview.VIEW = Vector3.new(1, 0.42, 1.15)
GaragePreview.THUMB_VIEW = Vector3.new(1.2, 0.36, 0.9)
GaragePreview.MARGIN = 1.08 -- framing: car clipped -> raise; too small -> lower

local showroom: Model? = nil
local showroomKey = ""
local thumbs: { [string]: Model } = {}

-- Points `camera` at `model` from `direction`, filling the frame. Pure-ish
-- (only writes the camera).
function GaragePreview.fit(camera: Camera, model: Model, direction: Vector3, margin: number?)
	local ok, cframe, size = pcall(function(): (CFrame, Vector3)
		return model:GetBoundingBox()
	end)
	local centre = if ok then cframe.Position else Vector3.new(0, 3, 0)
	local radius = if ok then size.Magnitude * 0.5 else 12
	local distance = radius / math.tan(math.rad(camera.FieldOfView * 0.5)) * (margin or GaragePreview.MARGIN)
	camera.CFrame = CFrame.lookAt(centre + direction.Unit * distance, centre)
end

local function build(def: VehicleCatalog.VehicleDef, loadout: Types.Loadout, plate: string?): Model?
	local ok, result = pcall(VehicleBuilder.build, def, loadout, { display = true, plate = plate } :: any)
	if not ok then
		log.warn("preview of %s failed: %s", def.id, tostring(result))
		return nil
	end
	local model = result :: Model
	model:SetAttribute("VehicleId", def.id)
	return model
end

local function keyOf(id: string, loadout: Types.Loadout): string
	local slots = {}
	for slot, item in loadout do
		table.insert(slots, slot .. "=" .. item)
	end
	table.sort(slots)
	return id .. "|" .. table.concat(slots, "|")
end

-- The selected car in the big frame. Returns the model shown (nil on failure).
function GaragePreview.show(
	viewport: ViewportFrame,
	camera: Camera,
	def: VehicleCatalog.VehicleDef,
	loadout: Types.Loadout,
	plate: string?,
	angle: number
): Model?
	local key = keyOf(def.id, loadout)
	local current = showroom
	if key == showroomKey and current and current.Parent then
		return current
	end
	showroomKey = key
	if current and current:GetAttribute("VehicleId") == def.id then
		-- same body: apply the loadout in place (cheaper than a rebuild)
		if pcall(VehicleBuilder.applyLoadout, current, def, loadout) then
			return current
		end
	end
	if current then
		current:Destroy()
		showroom = nil
	end
	local model = build(def, loadout, plate)
	if not model then
		return nil
	end
	model:PivotTo(CFrame.Angles(0, angle, 0))
	model.Parent = viewport
	showroom = model
	GaragePreview.fit(camera, model, GaragePreview.VIEW)
	return model
end

export type ThumbCard = { thumb: ViewportFrame, camera: Camera }

-- A grid card's still: built once per car while the garage is open.
function GaragePreview.thumb(card: ThumbCard, def: VehicleCatalog.VehicleDef, loadout: Types.Loadout, plate: string?)
	if thumbs[def.id] then
		return
	end
	local model = build(def, loadout, plate)
	if not model then
		return
	end
	model:PivotTo(CFrame.new())
	model.Parent = card.thumb
	thumbs[def.id] = model
	GaragePreview.fit(card.camera, model, GaragePreview.THUMB_VIEW, 1.02)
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
	for _ in thumbs do
		count += 1
	end
	return count
end

-- Destroys every model (garage closed).
function GaragePreview.clear()
	if showroom then
		(showroom :: Model):Destroy()
		showroom = nil
	end
	showroomKey = ""
	for id, model in thumbs do
		model:Destroy()
		thumbs[id] = nil
	end
end

return GaragePreview
