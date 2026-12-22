-- Notify toasts by kind (pooled, capped, merged, expiring) and the rank /
-- achievement banners (queued).

return function(t)
	local expect = t.expect
	local UiEnv = t.load("specs/ui/support/UiEnv")

	local function setup()
		local ui = UiEnv.new(
			t,
			{ controllers = { "ProfileController", "AudioController", "NotificationController" }, reducedMotion = true }
		)
		ui.profile()
		return ui, ui.controller("NotificationController")
	end

	local function visible(ui: any): { any }
		local list = {}
		for _, child in ui.find(ui.gui("Notifications"), "Stack"):GetChildren() do
			if child:IsA("Frame") and child.Visible then
				table.insert(list, child)
			end
		end
		return list
	end

	t.it("shows a Notify toast with the kind's accent and tag, then expires it", function()
		local ui = setup()
		local Theme = ui.module("UI/Theme")
		ui.env.receive("Notify", { kind = "success", title = "Warden added to your garage" })
		ui.env.flush()
		local shown = visible(ui)
		expect(#shown).toBe(1)
		expect(ui.find(shown[1], "Title").Text).toBe("Warden added to your garage")
		expect(ui.find(shown[1], "Tag").Text).toBe("DONE")
		expect(ui.find(shown[1], "Strip").BackgroundColor3).toEqual(Theme.Color.Success)
		expect(ui.find(shown[1], "Body").Visible).toBe(false)
		ui.env.advance(0.5, 8)
		expect(#visible(ui)).toBe(0)
	end)

	t.it("caps the stack, recycles the oldest and merges duplicates", function()
		local ui, Notifications = setup()
		for index = 1, 5 do
			ui.env.receive("Notify", { kind = "info", title = "Message " .. index, duration = 10 })
		end
		ui.env.receive("Notify", { kind = "info", title = "Message 5", duration = 10 })
		ui.env.flush()
		local shown = visible(ui)
		expect(#shown).toBe(Notifications.MAX_TOASTS)
		local titles = {}
		for _, frame in shown do
			titles[ui.find(frame, "Title").Text] = true
		end
		expect(titles["Message 5"]).toBe(true)
		expect(titles["Message 1"]).toBeNil()
		expect(Notifications.stats().merged).toBe(1)
		-- nothing is created after Init
		local before = #ui.gui("Notifications"):GetDescendants()
		for index = 1, 10 do
			Notifications.toast({ kind = "warning", title = "w" .. index, body = "b" })
		end
		expect(#ui.gui("Notifications"):GetDescendants()).toBe(before)
	end)

	t.it("turns rank and achievement notifications into queued banners", function()
		local ui, Notifications = setup()
		local banner = ui.find(ui.gui("Notifications"), "Banner")
		ui.env.receive("Notify", { kind = "rank", title = "Promoted to Corporal", body = "New vehicles", duration = 6 })
		ui.env.receive(
			"Notify",
			{ kind = "achievement", title = "First Arrest", body = "Bring your first pursuit to a stop.", duration = 5 }
		)
		ui.env.advance(1 / 60, 2)
		expect(banner.Visible).toBe(true)
		expect(ui.find(banner, "Tag").Text).toBe("PROMOTED")
		expect(ui.find(banner, "Title").Text).toBe("PROMOTED TO CORPORAL")
		expect(#visible(ui)).toBe(0) -- banners are not toasts
		ui.env.advance(0.5, 13)
		expect(banner.Visible).toBe(true)
		expect(ui.find(banner, "Tag").Text).toBe("COMMENDATION")
		expect(ui.find(banner, "Title").Text).toBe("FIRST ARREST")
		ui.env.advance(0.5, 12)
		expect(banner.Visible).toBe(false)
		expect(Notifications.stats().banners).toBe(2)
	end)

	t.it("ignores malformed payloads", function()
		local ui, Notifications = setup()
		ui.env.receive("Notify", nil)
		ui.env.receive("Notify", { kind = "info" })
		ui.env.flush()
		expect(#visible(ui)).toBe(0)
		expect(Notifications.stats().toasts).toBe(0)
		expect(ui.env.errors()).toEqual({})
	end)
end
