-- Driving HUD readability (Studio, 2026-12-22: panels washed out at midday
-- and the radar head covered the car's rear and plate):
--   * every HUD and radar text keeps Theme.MIN_CONTRAST (4.5:1) over its
--     panels composited on a white sky and on a black night; text that sits
--     straight on the scene is measured against its dark outline
--     (Theme.Outline), which every such label must have;
--   * no widget covers the car's band (HudLayout.CLEAR_*: 35-65 % of the
--     width below 80 % of the height) at 16:9, 16:10, 4:3, 19.5:9 and on
--     phones and tablets, widgets stay on screen and never overlap.

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local CONTROLLERS = {
		"ProfileController",
		"InputController",
		"AudioController",
		"VehicleController",
		"TrafficController",
		"DispatchController",
		"PursuitController",
		"RadarController",
		"HudController",
		"RadarUiController",
		"TouchControlsController",
		"DispatchUiController",
		"PursuitUiController",
		"NotificationController",
	}

	local function driving(device: string?, viewport: any?)
		local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS, viewport = viewport })
		ui.profile()
		ui.env.advance(1 / 60, 2)
		if device then
			ui.device(device)
			expect(ui.controller("InputController").getDevice()).toBe(device)
		end
		ui.sit()
		ui.env.advance(1 / 60, 3)
		return ui
	end

	------------------------------------------------------------------------
	-- contrast
	------------------------------------------------------------------------

	-- Background candidates of one GuiObject: its colour and transparency at
	-- every keypoint of its UIGradient (colour multiplies, alphas multiply).
	local function layer(Color3: any, object: any): { { color: any, t: number } }
		local base, bt = object.BackgroundColor3, object.BackgroundTransparency
		local colors, alphas = { base }, { bt }
		local gradient = object:FindFirstChildOfClass("UIGradient")
		if gradient and gradient.Enabled then
			colors, alphas = {}, {}
			for _, key in gradient.Color.Keypoints do
				local c = key.Value
				table.insert(colors, Color3.new(base.R * c.R, base.G * c.G, base.B * c.B))
			end
			for _, key in gradient.Transparency.Keypoints do
				table.insert(alphas, 1 - (1 - bt) * (1 - key.Value))
			end
		end
		local out = {}
		for _, color in colors do
			for _, alpha in alphas do
				table.insert(out, { color = color, t = alpha })
			end
		end
		return out
	end

	-- Lowest contrast of `label`'s text over its stacked backgrounds, drawn
	-- on `world` (white sky or black night). Returns the ratio.
	local function worstContrast(Theme: any, Color3: any, label: any, world: any): number
		local chain = {}
		local node = label
		while node and not node:IsA("LayerCollector") do
			if node:IsA("GuiObject") and node.BackgroundTransparency < 1 then
				table.insert(chain, 1, node)
			end
			node = node.Parent
		end
		local results = { world }
		for _, object in chain do
			local nextResults = {}
			for _, below in results do
				for _, candidate in layer(Color3, object) do
					table.insert(nextResults, Theme.over(candidate.color, candidate.t, below))
				end
			end
			results = nextResults
		end
		local textColors = { label.TextColor3 }
		local gradient = label:FindFirstChildOfClass("UIGradient")
		if gradient and gradient.Enabled then
			textColors = {}
			for _, key in gradient.Color.Keypoints do
				local c, base = key.Value, label.TextColor3
				table.insert(textColors, Color3.new(base.R * c.R, base.G * c.G, base.B * c.B))
			end
		end
		-- text without a surface: the outline is what surrounds the letters. Only
		-- one that is thick and dark enough counts.
		local outline = label:FindFirstChild("Outline")
		if outline and outline.Thickness >= 1.5 and outline.Transparency <= 0.25 then
			for index, below in results do
				results[index] = Theme.over(outline.Color, outline.Transparency, below)
			end
		end
		local worst = math.huge
		for _, background in results do
			for _, color in textColors do
				local text = Theme.over(color, label.TextTransparency, background)
				worst = math.min(worst, Theme.contrast(text, background))
			end
		end
		return worst
	end

	-- Decorative text that carries no information of its own.
	local DECORATIVE = { Ghost = true }

	local function audit(ui: any, Theme: any, guiName: string, report: { string })
		local white = ui.env.roblox.Color3.new(1, 1, 1)
		local black = ui.env.roblox.Color3.new(0, 0, 0)
		local count = 0
		for _, item in ui.gui(guiName):GetDescendants() do
			if (item:IsA("TextLabel") or item:IsA("TextButton")) and not DECORATIVE[item.Name] then
				if item.TextTransparency < 0.99 and not (item:IsA("TextButton") and item.Text == "") then
					count += 1
					for _, world in { white, black } do
						local ratio = worstContrast(Theme, ui.env.roblox.Color3, item, world)
						if ratio < Theme.MIN_CONTRAST then
							table.insert(
								report,
								string.format(
									"%s over %s: %.2f",
									item:GetFullName(),
									if world == white then "white" else "black",
									ratio
								)
							)
						end
					end
				end
			end
		end
		return count
	end

	t.it("keeps every HUD and radar text at 4.5:1 over its panel on a white sky and a black night", function()
		for _, device in { "keyboard", "touch" } do
			local ui = driving(device)
			local Theme = ui.module("UI/Theme")
			local report = {}
			local count = audit(ui, Theme, "Hud", report) + audit(ui, Theme, "Radar", report)
			expect(count).toBeGreaterThan(40)
			if #report > 0 then
				error(device .. ":\n" .. table.concat(report, "\n"))
			end
		end
	end)

	t.it("keeps dispatch, pursuit and notification text at 4.5:1 too", function()
		for _, device in { "keyboard", "touch" } do
			local ui = driving(device)
			local Theme = ui.module("UI/Theme")
			local report = {}
			local count = audit(ui, Theme, "Dispatch", report)
				+ audit(ui, Theme, "Pursuit", report)
				+ audit(ui, Theme, "Notifications", report)
			expect(count).toBeGreaterThan(40)
			-- every kind of toast, with its own tag colour
			local Notifications = ui.controller("NotificationController")
			for _, kind in { "info", "success", "warning", "error", "reward", "rank", "achievement" } do
				Notifications.toast({ kind = kind, title = "Test " .. kind, body = "Body text" })
				ui.env.advance(1 / 60, 2)
				audit(ui, Theme, "Notifications", report)
			end
			if #report > 0 then
				error(device .. " (" .. #report .. "):\n" .. table.concat(report, "\n"))
			end
		end
	end)

	t.it("lifts every unit-status colour used as HUD text to 4.5:1 on the glass, day and night", function()
		local ui = driving()
		local Theme = ui.module("UI/Theme")
		local roblox = ui.env.roblox
		local night = Theme.over(Theme.Color.Panel, Theme.Transparency.Hud, roblox.Color3.new(0, 0, 0))
		for _, status in { "Available", "EnRoute", "OnScene", "Busy", "Pursuit", "Stop", "Unknown" } do
			local color = Theme.readable(Theme.statusColor(status))
			expect(Theme.contrast(color, Theme.hudWorst())).toBeGreaterOrEqual(Theme.MIN_CONTRAST)
			expect(Theme.contrast(color, night)).toBeGreaterOrEqual(Theme.MIN_CONTRAST)
		end
		-- the live status cell uses the lifted colour
		local status = ui.find(ui.find(ui.gui("Hud"), "Score"), "Status")
		local value = status:FindFirstChild("Value")
		expect(Theme.contrast(value.TextColor3, Theme.hudWorst())).toBeGreaterOrEqual(Theme.MIN_CONTRAST)
	end)

	t.it("keeps the radar digits readable in every theme, day and night", function()
		local ui = driving()
		local Theme = ui.module("UI/Theme")
		local RadarViews = ui.module("UI/RadarViews")
		local digits = ui.find(ui.find(ui.gui("Radar"), "Target"), "Digits")
		local white = ui.env.roblox.Color3.new(1, 1, 1)
		local black = ui.env.roblox.Color3.new(0, 0, 0)
		for _, id in RadarViews.THEME_ORDER do
			for _, night in { false, true } do
				local theme = RadarViews.theme(id, night)
				digits.TextColor3 = theme.digits
				for _, world in { white, black } do
					local ratio = worstContrast(Theme, ui.env.roblox.Color3, digits, world)
					if ratio < Theme.MIN_CONTRAST then
						error(
							string.format(
								"radar %s night=%s over %s: %.2f",
								id,
								tostring(night),
								tostring(world),
								ratio
							)
						)
					end
				end
			end
		end
	end)

	------------------------------------------------------------------------
	-- zones
	------------------------------------------------------------------------

	local SIZES = {
		{ label = "16:9 PC", w = 1920, h = 1080, mode = "default" },
		{ label = "16:10 PC", w = 1920, h = 1200, mode = "default" },
		{ label = "4:3 PC", w = 1920, h = 1440, mode = "default" },
		{ label = "19.5:9 PC", w = 2340, h = 1080, mode = "default" },
		{ label = "21:9 PC", w = 2520, h = 1080, mode = "default" },
		{ label = "19.5:9 phone", w = 1612, h = 745, mode = "touch" },
		{ label = "16:9 phone", w = 1324, h = 745, mode = "touch" },
		{ label = "4:3 tablet", w = 1670, h = 1253, mode = "touch" },
	}

	t.it("keeps the car's band clear and every zone on screen and apart at every aspect", function()
		local ui = UiEnv.new(t, { controllers = { "InputController" } })
		local HudLayout = ui.module("UI/HudLayout")
		for _, size in SIZES do
			local zones = HudLayout.zones(size.w, size.h, size.mode)
			local clear = HudLayout.clearRect(size.w, size.h)
			for index, zone in zones do
				local where = size.label .. " " .. zone.name
				if zone.x < 0 or zone.y < 0 or zone.x + zone.w > size.w or zone.y + zone.h > size.h then
					error(where .. " leaves the screen")
				end
				if HudLayout.overlaps(zone, clear) then
					error(
						string.format(
							"%s covers the car's band (%.0f..%.0f x %.0f..%.0f)",
							where,
							zone.x,
							zone.x + zone.w,
							zone.y,
							zone.y + zone.h
						)
					)
				end
				for other = index + 1, #zones do
					if HudLayout.overlaps(zone, zones[other]) then
						error(where .. " overlaps " .. zones[other].name)
					end
				end
				-- shrunk widgets stay readable
				expect(zone.scale).toBeGreaterOrEqual(0.5)
			end
			if size.mode == "touch" then
				-- transcript (~130) + offer card (~210) + gap, at the zone's scale
				local dispatch = HudLayout.zone(size.w, size.h, "touch", "Dispatch")
				if dispatch.h < 340 * dispatch.scale then
					error(string.format("%s dispatch zone is %.0f tall", size.label, dispatch.h))
				end
			end
		end
	end)

	local function visualRect(item: any, width: number, height: number)
		local fit = item:FindFirstChild("FitScale")
		local scale = if fit then fit.Scale else 1
		local w, h = item.Size.X.Offset * scale, item.Size.Y.Offset * scale
		local ax = item.Position.X.Scale * width + item.Position.X.Offset
		local ay = item.Position.Y.Scale * height + item.Position.Y.Offset
		return { x = ax - item.AnchorPoint.X * w, y = ay - item.AnchorPoint.Y * h, w = w, h = h }
	end

	t.it("places the live speedometer, credits and radar head in their zones on PC and phone", function()
		for _, case in
			{
				{ device = "keyboard", viewport = nil, mode = "default" },
				{ device = "touch", viewport = { 844, 390 }, mode = "touch" },
			}
		do
			local ui = UiEnv.new(t, { drive = "sentinel", controllers = CONTROLLERS })
			if case.viewport then
				ui.env.workspace.CurrentCamera.ViewportSize =
					ui.env.roblox.Vector2.new(case.viewport[1], case.viewport[2])
			end
			ui.profile()
			ui.env.advance(1 / 60, 2)
			ui.device(case.device)
			ui.sit()
			ui.env.advance(1 / 60, 3)
			local HudLayout = ui.module("UI/HudLayout")
			local size = HudLayout.rootSize()
			if case.mode == "touch" then
				expect(size.X).toBeNear(1612, 2)
				expect(size.Y).toBeNear(745, 2)
			end
			local clear = HudLayout.clearRect(size.X, size.Y)
			local placed = {
				Cluster = ui.find(ui.gui("Hud"), "SpeedCluster"),
				Money = ui.find(ui.gui("Hud"), "Money"),
				Radar = ui.find(ui.gui("Radar"), "Radar"),
				StopPrompt = ui.find(ui.gui("Radar"), "StopPrompt"),
			}
			if case.mode == "touch" then
				-- the dispatch column moves left of the touch buttons, scaled
				placed.Dispatch = ui.find(ui.gui("Dispatch"), "DispatchColumn")
			end
			for name, item in placed do
				local zone = HudLayout.zone(size.X, size.Y, case.mode, name)
				local rect = visualRect(item, size.X, size.Y)
				-- within the pixel rounding of UDim offsets
				expect(rect.x).toBeNear(zone.x, 0.5)
				expect(rect.y).toBeNear(zone.y, 0.5)
				expect(rect.w).toBeNear(zone.w, 1e-3)
				expect(HudLayout.overlaps(rect, clear)).toBe(false)
			end
			if case.mode == "touch" then
				-- MENU beside the minimap, thumb-sized
				local menu = ui.find(ui.gui("TouchControls"), "Menu")
				local zone = HudLayout.zone(size.X, size.Y, "touch", "MenuButton")
				local rect = visualRect(menu, size.X, size.Y)
				expect(rect.x).toBeNear(zone.x, 0.5)
				expect(rect.y).toBeNear(zone.y, 0.5)
				expect(rect.w).toBeGreaterOrEqual(44)
			end
			expect(ui.env.errors()).toEqual({})
		end
	end)
end
