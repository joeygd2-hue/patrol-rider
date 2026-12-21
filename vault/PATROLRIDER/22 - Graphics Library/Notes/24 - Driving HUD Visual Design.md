---
tags: [graphics, ui, hud, driving]
source-types: [official-docs, reference-frames, own-analysis]
licence: own words; Roblox UI curriculum copied in ../Sources/UI/ (CC BY 4.0)
---
# 24 — Driving HUD visual design

> **Takeaway:** A premium driving HUD is **sparse, corner-anchored, translucent-dark, one accent
> colour, one display font, numbers large**. The reference games' garages and HUDs use bold condensed
> type, dark panels with 0.2–0.35 transparency, a saturated accent (Ghost Driver green buy buttons,
> Night Rider yellow/blue chips) and a stats panel with bars. The road must stay visible: nothing in the
> centre third except transient toasts.

## Sources

- Roblox Creator Docs UI curriculum: *Choose an art style*, *Wireframe your layouts*, *Implement designs
  in Studio*; *Create HUD meters*; *Appearance modifiers* — `../Sources/UI/` (CC BY 4.0).
- research/05 §11 (ScreenInsets, UIScale pattern, `UICorner` per-corner radii, `UIStroke`, `UIGradient`
  types, `CanvasGroup`, built-in font families incl. `HighwayGothic`, `Michroma`, `Sarpanch`, `Zekton`,
  `RobotoMono`, `BuilderSans`; no Gotham family file).
- `GAME_DESIGN.md` §8 (HUD layout), reference frames `ghostdriver/trailer_sheet1-2.jpg`,
  `nightrider/trailer_sheet2.jpg` (garage/customisation UI).

## Style tokens (proposal)

| Token | Value |
|---|---|
| Panel | `BackgroundColor3` (12,14,18), `BackgroundTransparency` 0.25, `UICorner` 10 px, `UIStroke` (255,255,255) Transparency 0.85, 1 px |
| Accent (MHP) | (40,140,255) blue; pursuit: (255,60,60); success/money: (60,220,130); warning: (255,190,40) |
| Text primary / secondary | (240,244,250) / (150,160,175) |
| Display font (speed, rank) | `Font.fromName("Sarpanch", Enum.FontWeight.Bold)` or `Michroma` |
| Body font | `BuilderSans` Medium/Bold |
| Numeric (radar, plate) | `RobotoMono` Bold, `BuilderMono` |
| Signs/location | `HighwayGothic` |
| Sizes at 1920×1080 reference (scale with `UIScale`) | speed 96 px, units 22 px, labels 16 px, toast 28 px |
| Motion | 0.18 s `Quad Out` in, 0.12 s out; numbers tween; no bouncing |

## Layout rules

- `ScreenGui.ScreenInsets = CoreUISafeInsets` for interactive HUD, a separate ScreenGui with `None` for
  vignettes/flash overlays.
- Speed cluster bottom-right, radar bottom-centre-left, minimap top/bottom-left, dispatch top-right,
  pursuit bar top-centre (only during pursuit) — per GAME_DESIGN §8.
- Keep a 35 % × 40 % clear zone around screen centre-low (road ahead).
- One `UIScale` at the root: `scale = min(vp.X/1920, vp.Y/1080)`, clamped 0.6–1.25, plus user HUD scale.
- Night readability: panels slightly more opaque at night (0.2) than day (0.3); text stroke
  (`UIStroke` Contextual, 1 px, black 0.6) on world-overlay markers.

## Snippet — panel factory

```lua
local function panel(parent: Instance, size: UDim2, pos: UDim2, anchor: Vector2): Frame
	local f = Instance.new("Frame")
	f.Size, f.Position, f.AnchorPoint = size, pos, anchor
	f.BackgroundColor3 = Color3.fromRGB(12, 14, 18)
	f.BackgroundTransparency = 0.25
	f.BorderSizePixel = 0
	local c = Instance.new("UICorner"); c.CornerRadius = UDim.new(0, 10); c.Parent = f
	local s = Instance.new("UIStroke"); s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Color = Color3.new(1, 1, 1); s.Transparency = 0.85; s.Thickness = 1; s.Parent = f
	local g = Instance.new("UIGradient")
	g.Transparency = NumberSequence.new(0, 0.15); g.Rotation = 90; g.Parent = f
	f.Parent = parent
	return f
end
```

## Common mistakes

- Many fonts and colours; emoji icons; default `TextSize` 8 (Instance.new default — research/05 §17).
- Opaque panels covering the road; HUD scaled by `TextScaled` everywhere (inconsistent sizes).
- Text-heavy toasts at speed (unreadable); prefer icon + number.
- `Font.fromEnum(Enum.Font.Gotham)` (substituted font).

## Apply to PATROLRIDER

- [ ] Create `src/client/UI/Theme.luau` with the tokens above (owner: UI engineer) and use it in every HUD
  component.
- [ ] Replace any `Enum.Font.Gotham*` usage (e.g. `Kit.text`) with `Font.fromName(...)` families.
