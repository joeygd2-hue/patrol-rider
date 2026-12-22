---
tags: [reference, ui, billboard, interaction, roblox]
created: 2026-11-13
updated: 2026-11-13
---
# Ave Item Pickup Prompt Breakdown

> [!info] What this is
> A community UI file is one **item pickup prompt**: a dark glass **[E] Pick Up / ???** card on a BillboardGui, sitting on an invisible placeholder Part. It's a custom look for a ProximityPrompt. **No scripts, no images, no animations**: the whole look is built from transparency, UIGradient fades and thin strokes. 15 instances. Related: Persona Character UI Breakdown (the other billboard prompt study) · [[Studded Cartoon UI Style|UI Style]] · [[Roblox File and Studio Tricks]]

## Instance tree
```
Part "Part"  (1×1×2, Transparency 1, NOT anchored, CanCollide on, pos -34.5, 3.6, -144)
└─ BillboardGui  (Size {3.5,0},{1.2,0} studs, MaxDistance inf, AlwaysOnTop off, LightInfluence 1, Adornee nil)
   └─ ImageButton "Pick Up"   whole card; Image empty; full size, centred
      ├─ UICorner (6 px)
      ├─ UIStroke  › UIGradient (disabled) + UIGradient (enabled)
      ├─ UIGradient            ← fades the card background
      ├─ TextLabel "Button"    the key cap, Text "E"
      │  ├─ UIStroke › 2 UIGradients (both enabled)
      │  ├─ UICorner (6 px)
      │  ├─ UIGradient          ← fades the key cap AND the letter
      │  └─ Frame "Cooldown"    bottom half of the cap, white @ 0.9 transparency
      │     └─ UICorner (6 px)
      ├─ TextLabel "Pick up"   action text "Pick Up"
      │  └─ UIGradient          ← grey-to-white text sheen
      └─ TextLabel "Item Name" item text "???"
         └─ UIGradient
```

## Layout (3.5 × 1.2 studs, about 3:1)
```
┌──────────────────────────────────────────┐
│  ┌──────┐                                │
│  │      │      Pick Up      (RobotoMono)  │ ← y 0.35
│  │  E   │      ???          (Italic, 50%) │ ← y 0.60
│  │▓▓▓▓▓▓│ ← Cooldown fill (bottom half)   │
│  └──────┘                                │
└──────────────────────────────────────────┘
  x 0.05–0.30     text x 0.35–0.85, left aligned
```

| Element | Size (scale) | Position / Anchor | Look |
|---|---|---|---|
| Card `Pick Up` (ImageButton) | 1 × 1 | 0.5, 0.5 / 0.5, 0.5 | black bg @ **0.9** transparency, no border, corner 6 px |
| Key `Button` | 0.25 × 0.7 (≈0.88 × 0.84 studs, near square) | 0.05, 0.5 / 0, 0.5 | black bg @ 0.9, "E" white, SourceSansPro Regular, TextScaled |
| `Cooldown` | 1 × 0.5 of the key | 0.5, 1 / 0.5, 1 (bottom-centre) | white bg @ 0.9, corner 6 px |
| `Pick up` | 0.5 × 0.25 | 0.6, 0.35 / 0.5, 0.5 | white, **RobotoMono** Regular, TextScaled, left |
| `Item Name` | 0.5 × 0.25 | 0.6, 0.6 / 0.5, 0.5 | white, SourceSansPro **Italic**, TextTransparency **0.5**, left |

The two text rows touch (0.225–0.475 and 0.475–0.725), so action + name read as one block.

## The gradient tricks (this is the whole style)
All gradients are white (no colour change) except the text sheen. They only change **transparency**.

| Gradient on | Rotation | Transparency keys | Effect |
|---|---|---|---|
| Card | 90 | 0 → **1**, 1 → 0 | card is invisible at the top, solid (0.9) at the bottom: a soft dark pool that fades up |
| Card stroke (enabled one) | 90 | 0 → 1, 1 → 0 | white rim only shows along the bottom and fades up the sides |
| Card stroke (disabled one) | 90 | 0 → 1, 0.4 → 0.65, 1 → 0 | an alternative curve kept switched off |
| Key cap | 90 | 0 → 1, **0.4 → 0.65**, 1 → 0 | cap and the "E" fade in from the top; the 0.4 key holds it faint longer, then it firms up |
| Key stroke | 90 | same 3-key curve | rim matches the cap fade |
| Both text labels | **−90** | flat 0 (opaque) | colour only: **#7E7E7E at the bottom → white at the top**, a cheap metal/sheen look |

- **Rotation 90 = keypoint 0 at the top.** Rotation −90 flips it, so keypoint 0 sits at the bottom.
- A UIGradient on a TextLabel affects **the text and the background together**. That's why the "E" fades with its cap.
- A UIGradient on a parent does **not** reach its children: the card fade doesn't touch the key or the labels.

## Stroke settings (new-style UIStroke)
- Thickness **0.01** with `StrokeSizingMode = ScaledSize`: the stroke scales with the element, so the billboard stays crisp at any distance instead of a fixed pixel line.
- `BorderStrokePosition = Inner` + `BorderOffset {0,-3}`: the rim is drawn **inside**, 3 px in from the edge, like an inset bevel line.
- Colour white, Transparency **0.7**, LineJoinMode Round, ApplyStrokeMode Border.

## Tricks worth stealing
1. **Glass card with zero images:** black @ 0.9 + top-to-bottom transparency fade + a faint inset white rim. Reads as modern/minimal and needs no uploads.
2. **Fade the top, keep the bottom:** everything is heavier at the bottom, so the card looks lit from below and sits on the item.
3. **Cooldown frame = hold-progress fill.** It's a white @ 0.9 slab anchored bottom-centre. Tween its `Size.Y` from 0 → 1 while E is held (or from 1 → 0 for a cooldown). Anchor at the bottom so it fills upward.
4. **Text sheen with a 2-stop colour gradient** (grey bottom → white top) instead of a stroke.
5. **Font mix:** monospace verb (RobotoMono) over italic name (SourceSansPro Italic @ 50%): the action reads like a UI tag, the item name is secondary.
6. **"???" placeholder:** shows an unknown item until discovered (good for an index/collection game): swap to the real name once collected.

## Problems in the file (fix before use)
- **Part is unanchored with CanCollide on**: it will fall in Play. It's only a holder. Anchor it, or put the BillboardGui on the real item and delete the Part.
- **Clicks won't work as built.** BillboardGui input only works when the BillboardGui lives in **PlayerGui** with `Adornee` set. In Workspace the ImageButton is visual only. Also its `Active` is false.
- **Two UIGradients under one UIStroke / one TextLabel**: Roblox applies only one gradient per parent. On the card stroke one is disabled (fine); on the key stroke both are enabled, so which one wins isn't defined. Delete the extra.
- **Names clash:** the ImageButton is `Pick Up` and the label is `Pick up`. Rename (`Card`, `Key`, `Action`, `ItemName`, `HoldFill`) before scripting.
- **MaxDistance inf + AlwaysOnTop off:** the card shows from across the map and hides behind walls. For a pickup, use MaxDistance about 10–15 and let a ProximityPrompt decide when to show it.
- **LightInfluence 1:** the card gets darker at night or indoors. Set 0 for a UI that always reads the same.
- `TextSize 14` is ignored (TextScaled is on everywhere).
- Key letter is hard-coded "E": on gamepad/phone it should read from the prompt (ButtonX, or a tap icon).

## How to wire it (recommended)
1. Put a `ProximityPrompt` on each item: `Style = Custom`, `KeyboardKeyCode = E`, `HoldDuration` ~0.3–0.5, `ActionText = "Pick Up"`, `ObjectText = item name`, `MaxActivationDistance` ~8.
2. Client LocalScript: `ProximityPromptService.PromptShown` → clone this card into `PlayerGui` as a BillboardGui with `Adornee = prompt.Parent`, fill `Action`/`ItemName` from the prompt, set the key text from `inputType`.
3. `PromptButtonHoldBegan` → tween `HoldFill.Size.Y` 0 → 1 over `HoldDuration`; `HoldEnded` → snap back. `PromptHidden` → fade out and destroy.
4. Pop-in: tween the BillboardGui Size from 0.9× to 1× with a fade (~0.12 s).
5. Server: `prompt.Triggered` → check distance and ownership, give the item, destroy or respawn it. Never trust the client for the pickup.

## How it was read
`lune run <tools>\gui_dump.luau <file>` for layout, colours, fonts and gradients. A short extra Lune walk for UICorner radius, stroke position/offset, text transparency, Active and tags (no attributes or tags in the file). `imgmap.py` found no images. Not rendered in Studio (Studio was in Play on a test place); the diagram above is from the numbers.
