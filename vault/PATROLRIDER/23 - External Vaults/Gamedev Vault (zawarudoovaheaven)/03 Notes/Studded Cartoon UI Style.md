---
tags: [ui, style]
updated: 2026-10-28
---
# Studded Cartoon UI Style

**Status: Used but unverified** (a house style used in several simulator-style prototypes; no player testing).

A bright "simulator" UI look: thick outlines, studs, saturated colour per window.

- Font **FredokaOne**, white text, thick black outline (UIStroke 2.5 to 3).
- Windows: green studded header with the title on the left, red square **X**, dark grey studded body, thick black border.
- Buttons: bright green (or blue/purple), darker same-hue border, top-lit gradient, studs, squish on press.
- Item cards: tier-colour gradient, black outline, big icon, name, yellow value.
- Section titles like `-- PASSES --` in yellow; side tabs are icon + outlined label.
- Text never under 13 px before UIScale; window header colour matches its HUD button colour; close X is true red (a `Danger` colour), not the pink "buy" colour; unavailable Robux buttons are grey "???"; item cards are tinted by rarity; HUD side buttons use one fixed text size.
- HUD = labelled icon tiles (about 78 px, glyph + label, red badge) in 2x2 grids on both sides; currency rows (badge + big number + green plus); upgrades as a bottom bar of cards (icon, NAME, level and stat, price button).
- Store = one scrolling page with yellow `-- SECTION --` titles, banners (BEST VALUE pack, VIP FOREVER), side icon tabs and a GIFTS button; Rebirth = "NOW" green rows to "AFTER" orange rows; Index = tier art card, silhouette cards and a detail pane; Time Rewards = coloured gift tiles with a timer or READY.
- Studs: square and packed tight (never round), white tile tinted with `ImageColor3`, about 0.85 x the cell size.
- Emoji glyph gotchas when using emoji as placeholder icons: one book emoji renders as a flat square (use the open-book one); some arrows and crown symbols do not render (use the emoji versions).
- Icons: generated icon sets matched the target look far better than Blender renders did; keep one prompt style across the set.
- Lighting that suits this look: bright warm afternoon sun, long soft shadows, clean saturated colour, almost no glow (bloom around 0.3, neon only on small accents); a sound for every action.
