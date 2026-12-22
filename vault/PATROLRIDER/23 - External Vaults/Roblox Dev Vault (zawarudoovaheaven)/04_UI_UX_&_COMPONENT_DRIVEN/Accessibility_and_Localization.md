---
aliases: [Localization, Accessibility, A11y, LocalizationService]
tags:
  - roblox-dev
  - ui/accessibility
type: concept
last_updated: 2026-12-12
status: complete
---
# Accessibility and Localization
> Build UI that works for players with different languages, vision, motor ability and devices: translatable text, scalable layouts, strong contrast, color-independent cues and reduced motion.

Up: [[MOC_UI_UX]]

## Overview
Roblox reaches a global, multi-device audience, so text length, reading direction and input method vary. Localization is handled by the `LocalizationService` and a `LocalizationTable` (or Studio's automatic text capture and translation tools in Creator Dashboard; check current docs for the exact workflow and supported languages). Accessibility is mostly your own design discipline, backed by Roblox settings you should respect.

## How it works
- **Localization tables**: keys map to per-language strings. `TextLabel.AutoLocalize = true` translates automatically, using the player's `LocaleId`. For dynamic text use `Translator:FormatByKey(key, args)` with `{placeholders}` rather than concatenating strings.
- **Locale detection**: `LocalizationService.RobloxLocaleId` and `Player.LocaleId`; `LocalizationService:GetTranslatorForPlayerAsync(player)` returns a translator.
- **Layout resilience**: German and Russian strings can be 30 to 40 percent longer than English; use `AutomaticSize`, wrapping and [[UI_Layouts_and_Constraints]] rather than fixed widths. Check fonts support the script ([[Rich_Text_and_Fonts]]).
- **Contrast and color**: aim for strong text/background contrast; never encode meaning in color alone (add icons, shapes, patterns) for color-blind players.
- **Motion**: provide a reduced-motion setting that shortens or removes non-essential tweens and camera shake ([[UI_Animation_and_Springs]], [[Camera_System]]).
- **Input**: support keyboard, gamepad and touch ([[Input_Handling]]); touch targets must be large ([[Responsive_and_Mobile_UI]]).
- **Chat and user text** must go through filtering ([[Text_Filtering_TextService]]); also see [[Content_Maturity_and_Guidelines]].

## Example
```lua
local LocalizationService = game:GetService("LocalizationService")
local Players = game:GetService("Players")

local player = Players.LocalPlayer
local ok, translator = pcall(function()
	return LocalizationService:GetTranslatorForPlayerAsync(player)
end)

local function t(key: string, args: { [string]: any }?): string
	if ok and translator then
		local success, text = pcall(function()
			return translator:FormatByKey(key, args)
		end)
		if success then return text end
	end
	return key -- fall back to the key so missing strings are visible
end

script.Parent.Text = t("reward.coins", { amount = 500 })
```

## Gotchas and best practices
- Never build sentences by concatenation; word order differs between languages.
- Store settings (text size, reduced motion) in player data ([[DataStoreService]]) and apply on join.
- Test with pseudo-long strings in a storybook ([[UI_Labs_and_Storybooks]]).
- Numbers, dates and currency formats differ by locale; format through a helper.
- Right-to-left support needs testing; check current docs for engine support and your fonts.
- Do not hard-code English text inside images.

## Related
- [[Rich_Text_and_Fonts]] — fonts and markup
- [[Responsive_and_Mobile_UI]] — sizing for touch and small screens
- [[Text_Filtering_TextService]] — filtering user text
- [[Content_Maturity_and_Guidelines]] — policy considerations
- [[UI_Animation_and_Springs]] — motion reduction
