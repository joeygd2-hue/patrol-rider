---
aliases: [RichText, Fonts, TextScaled]
tags:
  - roblox-dev
  - ui/text
type: api
last_updated: 2026-12-12
status: complete
---
# Rich Text and Fonts
> RichText enables inline markup in text labels, Font objects select family, weight and style, and TextBounds/TextService help you measure text instead of guessing.

Up: [[MOC_UI_UX]]

## Overview
Text rendering on `TextLabel`, `TextButton` and `TextBox` has three levels of control: plain properties (`TextSize`, `TextColor3`), `RichText = true` markup tags, and the `FontFace` property using a `Font` object (family, weight, style). Text appearing in-game must be filtered when it comes from users ([[Text_Filtering_TextService]]).

## How it works
- **RichText tags**: `<b>`, `<i>`, `<u>`, `<s>`, `<font color="#ff0000" size="20">`, `<stroke>`, `<uppercase>`, `<smallcaps>`, `<br/>`, comments. Escape `<`, `>`, `&` in dynamic strings with entities (`&lt;`, `&gt;`, `&amp;`) to avoid breaking markup or injection.
- **FontFace**: `Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)`. The legacy `Font` enum still works; prefer FontFace.
- **TextScaled / TextWrapped**: `TextScaled` fits text to the box, ignoring `TextSize`; pair with `UITextSizeConstraint` ([[UI_Layouts_and_Constraints]]) to cap range.
- **Measuring**: `TextBounds` is the rendered size; `TextService:GetTextBoundsAsync(params)` measures arbitrary text before creating UI.
- **TextBox**: `PlaceholderText`, `ClearTextOnFocus`, `FocusLost` event with `enterPressed`. Server must validate and filter submitted text ([[Server_Validation]]).
- **Localization**: `AutoLocalize` ties text to translation tables ([[Accessibility_and_Localization]]).

## Example
```lua
local function colorize(text: string, hex: string): string
	local safe = text:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	return `<font color="{hex}">{safe}</font>`
end

local label = script.Parent :: TextLabel
label.RichText = true
label.FontFace = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
label.Text = `Reward: {colorize("500 Coins", "#FFD34D")} <b>unlocked</b>`
```

## Gotchas and best practices
- `TextScaled` can force very small text on phones; set a minimum with a text size constraint and test [[Responsive_and_Mobile_UI]].
- RichText parses on every text change; with `RichText = true` malformed tags show as raw text. Build strings with [[String_Interpolation]] helpers and escape user input.
- Do not use RichText for user chat unless filtered and escaped.
- Long strings with auto-size layouts re-measure; avoid per-frame text updates, update on value change ([[Custom_HUD_Design]]).
- Number formatting (K, M suffix) belongs in a formatter function, not the label ([[String_Library_and_Patterns]]).
- Check contrast between text and background ([[Accessibility_and_Localization]]).

## Related
- [[Text_Filtering_TextService]] — mandatory for user-generated text
- [[Accessibility_and_Localization]] — size, contrast, translation
- [[String_Interpolation]] — building markup
- [[Server_Validation]] — handling TextBox submissions
- [[Custom_HUD_Design]] — number formatting in HUDs
