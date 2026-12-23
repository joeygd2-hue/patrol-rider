-- Settings screen: one plain list in SettingsDefs order with section jump
-- tabs, a side panel that explains the focused row (value now, default,
-- device hint, RESET TO DEFAULT), touch sizes and the phone fit.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = { "ProfileController", "InputController", "AudioController", "SettingsUiController" }

	local function setup(device: string?)
		local ui = UiEnv.new(t, { controllers = CONTROLLERS, reducedMotion = true })
		ui.profile()
		ui.env.advance(1 / 60, 2)
		if device then
			ui.device(device)
		end
		local Settings = ui.controller("SettingsUiController")
		Settings.open()
		return ui, Settings, ui.gui("Settings")
	end

	t.it("explains every setting in its own words", function()
		local ui = setup()
		local Defs = ui.module("UI/SettingsDefs")
		local seen = {}
		for _, def in Defs.DEFS do
			expect(type(def.help)).toBe("string")
			if #def.help < 30 then
				error(def.key .. " has a short explanation: " .. def.help)
			end
			expect(seen[def.help]).toBe(nil)
			seen[def.help] = true
			expect(Defs.SECTIONS[def.section]).toBeTruthy()
		end
		expect(Defs.text(Defs.get("engineVolume"), 0.75)).toBe("75%")
		expect(Defs.text(Defs.get("radarThreshold"), 25)).toBe("+25")
		expect(Defs.text(Defs.get("speedUnit"), "kph")).toBe("KM/H")
		expect(Defs.text(Defs.get("subtitles"), true)).toBe("ON")
	end)

	t.it("lays every row out in one list, in order, under its section heading", function()
		local ui, Settings, gui = setup()
		local list = ui.find(gui, "List")
		expect(list:IsA("ScrollingFrame")).toBe(true)
		expect(ui.find(gui, "Column1")).toBe(nil)
		local last = -math.huge
		for _, def in Settings.DEFS do
			local row = list:FindFirstChild(def.key)
			expect(row).toBeTruthy()
			expect(row.LayoutOrder > last).toBe(true)
			last = row.LayoutOrder
		end
		for _, text in Settings.SECTIONS do
			expect(list:FindFirstChild("Heading_" .. text)).toBeTruthy()
		end
		-- jump offsets grow section by section and land on headings
		local Rows = ui.module("UI/SettingsRows")
		expect(Settings.sectionOffset(1)).toBe(0)
		local audioRows = 0
		for _, def in Settings.DEFS do
			audioRows += if def.section == 1 then 1 else 0
		end
		expect(audioRows).toBe(7)
		expect(Settings.sectionOffset(2)).toBe(
			Rows.HEADING_HEIGHT + Rows.GAP + audioRows * (Rows.ROW_HEIGHT + Rows.GAP)
		)
		for section = 2, #Settings.SECTIONS do
			expect(Settings.sectionOffset(section) > Settings.sectionOffset(section - 1)).toBe(true)
		end
		ui.click(ui.find(gui, "Section3"))
		expect(list.CanvasPosition.Y).toBe(Settings.sectionOffset(3))
		expect(Settings.getFocused()).toBe("speedUnit")
	end)

	t.it("credits the map data and every recording whose licence asks for it, below the last setting", function()
		local ui, Settings, gui = setup()
		local label = ui.find(gui, "Credits")
		for _, words in { "© OpenStreetMap contributors", "ODbL", "openstreetmap.org/copyright" } do
			expect(string.find(label.Text, words, 1, true) ~= nil).toBe(true)
		end
		local credits = ui.module("Config/AudioCredits")
		expect(#credits >= 1).toBe(true)
		for _, credit in credits do
			for _, part in { credit.title, credit.author, credit.licence, credit.url } do
				expect(string.find(label.Text, part, 1, true) ~= nil).toBe(true)
			end
		end
		local list = ui.find(gui, "List")
		expect(label.Parent).toBe(list)
		for _, def in Settings.DEFS do
			expect(list:FindFirstChild(def.key).LayoutOrder < label.LayoutOrder).toBe(true)
		end
	end)

	t.it("explains the focused row and resets it to its default", function()
		local ui, Settings, gui = setup()
		local panel = ui.find(gui, "Explain")
		-- opening focuses the first row
		expect(Settings.getFocused()).toBe("masterVolume")
		expect(ui.find(panel, "Setting").Text).toBe("MASTER VOLUME")
		expect(ui.find(panel, "Section").Text).toBe("AUDIO")
		-- pressing a control focuses its row and the panel follows the value
		local row = ui.find(gui, "engineVolume")
		ui.click(row:FindFirstChild("Minus"))
		expect(Settings.getFocused()).toBe("engineVolume")
		expect(row:FindFirstChild("FocusBar").Visible).toBe(true)
		expect(ui.find(gui, "masterVolume"):FindFirstChild("FocusBar").Visible).toBe(false)
		expect(ui.find(panel, "Body").Text).toBe(ui.module("UI/SettingsDefs").get("engineVolume").help)
		expect(ui.find(panel, "Current").Text).toBe("75%")
		expect(ui.find(panel, "Default").Text).toBe("80%")
		ui.env.clearFired()
		ui.click(ui.find(panel, "Reset"))
		local Profile = ui.controller("ProfileController")
		expect(Profile.getSetting("engineVolume")).toBeNear(0.8, 1e-9)
		expect(ui.find(panel, "Current").Text).toBe("80%")
		ui.env.advance(0.1, 6)
		local patches = ui.env.fired("UpdateSettings")
		expect(#patches).toBe(1)
		expect(patches[1].args[1].engineVolume).toBeNear(0.8, 1e-9)
		-- toggles and choices explain too; HUD scale defaults to 100%
		ui.click(ui.find(gui, "subtitles"):FindFirstChild("Toggle"))
		expect(ui.find(panel, "Current").Text).toBe("OFF")
		expect(ui.find(panel, "Default").Text).toBe("ON")
		Settings.focus("hudScale")
		expect(ui.find(panel, "Default").Text).toBe("100%")
		expect(ui.env.errors()).toEqual({})
	end)

	t.it("tells each device how to change the row", function()
		local hints = {}
		for _, device in { "keyboard", "gamepad", "touch" } do
			local ui, Settings, gui = setup(device)
			Settings.focus("engineVolume")
			hints[device] = ui.find(gui, "Hint").Text
			expect(#hints[device] > 0).toBe(true)
		end
		expect(hints.keyboard).toContain("CLICK")
		expect(hints.gamepad).toContain("D-PAD")
		expect(hints.touch).toContain("TAP")
	end)

	t.it("keeps every button thumb-sized and fits a phone", function()
		local ui, _, gui = setup("touch")
		local Rows = ui.module("UI/SettingsRows")
		local checked = 0
		for _, item in gui:GetDescendants() do
			if item:IsA("GuiButton") and item.Name ~= "Track" then
				local parent = item.Parent
				local height = item.Size.Y.Offset
				if item.Size.Y.Scale > 0 and parent and parent:IsA("GuiObject") then
					height += item.Size.Y.Scale * parent.Size.Y.Offset
				end
				if height < 44 then
					error(string.format("%s is %d tall", item:GetFullName(), height))
				end
				checked += 1
			end
		end
		expect(checked).toBeGreaterThan(35) -- 19 rows, 4 tabs, RESET, BACK
		expect(Rows.ROW_HEIGHT).toBeGreaterOrEqual(52)
		-- 844 x 390 phone: root ~1612 x 745; shell inset 96, padding 32 / 24
		local contentW = 1612 - 96 - 64
		local contentH = 745 - 96 - 48 - 60
		local listW = contentW * Rows.LIST_SHARE - 12
		local trackW = listW * (1 - Rows.LABEL_SHARE) - (Rows.BUTTON.X + 12) * 2 - 72 - 12 - 8
		expect(trackW).toBeGreaterThan(120)
		local rowsShown = (contentH - Rows.TAB_HEIGHT - 12) / (Rows.ROW_HEIGHT + Rows.GAP)
		expect(rowsShown).toBeGreaterThan(6)
		local panelW = contentW * (1 - Rows.LIST_SHARE) - 12
		expect(panelW).toBeGreaterThan(400)
		local count = #gui:GetDescendants()
		print(string.format("[measure] settings: %d instances, %d buttons", count, checked))
		expect(count).toBeLessThan(700)
	end)
end
