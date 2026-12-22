---
aliases: [Studio plugins, Plugin API, DockWidgetPluginGui]
tags:
  - roblox-dev
  - toolchain/studio
type: concept
last_updated: 2026-12-12
status: complete
---
# Studio Plugins Development
> A Studio plugin is a Luau script running in the Studio environment with the `plugin` object, letting you add toolbars, dockable widgets, tools and automation to the editor.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Plugins are saved as local files or published to the Creator Store, and they execute with elevated access compared with game scripts: they can read and change the DataModel in edit mode, create UI in dock widgets, and respond to selection and input. The main surface is the `Plugin` object (available as the `plugin` global) with `CreateToolbar`, `CreateDockWidgetPluginGui`, `Activate`, `GetMouse` and settings storage. Plugins are written like other Luau code ([[Luau_Language_Overview]]) but run in a distinct security context; check current docs for permissions, since some operations require user approval.

## How it works
- **Toolbar and buttons**: `plugin:CreateToolbar("Name")` then `toolbar:CreateButton(id, tooltip, icon, text)`. Button `Click` toggles your tool or widget.
- **DockWidgets**: `plugin:CreateDockWidgetPluginGui(id, DockWidgetPluginGuiInfo.new(...))` gives a panel you fill with ordinary GUI objects ([[GUI_Fundamentals]], [[UI_Layouts_and_Constraints]]). UI libraries such as [[React_Lua]] and [[Fusion]] work here, and several plugins are built with them.
- **Undo/redo**: wrap edits with `ChangeHistoryService:SetWaypoint` or the recording API so users can undo your changes; mutating without waypoints is a common complaint.
- **Selection**: the `Selection` service reads and sets the selected instances; `plugin:Activate(true)` and `plugin:GetMouse()` support interactive tools.
- **Persistence**: `plugin:GetSetting` / `SetSetting` store small JSON-friendly values across sessions.
- **Lifecycle**: `plugin.Unloading` fires before reload; clean connections ([[Cleanup_Libraries]]) and destroy widgets.
- Develop with [[Rojo]] using a `.rbxm` plugin project and `rojo build -o plugin.rbxm`, or place the output in Studio's plugins folder.

## Example
```lua
--!strict
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local Selection = game:GetService("Selection")

local toolbar = plugin:CreateToolbar("Utilities")
local button = toolbar:CreateButton("GroupSel", "Group selection", "", "Group")

button.Click:Connect(function()
	local selected = Selection:Get()
	if #selected == 0 then return end

	local recording = ChangeHistoryService:TryBeginRecording("Group selection")
	local model = Instance.new("Model")
	model.Name = "Group"
	model.Parent = selected[1].Parent
	for _, inst in selected do
		inst.Parent = model
	end
	Selection:Set({ model })
	if recording then
		ChangeHistoryService:FinishRecording(recording, Enum.FinishRecordingOperation.Commit)
	end
end)
```

## Gotchas and best practices
- Check `RunService:IsEdit()` before mutating, since plugins also run during Play Solo contexts.
- Never trust arbitrary plugins: they can read and modify everything in the place, so review sources, as with [[Backdoors_and_Malicious_Models]].
- Handle theme colours through `settings().Studio.Theme` so widgets look right in dark and light themes.
- Keep heavy operations off the main loop with the [[Task_Library]]; long synchronous scans freeze Studio.
- Version your settings keys; stored values persist across plugin updates.
- Test with plugin reloads and with multiple places open.
- Publishing and monetizing plugins follows Creator Store rules ([[Content_Maturity_and_Guidelines]]).

## Related
- [[GUI_Fundamentals]] — building widget content.
- [[React_Lua]] — popular for plugin UI.
- [[Rojo]] — develop plugins from files.
- [[Studio_vs_Filesystem_Workflow]] — plugins that bridge the two.
- [[Backdoors_and_Malicious_Models]] — why plugin trust matters.
