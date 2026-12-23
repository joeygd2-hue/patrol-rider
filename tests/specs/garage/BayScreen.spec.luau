-- The customisation bay on the client: opening from the menu side and by
-- driving onto the ring, try-on / buy / save against the remotes, unsaved
-- changes, saved and found builds, the plate, the camera and clean closing.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"NotificationController",
		"BayController",
	}

	local function open(edit: ((profile: any) -> ())?, options: { [string]: any }?): (any, any, any)
		local opts = options or {}
		local ui = UiEnv.new(t, {
			controllers = CONTROLLERS,
			reducedMotion = opts.reducedMotion ~= false,
			viewport = opts.viewport,
		})
		if opts.device then
			ui.device(opts.device)
		end
		ui.profile(edit)
		ui.env.advance(1 / 60, 2)
		local Bay = ui.controller("BayController")
		expect(Bay.open(nil, opts.onClose)).toBe(true)
		ui.env.advance(1 / 60, 2)
		return ui, Bay, ui.gui("Bay")
	end

	local function rich(p: any)
		p.credits = 500000
		p.xp = 500000
	end

	local function tile(ui: any, gui: any, text: string): any
		for _, item in ui.find(gui, "Grid"):GetChildren() do
			local label = item:FindFirstChild("TileName")
			if item:IsA("TextButton") and item.Visible and label and label.Text == text then
				return item
			end
		end
		return nil
	end

	t.it("opens on PERFORMANCE with the car, the title, stats, seven tabs and one lime action", function()
		local ui, Bay, gui = open()
		expect(gui.Enabled).toBe(true)
		expect(ui.find(gui, "PageTitle").Text).toBe("PERFORMANCE")
		expect(ui.find(gui, "Back").Visible).toBe(false)
		expect(ui.find(gui, "Stat_speed"):FindFirstChild("Value").Text).toContain("MPH")
		expect(ui.find(gui, "Stat_brakes"):FindFirstChild("Value").Text).toContain("%")
		for _, id in { "performance", "cosmetic", "paint", "lights", "department", "saved", "find" } do
			expect(ui.find(gui, "Tab_" .. id)).toBeTruthy()
		end
		local folder = ui.env.workspace:FindFirstChild("PatrolriderBay")
		expect(folder:FindFirstChild("sentinel")).toBeTruthy()
		expect(ui.hasText(folder, "CUSTOMIZATION")).toBe(true)
		expect(ui.env.workspace.CurrentCamera.CameraType).toBe(ui.env.roblox.Enum.CameraType.Scriptable)
		Bay.close()
		expect(Bay.isOpen()).toBe(false)
		expect(gui.Enabled).toBe(false)
		expect(ui.env.workspace:FindFirstChild("PatrolriderBay")).toBeNil()
	end)

	t.it("shows stage tiles with their state and previews the change in the stats", function()
		local ui, Bay, gui = open(function(p)
			rich(p)
			p.vehicles.sentinel.parts.engine = 1
			p.vehicles.sentinel.tuning.engine = 1
		end)
		ui.click(tile(ui, gui, "ENGINE"))
		expect(Bay.getEditor().getPage()).toBe("tune_engine")
		expect(ui.find(gui, "Back").Visible).toBe(true)
		expect(tile(ui, gui, "STAGE 1"):FindFirstChild("TileState").Text).toBe("EQUIPPED")
		expect(tile(ui, gui, "STAGE 2"):FindFirstChild("TileState").Text).toContain("$")
		local power = ui.find(gui, "Stat_power"):FindFirstChild("Value")
		local before = power.Text
		ui.click(tile(ui, gui, "STAGE 2"))
		expect(power.Text).never.toBe(before)
		expect(ui.find(gui, "Stat_power"):FindFirstChild("Change", true).Visible).toBe(true)
		expect(ui.find(ui.find(gui, "Action"), "Label").Text).toContain("BUY")
		-- the hood is up while the engine page is open
		expect(Bay.getSession().scene.isOpen("hood")).toBe(true)
		ui.click(ui.find(gui, "Back"))
		expect(Bay.getEditor().getPage()).toBe("performance")
		expect(power.Text).toBe(before) -- the preview is gone
	end)

	t.it("buys a stage with credits only and keeps the draft", function()
		local ui, Bay, gui = open(rich)
		local sent
		ui.env.onInvoke("PurchaseTuning", function(...)
			sent = { ... }
			return true, true
		end)
		ui.click(tile(ui, gui, "BRAKES"))
		ui.click(tile(ui, gui, "STAGE 1"))
		ui.click(ui.find(gui, "Action"))
		expect(sent).toEqual({ "sentinel", "brakes", 1 })
		expect(Bay.getEditor().getDraft().tuning.brakes).toBe(1)
		expect(tile(ui, gui, "STAGE 1"):FindFirstChild("TileState").Text).toBe("EQUIPPED")
	end)

	t.it("does not offer a purchase the player cannot pay or is not ranked for", function()
		local ui, _, gui = open(function(p)
			p.credits = 10
		end)
		local called = false
		ui.env.onInvoke("PurchaseTuning", function()
			called = true
			return true, true
		end)
		ui.click(tile(ui, gui, "ENGINE"))
		ui.click(tile(ui, gui, "STAGE 4"))
		local action = ui.find(gui, "Action")
		expect(action:FindFirstChild("Label").Text).toContain("NEED")
		expect(action.Active).toBe(false)
		expect(called).toBe(false)
	end)

	t.it("fits owned parts to the draft, saves them and warns before leaving unsaved", function()
		local ui, Bay, gui = open(function(p)
			rich(p)
			p.vehicles.sentinel.parts.tires = 2
		end)
		local tuning
		ui.env.onInvoke("SetTuning", function(_, stages)
			tuning = stages
			return true, true
		end)
		ui.click(tile(ui, gui, "TIRES & GRIP"))
		ui.click(tile(ui, gui, "STAGE 2"))
		expect(Bay.getEditor().isDirty()).toBe(true)
		ui.click(ui.find(gui, "Close"))
		expect(Bay.isOpen()).toBe(true)
		expect(ui.find(gui, "Detail").Text).toContain("Not saved")
		ui.click(ui.find(gui, "Action"))
		expect(tuning.tires).toBe(2)
		expect(Bay.getEditor().isDirty()).toBe(false)
		expect(ui.find(ui.find(gui, "Action"), "Label").Text).toBe("TUNING APPLIED!")
		ui.click(ui.find(gui, "Close"))
		expect(Bay.isOpen()).toBe(false)
	end)

	t.it("explains a refused purchase in the panel", function()
		local ui, Bay, gui = open(rich)
		ui.env.onInvoke("PurchaseTuning", function()
			return true, false, "insufficient_funds"
		end)
		ui.click(tile(ui, gui, "WEIGHT"))
		ui.click(tile(ui, gui, "STAGE 1"))
		ui.click(ui.find(gui, "Action"))
		expect(ui.find(gui, "Detail").Text).toBe("Not enough credits.")
		expect(Bay.getEditor().getDraft().tuning.weight).toBeNil()
	end)

	t.it("buys a kit for a style option and applies the style on save", function()
		local ui, Bay, gui = open(rich)
		local bought, style
		ui.env.onInvoke("PurchaseItem", function(id)
			bought = id
			return true, true
		end)
		ui.env.onInvoke("SetStyle", function(_, value)
			style = value
			return true, true
		end)
		ui.click(ui.find(gui, "Tab_cosmetic"))
		ui.click(tile(ui, gui, "CALIPERS"))
		ui.click(tile(ui, gui, "LIME"))
		ui.click(ui.find(gui, "Action"))
		expect(bought).toBe("kit_calipers")
		ui.click(ui.find(gui, "Action"))
		expect(style.caliper).toBe("lime")
		expect(Bay.getEditor().isDirty()).toBe(false)
	end)

	t.it("sets the exhaust sound with sliders: buy the kit once, then every slider is free", function()
		local ui, Bay, gui = open(rich)
		local style, bought
		ui.env.onInvoke("PurchaseItem", function(id)
			bought = id
			ui.profile(function(p)
				rich(p)
				p.items.kit_exhaust = true
			end)
			return true, true
		end)
		ui.env.onInvoke("SetStyle", function(_, value)
			style = value
			return true, true
		end)
		ui.click(tile(ui, gui, "EXHAUST SOUND"))
		local pop = ui.find(gui, "Level_exhaustPop")
		expect(ui.find(pop, "Value").Text).toBe("0 dB")
		ui.click(ui.find(pop, "More"))
		ui.click(ui.find(pop, "More"))
		expect(ui.find(ui.find(gui, "Level_exhaustPop"), "Value").Text).toBe("+2 dB")
		expect(ui.find(ui.find(gui, "Action"), "Label").Text).toContain("BUY")
		ui.click(ui.find(gui, "Action"))
		expect(bought).toBe("kit_exhaust")
		expect(Bay.getEditor().getDraft().style.exhaustPop).toBe("2")
		ui.click(ui.find(ui.find(gui, "Level_exhaustBass"), "Less"))
		expect(Bay.getEditor().getDraft().style.exhaustBass).toBe("-1")
		ui.click(ui.find(gui, "Action"))
		expect(style).toEqual({ exhaustPop = "2", exhaustBass = "-1" })
		ui.click(ui.find(gui, "Back"))
		expect(gui:FindFirstChild("Levels", true)).toBeNil()
		ui.click(tile(ui, gui, "MUFFLER"))
		ui.click(tile(ui, gui, "DELETE"))
		expect(Bay.getEditor().getDraft().style.muffler).toBe("delete")
	end)

	t.it("revs the engine once: up to the limiter, off the throttle, over", function()
		local env = t.newEnv({ side = "client" })
		local BaySounds = env.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BaySounds")
		local throttle, share = BaySounds.revAt(1.2)
		expect(throttle).toBe(1)
		expect(share).toBeGreaterThan(0.95)
		throttle, share = BaySounds.revAt(2)
		expect(throttle).toBe(0)
		expect(share).toBeBetween(0.2, 1)
		expect((BaySounds.revAt(10))).toBeNil()
		local sliders = env.require("StarterPlayer/StarterPlayerScripts/Client/UI/Bay/LevelSliders")
		expect(sliders.valueAt(0, 6)).toBe(-6)
		expect(sliders.valueAt(0.5, 6)).toBe(0)
		expect(sliders.valueAt(0.76, 6)).toBe(3)
		expect(sliders.valueAt(2, 6)).toBe(6)
		expect(sliders.text(3, " dB")).toBe("+3 dB")
	end)

	t.it("tries a paint on, buys it with credits and saves the loadout", function()
		local ui, Bay, gui = open(rich)
		local Customization = ui.module("Config/Customization")
		local bought, applied
		ui.env.onInvoke("PurchaseItem", function(id)
			bought = id
			ui.profile(function(p)
				rich(p)
				p.items[id] = true
			end)
			return true, true
		end)
		ui.env.onInvoke("ApplyLoadout", function(vehicleId, loadout)
			applied = { vehicleId, loadout }
			return true, true
		end)
		ui.click(ui.find(gui, "Tab_paint"))
		ui.click(tile(ui, gui, "PAINT"))
		ui.click(tile(ui, gui, "SIGNAL RED"))
		expect(Bay.getEditor().current().loadout.paint).toBe("paint_red")
		expect(applied).toBeNil()
		ui.click(ui.find(gui, "Action"))
		expect(bought).toBe("paint_red")
		expect(Customization.getItem(bought).price).toBeGreaterThan(0)
		ui.click(ui.find(gui, "Action"))
		expect(applied[1]).toBe("sentinel")
		expect(applied[2].paint).toBe("paint_red")
	end)

	t.it("mixes a body colour with the swatches", function()
		local ui, Bay, gui = open(function(p)
			rich(p)
			p.items.kit_mixer = true
		end)
		ui.click(ui.find(gui, "Tab_paint"))
		ui.click(tile(ui, gui, "COLOR MIXER"))
		ui.click(ui.find(gui, "Swatch_D0202A"))
		expect(Bay.getEditor().getDraft().style.paint).toBe("D0202A")
		-- the doors are white in the stock black and white; the body wears the paint
		local hood = Bay.getSession().scene.car:FindFirstChild("Hood", true)
		expect(hood.Color:ToHex()).toBe("d0202a")
	end)

	t.it("sets the plate through the server and the unit number in the draft", function()
		local ui, Bay, gui = open(rich)
		local sent
		ui.env.onInvoke("SetPlateText", function(id, text)
			sent = { id, text }
			return true, true, "MHP 01"
		end)
		Bay.getEditor().setPage("plateText")
		ui.find(gui, "Field").Text = "MHP 01 TOO LONG"
		ui.click(ui.find(gui, "FieldApply"))
		expect(sent[1]).toBe("sentinel")
		expect(#sent[2]).toBeLessOrEqual(8)
		expect(ui.find(gui, "Detail").Text).toBe("Plate set: MHP 01")
		Bay.getEditor().setPage("unit")
		ui.find(gui, "Field").Text = "12a"
		ui.click(ui.find(gui, "FieldApply"))
		expect(Bay.getEditor().getDraft().style.unit).toBeNil()
		ui.find(gui, "Field").Text = "1204"
		ui.click(ui.find(gui, "FieldApply"))
		expect(Bay.getEditor().getDraft().style.unit).toBe("1204")
	end)

	t.it("saves, shares and deletes builds; deleting asks once more", function()
		local ui, _, gui = open(function(p)
			rich(p)
			p.vehicles.sentinel.builds = {
				{ name = "Night Shift", vehicleId = "sentinel", loadout = {}, tuning = { engine = 1 }, style = {} },
			}
		end)
		local saved, deleted
		ui.env.onInvoke("SaveBuild", function(...)
			saved = { ... }
			return true, true
		end)
		ui.env.onInvoke("ShareBuild", function()
			return true, true, "7K3MQ2ZD"
		end)
		ui.env.onInvoke("DeleteBuild", function(...)
			deleted = { ... }
			return true, true
		end)
		ui.click(ui.find(gui, "Tab_saved"))
		expect(ui.hasText(gui, "Night Shift")).toBe(true)
		ui.find(gui, "Field").Text = "Track Day"
		ui.click(ui.find(gui, "FieldApply"))
		expect(saved).toEqual({ "sentinel", 2, "Track Day" })
		ui.click(ui.find(gui, "Row_share"))
		expect(ui.hasText(gui, "7K3M-Q2ZD")).toBe(true)
		ui.click(ui.find(gui, "Row_delete"))
		expect(deleted).toBeNil()
		ui.click(ui.find(gui, "Row_delete"))
		expect(deleted).toEqual({ "sentinel", 1 })
	end)

	t.it("finds a build by code, shows it on the car and buys what is missing", function()
		local ui, Bay, gui = open(rich)
		local applied
		ui.env.onInvoke("ListBuilds", function()
			return true, true, {}
		end)
		ui.env.onInvoke("FindBuild", function()
			return true,
				true,
				{
					name = "Track Day",
					author = "Officer Two",
					source = "code:7K3MQ2ZD",
					vehicleId = "sentinel",
					loadout = {},
					tuning = { engine = 2 },
					style = {},
				}
		end)
		ui.env.onInvoke("ApplyBuild", function(...)
			applied = { ... }
			return true, true
		end)
		ui.click(ui.find(gui, "Tab_find"))
		ui.find(gui, "Field").Text = "7K3M-Q2ZD"
		ui.click(ui.find(gui, "FieldApply"))
		expect(ui.hasText(gui, "Officer Two")).toBe(true)
		ui.click(ui.find(gui, "Row_view"))
		expect(Bay.getEditor().current().tuning.engine).toBe(2)
		expect(Bay.getEditor().getDraft().tuning.engine).toBeNil()
		ui.click(ui.find(gui, "Row_buy"))
		expect(applied).toEqual({ "sentinel", "code:7K3MQ2ZD", true })
	end)

	t.it("opens every page of the tree for every car without errors", function()
		local ui, Bay, gui = open(rich)
		local Menu = ui.module("UI/Bay/BayMenu")
		local Catalog = ui.module("Config/VehicleCatalog")
		local BayIcons = ui.module("UI/Bay/BayIcons")
		local editor = Bay.getEditor()
		for _, id in Menu.pageIds() do
			local page = Menu.page(id)
			expect(BayIcons.has(page.icon)).toBe(true)
			editor.setPage(id)
			if Menu.fits(Catalog.get("sentinel"), id) then
				expect(ui.find(gui, "PageTitle").Text).toBe(page.title)
				if page.kind == "grid" then
					expect(tile(ui, gui, ui.find(gui, "Tile1"):FindFirstChild("TileName").Text)).toBeTruthy()
				end
			end
		end
		for _, def in Catalog.all() do
			for _, slot in def.slots do
				local reachable = false
				for _, id in Menu.pageIds() do
					reachable = reachable or Menu.page(id).slot == slot
				end
				expect(reachable).toBe(true) -- every slot of every car has a page
			end
		end
	end)

	t.it("swings doors, hood and trunk from the hot spots", function()
		local ui, Bay = open()
		local scene = Bay.getSession().scene
		local door = scene.car:FindFirstChild("DoorL", true)
		local closed = door.CFrame
		ui.click(scene.spots.doorL:FindFirstChild("Open"))
		ui.env.advance(1 / 60, 90)
		expect(scene.isOpen("doorL")).toBe(true)
		expect((door.CFrame.Position - closed.Position).Magnitude).toBeGreaterThan(1)
		-- outwards: away from the car's centre line
		local side = scene.spot:PointToObjectSpace(door.CFrame.Position).X
		expect(side).toBeLessThan(scene.spot:PointToObjectSpace(closed.Position).X)
		expect(Bay.getSession().rig.getShot()).toBe("cabin")
		ui.click(scene.spots.doorL:FindFirstChild("Open"))
		ui.env.advance(1 / 60, 90)
		expect((door.CFrame.Position - closed.Position).Magnitude).toBeLessThan(0.01)
		local hood = scene.car:FindFirstChild("Hood", true)
		local rest = hood.CFrame.Position.Y
		ui.click(scene.spots.hood:FindFirstChild("Open"))
		ui.env.advance(1 / 60, 90)
		expect(hood.CFrame.Position.Y).toBeGreaterThan(rest + 1)
	end)

	t.it("lifts a mesh hood that arrives after the scene, and shows only the spots facing the camera", function()
		local ui, Bay = open()
		local scene = Bay.getSession().scene
		local R = ui.env.roblox
		ui.env.advance(1 / 60, 5)
		expect(scene.spots.trunk.Enabled).toBe(true)
		expect(scene.spots.hood.Enabled).toBe(false)
		scene.look(R.Vector3.new(9, 4, -9))
		expect(scene.spots.hood.Enabled).toBe(true)
		expect(scene.spots.trunk.Enabled).toBe(false)
		expect(scene.spots.doorR.Enabled).toBe(true)
		expect(scene.spots.doorL.Enabled).toBe(false)

		local rig = R.Instance.new("Model")
		rig.Name = "MeshCar"
		local hood = R.Instance.new("MeshPart")
		hood.Name, hood.Size, hood.Anchored = "MeshHood", R.Vector3.new(6, 0.4, 5), true
		hood.CFrame = scene.spot * R.CFrame.new(0, 3, -6)
		hood:SetAttribute("Panel", "hood")
		hood.Parent = rig
		rig.Parent = scene.car
		local before = hood.CFrame.Position
		expect(scene.toggle("doorL")).toBe(false) -- mesh doors are one piece
		expect(scene.toggle("hood")).toBe(true)
		ui.env.advance(1 / 60, 90)
		expect((hood.CFrame.Position - before).Magnitude).toBeGreaterThan(1)
		expect(scene.folder:FindFirstChild("EngineBlock", true)).toBeTruthy()
		scene.toggle("hood")
		ui.env.advance(1 / 60, 200)
		expect((hood.CFrame.Position - before).Magnitude).toBeLessThan(0.01)
		expect(scene.folder:FindFirstChild("EngineBlock", true)).toBeNil()
		Bay.close()
	end)

	t.it("frames the car left of the panel and turns it with a drag", function()
		local ui, Bay = open()
		local BayCamera = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BayCamera")
		local def = ui.module("Config/VehicleCatalog").get("sentinel")
		local Vector3 = ui.env.roblox.Vector3
		for name, shot in BayCamera.SHOTS do
			local target = BayCamera.target(def, shot)
			local distance = if shot.near then shot.distance else shot.distance * def.body.length
			local pose = BayCamera.pose(target, shot.yaw, shot.pitch, distance, shot.fov, 16 / 9, BayCamera.SHIFT)
			local at = pose:PointToObjectSpace(target)
			expect(at.Z).toBeLessThan(0) -- in front of the lens
			expect(at.X).toBeLessThan(0) -- left of the centre
			expect(pose.Position.Y).toBeGreaterThan(0.5)
			if name == "cabin" then
				expect(pose.LookVector:Dot(Vector3.new(0, 0, -1))).toBeGreaterThan(0.85)
			end
		end
		local rig = Bay.getSession().rig
		local before = rig.step(0)
		rig.drag(200, 0)
		ui.env.advance(1 / 60, 60)
		expect((rig.step(0).Position - before.Position).Magnitude).toBeGreaterThan(5)
	end)

	t.describe("drive-in", function()
		local function drive(): (any, any)
			local ui = UiEnv.new(t, { controllers = CONTROLLERS, reducedMotion = true, drive = "sentinel" })
			ui.profile()
			ui.sit()
			ui.env.advance(1 / 60, 5)
			return ui, ui.controller("BayController")
		end
		local function placeSpot(ui: any, position: any)
			local roblox = ui.env.roblox
			local anchor = roblox.Instance.new("Part")
			anchor.Name = "HubAnchor"
			anchor.CFrame = roblox.CFrame.new(position)
			local slot = roblox.Instance.new("Attachment")
			slot:SetAttribute("Slot", "BayCar")
			slot.Parent = anchor
			slot:AddTag(ui.module("Config/WorldConfig").Hub.slotTag)
			anchor.Parent = ui.env.workspace
		end

		t.it("shows another patrol car up on the lift, not on low graphics", function()
			local ui = drive()
			local BayScene = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BayScene")
			local Catalog = ui.module("Config/VehicleCatalog")
			local room = ui.module("Config/WorldConfig").Hub.bay
			placeSpot(ui, ui.env.roblox.Vector3.new(0, 0, 0))
			local BayProps = ui.env.require("StarterPlayer/StarterPlayerScripts/Client/Bay/BayProps")
			for _, id in { "stratos", BayProps.GUESTS[1] } do
				local scene = BayScene.new(Catalog.get(id), { guest = true, onSpot = function() end })
				local car = scene.folder:FindFirstChild("LiftCar")
				expect(car:GetAttribute("CarId") ~= id).toBe(true)
				expect(car:GetAttribute("Backdrop")).toBe(true)
				local at = car.PrimaryPart.CFrame
				expect(math.abs(at.Position.X - room.lift.X)).toBeLessThan(0.01)
				expect(at.Position.Y).toBeGreaterThan(room.lift.Y)
				expect(at.LookVector.Z).toBeLessThan(-0.999) -- nose into the workshop, like the ring's car
				scene.destroy()
			end
			local plain = BayScene.new(Catalog.get("stratos"), { guest = false, onSpot = function() end })
			expect(plain.folder:FindFirstChild("LiftCar")).toBeNil()
			plain.destroy()
		end)

		t.it("asks the server to park the car, opens, and hands the car back on leaving", function()
			local ui, Bay = drive()
			local asked = 0
			ui.env.onInvoke("EnterBay", function()
				asked += 1
				return true, true
			end)
			local chassis = ui.controller("VehicleController").getModel().PrimaryPart
			placeSpot(ui, chassis.CFrame.Position - ui.env.roblox.Vector3.new(0, 2, 0))
			-- taken out on the ring: it has to leave once before the bay reacts
			Bay.watch(100)
			ui.env.flush()
			expect(Bay.isOpen()).toBe(false)
			local home = chassis.CFrame
			chassis.CFrame = home + ui.env.roblox.Vector3.new(0, 0, 60)
			Bay.watch(103)
			chassis.CFrame = home
			Bay.watch(104)
			ui.env.flush()
			expect(asked).toBe(1)
			expect(Bay.isOpen()).toBe(true)
			Bay.close()
			expect(Bay.isOpen()).toBe(false)
			expect(#ui.env.fired("LeaveBay")).toBe(1)
			-- still on the ring: no second opening
			Bay.watch(107)
			ui.env.flush()
			expect(asked).toBe(1)
		end)

		t.it("stays out when the server refuses", function()
			local ui, Bay = drive()
			ui.env.onInvoke("EnterBay", function()
				return true, false, "on_call"
			end)
			expect(Bay.open()).toBe(true)
			ui.env.flush()
			expect(Bay.isOpen()).toBe(false)
			expect(ui.env.workspace:FindFirstChild("PatrolriderBay")).toBeNil()
		end)
	end)
end
