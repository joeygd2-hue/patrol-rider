--!strict
--[[
	BayScene — what stands on the ring while the customisation bay is open:
	a display copy of the car (only this client sees it) dressed with the
	draft build, the big CUSTOMIZATION lettering ahead of it, an engine under
	the hood, a duty kit in the trunk, and clickable hot spots on doors, hood
	and trunk.

		local scene = BayScene.new(def, { plate, guest, onSpot })  -- guest: a car on the lift
		scene.dress(loadout, style, tuning)
		scene.setLights(on)           -- emergency lights demo
		scene.toggle("hood")          -- swing a panel; returns whether it is open now
		scene.step(dt)                -- panel animation
		scene.destroy()

	Panels are found by name or by the `Panel` attribute, so part-built and
	mesh cars both work; a mesh car has all doors in one piece, so its door
	spots only move the camera (`canOpen` is false).

	When the world has no bay (tests, still streaming) the scene brings its
	own floor, high above the map.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared.Config.GameConfig)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)
local Log = require(Shared.Core.Log)
local BaySpot = require(Shared.Garage.BaySpot)
local Types = require(Shared.Types)
local Geometry = require(Shared.Vehicle.Parts.Geometry)
local StyleApply = require(Shared.Vehicle.StyleApply)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)

local BayProps = require(script.Parent.BayProps)
local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Layout = require(UI.Layout)
local Theme = require(UI.Theme)
local BayIcons = require(UI.Bay.BayIcons)
local BayKit = require(UI.Bay.BayKit)

local make = Components.make
local log = Log.scope("Bay")

export type SpotDef = { id: string, icon: string, position: Vector3 }
export type Scene = {
	folder: Folder,
	car: Model,
	spot: CFrame,
	spots: { [string]: BillboardGui },
	dress: (loadout: Types.Loadout, style: { [string]: string }, tuning: { [string]: number }) -> (),
	setLights: (on: boolean) -> (),
	toggle: (id: string) -> boolean,
	canOpen: (id: string) -> boolean,
	isOpen: (id: string) -> boolean,
	closeAll: () -> (),
	showSpots: (visible: boolean) -> (),
	look: (eye: Vector3) -> (),
	step: (dt: number) -> (),
	destroy: () -> (),
}

type Hinge = {
	parts: { BasePart },
	rest: { CFrame }, -- world poses, closed
	pivot: CFrame, -- world
	axis: Vector3,
	angle: number, -- degrees, fully open
	open: boolean,
	now: number, -- 0..1
}

local BayScene = {}

BayScene.SPOT = 44 -- hot spot size in pixels; phones get SPOT_SMALL (they are close together there)
BayScene.SPOT_SMALL = 34
BayScene.SWING = 4.5 -- panel speed, 1/s
BayScene.ANGLES = { hood = 52, trunk = 62, doorL = 58, doorR = 58 }
-- Without a bay in the world the scene floats here, out of sight of the map.
BayScene.FALLBACK = CFrame.new(0, 3000, 0)

local SMOOTH = Enum.Material.SmoothPlastic
local prop = BayProps.prop

-- Builds the scene; nil when the car cannot be built (logged).
function BayScene.new(
	def: VehicleCatalog.VehicleDef,
	options: { plate: string?, guest: boolean?, onSpot: (id: string) -> () }
): Scene?
	local found = BaySpot.get()
	local spot = found or BayScene.FALLBACK
	local ok, result = pcall(function(): Model
		return VehicleBuilder.build(def, {}, { display = true, plate = options.plate } :: any)
	end)
	if not ok then
		log.warn("bay car %s failed: %s", def.id, tostring(result))
		return nil
	end
	local car = result :: Model
	local g = Geometry.layout(def.body)
	local folder = make("Folder", { Name = "PatrolriderBay" })
	if not found then
		prop(
			folder,
			"Floor",
			spot * CFrame.new(0, -0.5, 0),
			Vector3.new(130, 1, 130),
			Color3.fromRGB(60, 62, 66),
			SMOOTH
		)
		prop(folder, "Wall", spot * CFrame.new(0, 14, -40), Vector3.new(130, 30, 1), Color3.fromRGB(36, 38, 42), SMOOTH)
	end
	car:PivotTo(spot * CFrame.new(0, g.chassisY, 0))
	car.Parent = folder
	BayProps.title(folder, spot)
	if found and options.guest then
		BayProps.guest(folder, spot, def.id)
	end
	local bench = make("Folder", { Name = "UnderPanels" }) -- shown while a panel is up

	-- the bay's own wall sign would show through the letters
	local sign = if found then workspace:FindFirstChild("BayTitle", true) else nil
	local signGui = if sign then sign:FindFirstChildOfClass("SurfaceGui") else nil
	if signGui then
		signGui.Enabled = false
	end

	local hinges: { [string]: Hinge } = {}
	local spots: { [string]: BillboardGui } = {}
	local scene = { folder = folder, car = car, spot = spot, spots = spots } :: any

	local function toCar(world: CFrame): CFrame
		return spot:Inverse() * world
	end

	-- Finds the swinging panels again (applyLoadout replaces hood and trunk).
	local function collect()
		local old = hinges
		hinges = {}
		local function add(id: string, main: BasePart, extra: { BasePart }, rear: boolean, vertical: number)
			local parts = { main }
			for _, part in extra do
				table.insert(parts, part)
			end
			local rest: { CFrame } = {}
			for index, part in parts do
				rest[index] = part.CFrame
			end
			local at = toCar(main.CFrame).Position
			local before = old[id]
			hinges[id] = {
				parts = parts,
				rest = rest,
				pivot = spot
					* CFrame.new(at + Vector3.new(0, main.Size.Y / 2, (if rear then 1 else -1) * main.Size.Z / 2)),
				axis = if vertical ~= 0 then Vector3.yAxis else Vector3.xAxis,
				angle = if vertical ~= 0
					then vertical * (BayScene.ANGLES :: any)[id]
					else (if rear then 1 else -1) * (BayScene.ANGLES :: any)[id],
				open = before ~= nil and before.open,
				now = if before then before.now else 0,
			}
		end
		-- a mesh rig stands in its own container; the parts it hides swing along
		local rig = car:FindFirstChild("MeshCar")
		local panels: { [string]: { BasePart } } = {}
		for _, part in car:GetDescendants() do
			if not part:IsA("BasePart") then
				continue
			end
			local id: any = part:GetAttribute("Panel")
			if part.Name == "DoorL" or part.Name == "DoorR" then
				id = if rig then nil else part.Name -- meshes have all doors in one piece
			elseif id ~= "hood" and id ~= "trunk" then
				id = nil
			end
			if id then
				local list = panels[id] or {}
				panels[id] = list
				-- the visible one leads: it sets the hinge line
				table.insert(list, if rig and part:IsDescendantOf(rig) then 1 else #list + 1, part)
			end
		end
		for id, rear in { hood = true, trunk = false } :: { [string]: boolean } do
			local list = panels[id]
			if list then
				add(id, table.remove(list, 1) :: BasePart, list, rear, 0)
			end
		end
		for _, side in { "L", "R" } do
			local list = panels["Door" .. side]
			if list then
				for _, name in { "DoorCard" .. side, "Mirror" .. side } do
					local piece = car:FindFirstChild(name, true)
					if piece and piece:IsA("BasePart") then
						table.insert(list, piece)
					end
				end
				-- opens away from the car
				add("door" .. side, table.remove(list, 1) :: BasePart, list, false, if side == "L" then -1 else 1)
			end
		end
	end

	local function pose(hinge: Hinge)
		local eased = hinge.now * hinge.now * (3 - 2 * hinge.now)
		local swing = hinge.pivot
			* CFrame.fromAxisAngle(hinge.axis, math.rad(hinge.angle) * eased)
			* hinge.pivot:Inverse()
		for index, part in hinge.parts do
			part.CFrame = swing * hinge.rest[index]
		end
	end

	-- Panels back in place before the builder touches the car.
	local function settle()
		for _, hinge in hinges do
			for index, part in hinge.parts do
				if part.Parent then
					part.CFrame = hinge.rest[index]
				end
			end
		end
	end

	function scene.dress(loadout: Types.Loadout, style: { [string]: string }, tuning: { [string]: number })
		settle()
		local done, err = pcall(StyleApply.dress, car, def, loadout, style, tuning)
		if not done then
			log.warn("dressing %s failed: %s", def.id, tostring(err))
		end
		StyleApply.setUnderglow(car, true)
		collect()
		for _, hinge in hinges do
			if hinge.now > 0 then
				pose(hinge)
			end
		end
	end

	-- What lies under a panel, built when it is first lifted (by then the
	-- car wears its final meshes).
	local function fill(id: string, hinge: Hinge)
		local size = hinge.parts[1].Size
		local tray = hinge.rest[1] * CFrame.new(0, 0.03 - size.Y / 2, 0)
		if bench:GetAttribute(id) == true then
			return
		end
		bench:SetAttribute(id, true)
		if id == "hood" then
			BayProps.engine(bench, tray, size)
		elseif id == "trunk" then
			BayProps.trunk(bench, tray, size)
		end
	end

	function scene.setLights(on: boolean)
		local stage = GameConfig.VehicleAttributes.LightStage
		car:SetAttribute(stage, if on then 2 else 0)
		if on and not car:HasTag("EmergencyLights") then
			car:AddTag("EmergencyLights") -- EmergencyLightsController runs the pattern
		end
	end

	function scene.canOpen(id: string): boolean
		return hinges[id] ~= nil
	end
	function scene.isOpen(id: string): boolean
		return hinges[id] ~= nil and hinges[id].open
	end
	function scene.toggle(id: string): boolean
		local still = true
		for _, hinge in hinges do
			still = still and hinge.now == 0
		end
		if still then
			collect() -- a mesh rig may have arrived since
		end
		local hinge = hinges[id]
		if not hinge then
			return false
		end
		hinge.open = not hinge.open
		if hinge.open then
			fill(id, hinge)
		end
		return hinge.open
	end
	function scene.closeAll()
		for _, hinge in hinges do
			hinge.open = false
		end
	end

	function scene.step(dt: number)
		for _, hinge in hinges do
			local goal = if hinge.open then 1 else 0
			if hinge.now ~= goal then
				local move = BayScene.SWING * 0.4 * dt
				hinge.now = if goal > hinge.now then math.min(1, hinge.now + move) else math.max(0, hinge.now - move)
				pose(hinge)
			end
		end
		-- closed again: nothing pokes through the panels
		local up = (hinges.hood ~= nil and hinges.hood.now > 0) or (hinges.trunk ~= nil and hinges.trunk.now > 0)
		local parent = if up then folder else nil
		if bench.Parent ~= parent then
			bench.Parent = parent
		end
	end

	local spotSize = if Layout.viewport().Y < 500 then BayScene.SPOT_SMALL else BayScene.SPOT
	local function hotspot(id: string, icon: string, position: Vector3)
		local holder = prop(
			folder,
			"Spot_" .. id,
			spot * CFrame.new(position),
			Vector3.new(0.2, 0.2, 0.2),
			Theme.Color.White,
			SMOOTH
		)
		holder.Transparency = 1
		local billboard = make("BillboardGui", {
			Name = "Hotspot_" .. id,
			Active = true,
			AlwaysOnTop = true,
			LightInfluence = 0,
			Size = UDim2.fromOffset(spotSize, spotSize), -- pixels: the same target at any distance
			MaxDistance = 60,
			ResetOnSpawn = false,
			Adornee = holder,
		})
		local button = make("TextButton", {
			Name = "Open",
			Text = "",
			AutoButtonColor = false,
			BackgroundColor3 = BayKit.Color.Panel,
			BackgroundTransparency = 0.15,
			BorderSizePixel = 0,
			Size = UDim2.fromScale(1, 1),
			Parent = billboard,
		})
		Components.corner(button, Theme.Radius.s)
		Components.hover(button, Components.stroke(button, Theme.Color.White, 0.35, 2))
		BayIcons.make(icon, spotSize * 0.6, Theme.Color.White, button, 2)
		button.Activated:Connect(function()
			options.onSpot(id)
		end)
		spots[id] = billboard
	end
	local doorZ = g.seatZ - 0.4
	hotspot("doorL", "door", Vector3.new(-g.W / 2 - 0.3, g.belt - 0.3, doorZ))
	hotspot("doorR", "door", Vector3.new(g.W / 2 + 0.3, g.belt - 0.3, doorZ))
	hotspot("hood", "engine", Vector3.new(0, g.fenderTop + 0.7, g.front + 1.6))
	hotspot("trunk", "trunk", Vector3.new(0, g.fenderTop + 0.6, g.rear - 0.9))

	local spotsOn, eyeAt = true, Vector3.new(0, 0, 1)
	local function showSpots()
		-- from straight behind or ahead both sides count
		local side = math.abs(eyeAt.Z) * 0.35
		for id, billboard in spots do
			-- hidden behind the car's own body
			local seen = if id == "hood"
				then eyeAt.Z < 0
				elseif id == "trunk" then eyeAt.Z > 0
				elseif id == "doorL" then eyeAt.X < side
				else eyeAt.X > -side
			billboard.Enabled = spotsOn and seen
		end
	end
	function scene.showSpots(visible: boolean)
		spotsOn = visible
		showSpots()
	end
	-- Shows the hot spots that face the camera; `eye` in the car's own space.
	function scene.look(eye: Vector3)
		eyeAt = eye
		showSpots()
	end

	-- a billboard takes input only under the PlayerGui
	local player = game:GetService("Players").LocalPlayer
	local playerGui = player and player:FindFirstChildOfClass("PlayerGui")
	for _, billboard in spots do
		billboard.Parent = playerGui or folder
	end

	function scene.destroy()
		for _, billboard in spots do
			billboard:Destroy()
		end
		bench:Destroy()
		folder:Destroy()
		if signGui and signGui.Parent then
			signGui.Enabled = true
		end
	end

	folder.Parent = workspace
	return scene :: Scene
end

return BayScene
