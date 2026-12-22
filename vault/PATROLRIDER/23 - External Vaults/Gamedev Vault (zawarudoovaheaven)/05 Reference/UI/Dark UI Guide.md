---
tags: [reference, ui]
created: 2026-10-31
---
# Dark Fantasy UI Guide
> [!info] What this is
> Research for a dark-fantasy action game's UI. It covers how Elden Ring, Dark Souls, Sekiro and the Souls-style Roblox games handle UI, what works and what doesn't, a review of reference UIs, and a recommended direction with Roblox build rules. Companion to [[Katana Animation Guide]].

## 1. What the Souls games get right
- **Quiet HUD.** Elden Ring shows only the HP/FP/stamina bars, the equipped items and a cardinal-only compass. The bars appear when they matter, near enemies. The lack of UI puts the focus on the world ([UX Collective](https://uxdesign.cc/the-ux-and-ui-of-elden-ring-42036ad0e24c)).
- **The world guides you, not markers.** Landmarks, the grace light and player-placed map pins replace quest arrows. Ghost of Tsushima does the same with wind and animals ([There Is No Sleep](https://thereisnosleep.bearblog.dev/the-best-huds-in-gaming/)).
- **Big, rare, centred moments.** "YOU DIED", "GREAT ENEMY FELLED" and boss names are huge, centred, slow to fade, in one serif font on a single dark band. They work because nothing else on screen looks like them.
- **Boss bar:** wide and thin, bottom centre, with the boss name above it in a small serif. Damage shows as a lagging "chip" segment that drains after the hit.
- **Lore in item text.** Short italic flavour paragraphs under item stats make the inventory a place where the story lives.
- **One restrained palette:** near-black translucent panels, thin warm-grey or gold lines, one serif typeface family, colour only where it means something (HP red, FP blue, stamina green/gold).

## 2. What they get wrong (avoid these)
- **Low contrast and tiny text.** The stat screens are dense columns of small numbers. Red and blue stat changes are hard to read on the dark gradient, and the text is unreadable from a couch ([UX Collective](https://uxdesign.cc/the-ux-and-ui-of-elden-ring-42036ad0e24c)). On a **phone** this is far worse.
- **Pop-ups that block play.** Item-pickup banners and "this door won't open" messages must be dismissed and stop control. Put them at the side and auto-dismiss them.
- **Half-locked menus.** In Dark Souls you can walk with the menu open but not attack, so players switch weapons, half-close the menu and die ([wurb](https://www.wurb.com/stack/archives/6774)). Either lock everything or nothing, and show the state clearly.
- **Icons you can't read.** Item effects are hidden behind filters, and the icons don't tell you what they do ([Kotaku](https://kotaku.com/elden-ring-ui-ux-user-experience-interface-fromsoftware-<id>)). Always show a one-line effect summary.
- **No onboarding.** That's fine for a Souls game but wrong for an MMO with new players every day. Keep the HUD minimal, but give clear quest text and hints.
- The opposite failure is the "Ubisoft" HUD full of prompts and markers. The parody mock-up of Elden Ring in that style shows why it kills mood ([Automaton](https://automaton-media.com/en/news/<id>-10432/)).

## 3. Related styles worth stealing from
- **Sekiro (ink):** brush-stroke shapes, black and red only, kanji as decoration. Very strong for a katana game.
- **Diegetic / holographic (Dead Space, SAO, Solo Leveling):** the UI exists in the world as a floating window. In SAO it's part of the fiction: the menu *is* the game's system ([Road to VR](https://roadtovr.com/sword-art-online-inspired-quest-pro-game/)). Lesson from SAO in VR: deep 2D menus are slow in real-time combat, so combat actions must never sit behind a menu.
- **NieR / Persona:** fast menus with strong typography and motion. Menus are a place you enjoy being.

## 4. Review of reference UIs
| Ref | What works | What doesn't / watch out |
|---|---|---|
| **Gothic MMO HUD** (inventory + codex + dialogue, silver filigree) | One frame language everywhere (silver filigree, dark translucent fill). Boss bar top centre. Centred WARNING banner with a countdown. Lore-style NPC dialogue. Party list left, server info right. | **Everything is open at once.** Five panels compete, so there's no hierarchy. Text is tiny (unreadable on phone). Filigree on every panel stops being special. |
| **"Choose 1 of 3 blessings" cards** | Clear choice screen: banner on top (POWER INCREASE), equal cards, icon, star rank, short text. Great for level-up perks. | The three cards are identical, so a rarity colour/glow should separate them. The description text is small. |
| **YOU DIED + server list** | The death panel is short and has one button. Server rows are scannable (name, region, players, uptime, difficulty). | YOU DIED should **own the screen** (centre, everything else faded). Here it shares space with menus. |
| **"DANGERED" minimal HUD** (grid backgrounds) | **Closest to Souls:** HP/stamina/mana stacked bottom centre, 3 ability slots, party bars left, one vertical meter right, a big rare warning banner. Lots of empty screen. | The horned skull caps on the HP bar are busy; keep ornaments at the ends only. Make sure the 3 bar colours differ in **brightness**, not just hue (colour-blind players). |
| **Filigree bar frame** | Perfect **9-slice** asset: ornate ends, plain stretchable middle. | Slice so the leaves never stretch. Export at 2× for crisp edges. |
| **Ashen Overture inventory** | Big italic serif side tabs (-Profile- -Inventory- -Stats-) with a curved bracket. **Blurred world behind the menu.** Mood is excellent. | Item tiles are text-only (no icons), so scanning is slow. The heavy white frame overpowers its own content. |
| **Ashen Overture title** | Monochrome, one strong logo, chains for motion, slow sparkles. Confident and minimal. | Nothing; this is the bar for a title screen. |
| **Silver icon set** | Consistent frame, single-colour white silhouettes. Easy to recolour by rarity. | The beige pattern fill looks parchment/cozy. On dark panels use a darker fill or none. |
| **Video: ink weapon wheel** | Brush-stroke radial menu, red selected slice, kanji centre, weapon art on each slice. Hold a key, flick, release. **Perfect for katana/weapon swap.** | 8 slices max. On mobile it needs a hold-and-drag variant. The kanji must be correct (get it checked). |
| **Video: Christmas shop** | Juice: panel pops in, hover glow, purchase burst, currency counter ticking up. | Glossy simulator look, the **opposite** of a dark, serious mood. Take the *motion*, not the style. |
| **Video: AURA avatar editor** | Dark glass panels angled in 3D around the character on a lit platform. Clean modern type, clear hierarchy. Great for **character creation**. | Sci-fi/modern; needs its own frame and fonts to fit a fantasy world. |
| **Video: Solo Leveling status window** | Floating holographic panel in the world with glowing blue corners. Instantly reads "anime system window". | Blue holo on a bright sky gets washed out. Needs a dark backing and bloom. |

## 6. Style sheet (example draft)
| Token | Value | Use |
|---|---|---|
| Panel | `#0E1012` at 80-88% opacity | all windows |
| Panel line | `#C9CDD2` 1-2 px, filigree in silver | frames, dividers |
| Text | `#E8E6E1` body, `#9A9EA4` secondary | ≥ 4.5:1 contrast on the panel |
| Accent (green) | `#7FBF7A` (hover/focus/selected), `#4E8A55` (fill) | the system colour |
| HP / Stamina / Mana | `#C8423A` / `#D9B45A` / `#4A78D0` | different *brightness* too |
| Rarity | grey · green `#6FC36B` · blue `#5B9BFF` · purple `#B07CFF` · gold `#E3B85A` · red `#E0554B` | item frame glow |
| Danger | `#E0554B` on black band | warnings |
- **Fonts (built into Roblox, checked in Studio):**
  - Titles: `Garamond` / `Bodoni` / `Fantasy` / `Antique`.
  - Fancy one-offs: `Fondamento` (calligraphic) or `GrenzeGotisch` (blackletter, big titles only).
  - Body/lore: `Merriweather` (readable serif).
  - System windows: `Michroma` / `Jura` / `TitilliumWeb`.
  - Max 2 families per screen.
- **Motion:** open 0.18-0.25 s ease-out (scale 0.96→1 + fade); close 0.12 s; hover 0.08 s. Big banners fade in 0.6 s, hold 2 s, fade out 1 s. Counters tick up. Nothing bounces (bouncing is simulator style).

## 7. Roblox build rules
- **Layout:**
  - Scale-based sizes with `UIAspectRatioConstraint` and `AnchorPoint` for centring.
  - `ScreenGui.ScreenInsets = CoreUISafeInsets` so notches and the Roblox top bar don't cover anything.
- **Phone first:**
  - Touch targets ≥ 44 px.
  - `TextScaled` + `UITextSizeConstraint` (min ~14), or fixed sizes per breakpoint.
  - Test at 1334×750 and at 1920×1080.
- **Frames:**
  - 9-slice (`ScaleType = Slice`, `SliceCenter`) for every panel/bar frame, so one image serves every size ([Roblox docs](https://create.roblox.com/docs/ui/9-slice)).
  - Put icons on sprite sheets with `ImageRectOffset`/`ImageRectSize` to keep the asset count down.
- **Legibility:** use a `UIStroke` (1 px, black, 0.5 transparency) or a soft shadow on text over the world.
- **Menu backdrop:**
  - A `BlurEffect`/`DepthOfFieldEffect` in Lighting while a menu is open (this blurs the world, not the UI), plus a slight darkening.
  - An MMO can't pause, so either lock combat while a menu is open or keep the menu side-docked. Never half-lock.
- **World-space windows** (system window, AURA-style panels): a `SurfaceGui` on a part in front of the camera, `LightInfluence = 0`, with a dark backing for contrast.
- **Fading groups:** use `CanvasGroup` for fading whole windows. Use it sparingly, because each one renders to its own texture.
- **Notifications:** queue them on one side, auto-dismiss after 3-4 s, and don't block input.
- **Gamepad/keyboard:** `ContextActionService`, a visible focus state (the accent colour) and selection groups.

## 8. Build order (proposal)
1. The style sheet and the 9-slice frame/bar assets: panel, bar, button, slot, banner.
2. HUD: HP/stamina/mana bottom centre, 3-4 skill slots, party bars left, the enemy bar over the enemy.
3. Big moments: the danger banner, enemy slain, and the death screen.
4. The ink weapon wheel (katana / future weapons).
5. The system window: status, inventory and the item lore panel.
6. Level-up "choose 1 of 3" cards, then character creation (AURA-style).

## Sources
- [UX Collective: The UX and UI of Elden Ring](https://uxdesign.cc/the-ux-and-ui-of-elden-ring-42036ad0e24c)
- [wurb: Dark Souls UI Thoughts](https://www.wurb.com/stack/archives/6774)
- [Kotaku: Elden Ring UI debate](https://kotaku.com/elden-ring-ui-ux-user-experience-interface-fromsoftware-<id>)
- [Automaton: Elden Ring "Ubisoft" UI mock-up](https://automaton-media.com/en/news/<id>-10432/)
- [There Is No Sleep: The best HUDs in gaming](https://thereisnosleep.bearblog.dev/the-best-huds-in-gaming/)
- [Road to VR: SAO-style UI on Quest Pro](https://roadtovr.com/sword-art-online-inspired-quest-pro-game/)
- [Roblox docs: 9-slice design](https://create.roblox.com/docs/ui/9-slice)
- Roblox `Enum.Font` list, checked live in Studio 2026-10-31.

