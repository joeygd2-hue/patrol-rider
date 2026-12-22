--!strict
--[[
	GarageUiController — the motor pool and customization screen.

		browse      tier tabs, vehicle cards (ACTIVE / OWNED / price / rank gate),
		            a turning ViewportFrame preview built by
		            VehicleBuilder.build(def, loadout, { display = true }),
		            stat bars with live deltas against the active vehicle, spec
		            lines, BUY (PurchaseVehicle) / SET AS ACTIVE (SelectVehicle)
		customize   slot tabs, items with price / rank / pass / owned state;
		            picking an item previews it at once and adds unowned items
		            to the cart; BUY & APPLY buys the cart (PurchaseItem each)
		            then saves the loadout (ApplyLoadout); REVERT ALL; plate
		            text (SetPlateText, filtered by the server)

	Every purchase and save goes through the garage remotes; the server
	decides, the screen only reports the outcome. Remote calls run in their
	own threads; `busy` blocks double submits.

		GarageUiController.open(onClose?) / .close() / .isOpen()
		GarageUiController.selectVehicle(id); .setTier(n); .customize()
		GarageUiController.pickItem(itemId); .checkout(); .revert()
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Customization = require(Shared.Config.Customization)
local Log = require(Shared.Core.Log)
local Net = require(Shared.Core.Net)
local RankMath = require(Shared.Progression.RankMath)
local Types = require(Shared.Types)
local VehicleBuilder = require(Shared.Vehicle.VehicleBuilder)
local VehicleCatalog = require(Shared.Config.VehicleCatalog)

local UI = script.Parent.Parent:WaitForChild("UI")
local Components = require(UI.Components)
local Format = require(UI.Format)
local GarageViews = require(UI.GarageViews)
local MenuViews = require(UI.MenuViews)
local Motion = require(UI.Motion)
local Theme = require(UI.Theme)

local AudioController = require(script.Parent.AudioController)
local InputController = require(script.Parent.InputController)
local ProfileController = require(script.Parent.ProfileController)

local log = Log.scope("Garage")

local GarageUiController = { Priority = 85 }

GarageUiController.SPIN_RATE = 0.25 -- radians per second of the preview turntable

local Color = Theme.Color

local ERROR_TEXT: { [string]: string } = {
	insufficient_funds = "Not enough credits.",
	locked = "Your rank is too low for this yet.",
	owned = "You already own this.",
	not_owned = "You need to own this vehicle first.",
	pass_required = "This needs a game pass.",
	busy = "Still working on the last request.",
	no_profile = "Your profile is still loading.",
	unknown_item = "That item no longer exists.",
	unknown_vehicle = "That vehicle no longer exists.",
}

local gui: ScreenGui? = nil
local shell: MenuViews.Shell? = nil
local view: GarageViews.View? = nil
local isOpen = false
local onCloseCallback: (() -> ())? = nil
local tier = 1
local selectedId = VehicleCatalog.starterIds[1]
local mode = "browse"
local slotId: string? = nil
local draft: Types.Loadout = {}
local cart: { string } = {}
local busy = false
local preview: Model? = nil
local previewKey = ""
local spin = 0
local slotIds: { string } = {}
local itemIds: { string? } = {}

local function errorText(code: any): string
	if type(code) == "string" then
		return ERROR_TEXT[code] or ("Request failed (" .. code .. ").")
	end
	return "No answer from the server. Try again."
end

local function profile(): Types.PublicProfile?
	return ProfileController.get()
end

local function owns(id: string): boolean
	local p = profile()
	return p ~= nil and p.vehicles[id] ~= nil
end

local function ownsItem(itemId: string): boolean
	local p = profile()
	local item = Customization.getItem(itemId)
	return item ~= nil and (item.price == 0 or (p ~= nil and p.items[itemId] == true))
end

local function setMessage(text: string, color: Color3?)
	local v = view
	if v then
		v.message.Text = text
		v.message.TextColor3 = color or Color.Warning
	end
end

local function loadoutFor(id: string): Types.Loadout
	local p = profile()
	local def = VehicleCatalog.get(id)
	if p and p.vehicles[id] then
		return table.clone(p.vehicles[id].loadout)
	end
	return if def then Customization.defaultLoadout(def) else {}
end

--------------------------------------------------------------------------
-- Preview
--------------------------------------------------------------------------

local function fitCamera(model: Model)
	local v = view
	if not v then
		return
	end
	local ok, cframe, size = pcall(function(): (CFrame, Vector3)
		return model:GetBoundingBox()
	end)
	local centre = if ok then cframe.Position else Vector3.new(0, 3, 0)
	local radius = if ok then size.Magnitude * 0.5 else 12
	local distance = radius / math.tan(math.rad(v.camera.FieldOfView * 0.5)) * 1.08
	local direction = Vector3.new(1, 0.42, 1.15).Unit
	v.camera.CFrame = CFrame.lookAt(centre + direction * distance, centre)
end

local function rebuildPreview(id: string, loadout: Types.Loadout)
	local v = view
	local def = VehicleCatalog.get(id)
	if not v or not def then
		return
	end
	local key = id
	for slot, item in loadout do
		key ..= "|" .. slot .. "=" .. item
	end
	if key == previewKey and preview and preview.Parent then
		return
	end
	previewKey = key
	local old = preview
	if old and old:GetAttribute("VehicleId") == id then
		-- same body: apply the loadout in place (cheaper than a rebuild)
		local ok = pcall(VehicleBuilder.applyLoadout, old, def, loadout)
		if ok then
			return
		end
	end
	if old then
		old:Destroy()
		preview = nil
	end
	local p = profile()
	local plate = if p and p.vehicles[id] then p.vehicles[id].plate else nil
	local ok, result = pcall(VehicleBuilder.build, def, loadout, { display = true, plate = plate } :: any)
	if not ok then
		log.warn("preview of %s failed: %s", id, tostring(result))
		return
	end
	local model = result :: Model
	model:SetAttribute("VehicleId", id)
	model:PivotTo(CFrame.Angles(0, spin, 0))
	model.Parent = v.viewport
	preview = model
	fitCamera(model)
end

--------------------------------------------------------------------------
-- Rendering
--------------------------------------------------------------------------

local function cardTag(def: VehicleCatalog.VehicleDef, p: Types.PublicProfile?): (string, Color3)
	if p and p.activeVehicle == def.id then
		return "ACTIVE", Color.Accent
	elseif p and p.vehicles[def.id] then
		return "OWNED", Color.Success
	elseif p and p.rank < def.unlockRank then
		return "RANK " .. def.unlockRank, Color.TextFaint
	end
	return if def.price > 0 then Format.credits(def.price) else "FREE", Color.Text
end

local function renderCards()
	local v = view
	if not v then
		return
	end
	local p = profile()
	for index, button in v.tiers do
		button.BackgroundColor3 = if index == tier then Color.Accent else Color.Panel
		button.BackgroundTransparency = if index == tier then 0.1 else 0.55
	end
	for _, def in VehicleCatalog.all() do
		local card = v.cards[def.id]
		card.button.Visible = def.tier == tier
		card.name.Text = string.upper(def.name)
		card.detail.Text = string.format("%s  ·  %s", string.upper(def.class), GarageViews.TIER_NAMES[def.tier] or "")
		local text, color = cardTag(def, p)
		card.tag.Text = text
		card.tag.TextColor3 = color
		local selected = def.id == selectedId
		card.button.BackgroundColor3 = if selected then Color.Accent else Color.PanelRaised
		card.button.BackgroundTransparency = if selected then 0.55 else 0.35
	end
end

local function renderDetails()
	local v = view
	local def = VehicleCatalog.get(selectedId)
	if not v or not def then
		return
	end
	local p = profile()
	v.name.Text = string.upper(def.name)
	v.class.Text =
		string.format("%s  ·  TIER %d %s", string.upper(def.class), def.tier, GarageViews.TIER_NAMES[def.tier] or "")
	v.blurb.Text = def.description
	local active = if p then VehicleCatalog.get(p.activeVehicle) else nil
	for _, stat in GarageViews.STATS do
		local row = v.stats[stat.key]
		local value = (def.display :: any)[stat.key] :: number
		row.bar.set(value / 10)
		row.value.Text = tostring(value) .. "/10"
		local delta = if active and active.id ~= def.id then value - (active.display :: any)[stat.key] else 0
		row.delta.Text = if delta > 0 then "+" .. delta elseif delta < 0 then tostring(delta) else ""
		row.delta.TextColor3 = if delta > 0 then Color.Success else Color.Pursuit
		row.bar.set(value / 10, if delta > 0 then Color.Success elseif delta < 0 then Color.Warning else Color.Accent)
	end
	local unit = Format.unit(ProfileController.getSetting("speedUnit"))
	v.specs.Text = string.format(
		"TOP SPEED   %s %s\nPOWER       %d HP  ·  %s\n0-60 MPH    %.1f s",
		Format.speed(def.topSpeed, unit),
		Format.unitLabel(unit),
		def.power,
		def.drivetrain,
		def.zeroToSixty
	)
	local owned = p ~= nil and p.vehicles[def.id] ~= nil
	local locked = p ~= nil and p.rank < def.unlockRank
	local affordable = p ~= nil and p.credits >= def.price
	if owned then
		v.gate.Text = if p and p.activeVehicle == def.id then "ACTIVE VEHICLE" else "OWNED"
		v.gate.TextColor3 = Color.Success
	elseif locked then
		v.gate.Text = "REQUIRES " .. string.upper(RankMath.title(def.unlockRank))
		v.gate.TextColor3 = Color.TextDim
	else
		v.gate.Text = if def.price > 0 then Format.credits(def.price) else "FREE"
		v.gate.TextColor3 = if affordable then Color.Text else Color.Pursuit
	end
	v.buy.Visible = not owned
	v.buy.Active = not locked and affordable and not busy
	v.buy.BackgroundTransparency = if v.buy.Active then 0.05 else 0.6
	Components.setButton(v.buy, if locked then "LOCKED" else "BUY  " .. Format.credits(def.price))
	v.selectButton.Visible = owned and p ~= nil and p.activeVehicle ~= def.id
	v.customize.Visible = owned
end

local function renderCustom()
	local v = view
	local def = VehicleCatalog.get(selectedId)
	if not v or not def then
		return
	end
	local p = profile()
	table.clear(slotIds)
	for _, slot in Customization.slots do
		if table.find(def.slots, slot.id) then
			table.insert(slotIds, slot.id)
		end
	end
	if slotId == nil or not table.find(slotIds, slotId) then
		slotId = slotIds[1]
	end
	for index, tab in v.slotTabs do
		local id = slotIds[index]
		tab.Visible = id ~= nil
		if id then
			local name = id
			for _, slot in Customization.slots do
				if slot.id == id then
					name = slot.name
				end
			end
			Components.setButton(tab, string.upper(name))
			tab.BackgroundColor3 = if id == slotId then Color.Accent else Color.Panel
			tab.BackgroundTransparency = if id == slotId then 0.1 else 0.55
		end
	end
	local list = if slotId then Customization.itemsForSlot(slotId, def) else {}
	for index, row in v.items do
		local item = list[index]
		itemIds[index] = if item then item.id else nil
		row.button.Visible = item ~= nil
		if item then
			row.name.Text = item.name
			row.price.Text = if item.price > 0 then Format.credits(item.price) else "FREE"
			local equipped = slotId ~= nil and draft[slotId] == item.id
			local state = ""
			if equipped then
				state = "EQUIPPED"
			elseif ownsItem(item.id) then
				state = "OWNED"
			elseif item.passKey and not (p and p.passes[item.passKey]) then
				state = "PASS"
			elseif p and p.rank < item.unlockRank then
				state = "RANK " .. item.unlockRank
			end
			row.state.Text = state
			row.state.TextColor3 = if equipped then Color.Accent else Color.TextDim
			row.button.BackgroundColor3 = if equipped then Color.Accent else Color.PanelRaised
			row.button.BackgroundTransparency = if equipped then 0.6 else 0.4
		end
	end
	local total = 0
	for index, row in v.cart do
		local itemId = cart[index]
		local item = if itemId then Customization.getItem(itemId) else nil
		row.frame.Visible = item ~= nil
		if item then
			row.name.Text = item.name
			row.price.Text = Format.credits(item.price)
		end
	end
	for _, itemId in cart do
		local item = Customization.getItem(itemId)
		if item then
			total += item.price
		end
	end
	v.cartTotal.Text = if #cart > 0 then "TOTAL  " .. Format.credits(total) else "CART EMPTY"
	v.cartTotal.TextColor3 = if p and total > p.credits then Color.Pursuit else Color.Text
	Components.setButton(v.checkout, if #cart > 0 then "BUY & APPLY" else "APPLY")
end

-- Redraws the whole screen.
function GarageUiController.refresh()
	local v = view
	local p = profile()
	if not v then
		return
	end
	v.credits.Text = if p then Format.credits(p.credits) else ""
	renderCards()
	renderDetails()
	v.detailPanel.Visible = mode == "browse"
	v.customPanel.Visible = mode == "custom"
	if mode == "custom" then
		renderCustom()
	end
	rebuildPreview(selectedId, if mode == "custom" then draft else loadoutFor(selectedId))
end

--------------------------------------------------------------------------
-- Actions
--------------------------------------------------------------------------

function GarageUiController.setTier(value: number)
	tier = math.clamp(value, 1, 5)
	for _, def in VehicleCatalog.all() do
		if def.tier == tier then
			selectedId = def.id
			break
		end
	end
	mode = "browse"
	AudioController.playUi("click")
	GarageUiController.refresh()
end

function GarageUiController.selectVehicle(id: string)
	local def = VehicleCatalog.get(id)
	if not def then
		return
	end
	selectedId = id
	tier = def.tier
	mode = "browse"
	setMessage("")
	AudioController.playUi("click")
	GarageUiController.refresh()
end

local function call(remote: string, ...: any): (boolean, any, any)
	local ok, accepted, detail = Net.call(remote, ...)
	return ok and accepted == true, detail, accepted
end

local function runBusy(work: () -> ())
	if busy then
		return
	end
	busy = true
	task.spawn(function()
		local ok, err = pcall(work)
		busy = false
		if not ok then
			log.warn("garage action failed: %s", tostring(err))
		end
		GarageUiController.refresh()
	end)
end

function GarageUiController.buy()
	local id = selectedId
	runBusy(function()
		local ok, code = call("PurchaseVehicle", id)
		if ok then
			AudioController.playUi("purchase")
			setMessage("Added to your garage.", Color.Success)
		else
			AudioController.playUi("error")
			setMessage(errorText(code))
		end
	end)
end

function GarageUiController.makeActive()
	local id = selectedId
	runBusy(function()
		local ok, code = call("SelectVehicle", id)
		AudioController.playUi(if ok then "confirm" else "error")
		setMessage(if ok then "Active vehicle set." else errorText(code), if ok then Color.Success else nil)
	end)
end

function GarageUiController.customize()
	if not owns(selectedId) then
		return
	end
	mode = "custom"
	draft = loadoutFor(selectedId)
	table.clear(cart)
	setMessage("")
	GarageUiController.refresh()
end

function GarageUiController.setSlot(id: string)
	slotId = id
	AudioController.playUi("click")
	GarageUiController.refresh()
end

-- Previews an item and puts it in the cart when it still has to be bought.
function GarageUiController.pickItem(itemId: string)
	local item = Customization.getItem(itemId)
	if not item or mode ~= "custom" then
		return
	end
	draft[item.slot] = item.id
	for index = #cart, 1, -1 do
		local existing = Customization.getItem(cart[index])
		if existing and existing.slot == item.slot then
			table.remove(cart, index)
		end
	end
	if not ownsItem(item.id) then
		table.insert(cart, item.id)
	end
	AudioController.playUi("click")
	GarageUiController.refresh()
end

function GarageUiController.revert()
	draft = loadoutFor(selectedId)
	table.clear(cart)
	setMessage("")
	GarageUiController.refresh()
end

-- Buys everything in the cart, then saves the loadout.
function GarageUiController.checkout()
	local id = selectedId
	local loadout = table.clone(draft)
	runBusy(function()
		while #cart > 0 do
			local itemId = cart[1]
			local ok, code = call("PurchaseItem", itemId)
			if not ok and code ~= "owned" then
				AudioController.playUi("error")
				setMessage(errorText(code))
				return
			end
			table.remove(cart, 1)
		end
		local ok, code = call("ApplyLoadout", id, loadout)
		AudioController.playUi(if ok then "purchase" else "error")
		setMessage(if ok then "Loadout saved." else errorText(code), if ok then Color.Success else nil)
	end)
end

function GarageUiController.setPlate(text: string)
	local id = selectedId
	runBusy(function()
		local ok, detail = call("SetPlateText", id, string.sub(text, 1, 8))
		if ok then
			AudioController.playUi("confirm")
			setMessage("Plate set: " .. tostring(detail), Color.Success)
		else
			AudioController.playUi("error")
			setMessage(errorText(detail))
		end
	end)
end

function GarageUiController.isOpen(): boolean
	return isOpen
end

function GarageUiController.getSelected(): string
	return selectedId
end

function GarageUiController.getCart(): { string }
	return table.clone(cart)
end

function GarageUiController.getDraft(): Types.Loadout
	return table.clone(draft)
end

-- Opens the garage on the active vehicle. `onClose` runs when Back is pressed.
function GarageUiController.open(onClose: (() -> ())?)
	local screen = gui
	if not screen then
		return
	end
	onCloseCallback = onClose
	isOpen = true
	local p = profile()
	if p and VehicleCatalog.get(p.activeVehicle) then
		selectedId = p.activeVehicle
	end
	tier = (VehicleCatalog.get(selectedId) :: VehicleCatalog.VehicleDef).tier
	mode = "browse"
	setMessage("")
	screen.Enabled = true
	GarageUiController.refresh()
	local v = view
	if v and InputController.getDevice() == "gamepad" then
		GuiService.SelectedObject = v.cards[selectedId].button
	end
end

-- Closes the garage (no callback).
function GarageUiController.close()
	local screen = gui
	if screen and isOpen then
		isOpen = false
		screen.Enabled = false
		local model = preview
		if model then
			model:Destroy()
			preview = nil
			previewKey = ""
		end
	end
end

function GarageUiController.Init(_self: any)
	local screen, root = Components.screen("Garage", { order = 52, enabled = false })
	gui = screen
	local page = MenuViews.screenShell(root, "Garage", "MOTOR POOL")
	page.frame.Visible = true
	shell = page
	local ids: { string } = {}
	for _, def in VehicleCatalog.all() do
		table.insert(ids, def.id)
	end
	view = GarageViews.build(page.content, ids)
end

function GarageUiController.Start(_self: any)
	local v = view :: GarageViews.View
	local page = shell :: MenuViews.Shell
	page.back.Activated:Connect(function()
		if mode == "custom" then
			mode = "browse"
			GarageUiController.refresh()
			return
		end
		GarageUiController.close()
		local callback = onCloseCallback
		if callback then
			callback()
		end
	end)
	for index, button in v.tiers do
		button.Activated:Connect(function()
			GarageUiController.setTier(index)
		end)
	end
	for id, card in v.cards do
		card.button.Activated:Connect(function()
			GarageUiController.selectVehicle(id)
		end)
	end
	v.buy.Activated:Connect(GarageUiController.buy)
	v.selectButton.Activated:Connect(GarageUiController.makeActive)
	v.customize.Activated:Connect(GarageUiController.customize)
	for index, tab in v.slotTabs do
		tab.Activated:Connect(function()
			local id = slotIds[index]
			if id then
				GarageUiController.setSlot(id)
			end
		end)
	end
	for index, row in v.items do
		row.button.Activated:Connect(function()
			local id = itemIds[index]
			if id then
				GarageUiController.pickItem(id)
			end
		end)
	end
	v.checkout.Activated:Connect(GarageUiController.checkout)
	v.revert.Activated:Connect(GarageUiController.revert)
	v.doneCustom.Activated:Connect(function()
		mode = "browse"
		GarageUiController.refresh()
	end)
	v.plateApply.Activated:Connect(function()
		GarageUiController.setPlate(v.plateBox.Text)
	end)
	ProfileController.Changed:Connect(function()
		if isOpen then
			GarageUiController.refresh()
		end
	end)
	RunService.PreRender:Connect(function(dt: number)
		local model = preview
		if not isOpen or not model or Motion.reduced() then
			return
		end
		spin = (spin + dt * GarageUiController.SPIN_RATE) % (2 * math.pi)
		model:PivotTo(CFrame.Angles(0, spin, 0))
	end)
end

return GarageUiController
