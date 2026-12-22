---
tags: [roblox, research, monetization]
updated: 2026-10-28
---
# Roblox Monetization

## Revenue streams (official)
| Method | What it is | Dev share |
|---|---|---|
| Developer products | **Repeatable** purchases: currency, boosts, potions, skips. Usually the biggest earner in simulators. | 70% |
| Game passes | One-time perks: 2× money, VIP, extra storage, auto-collect | 70% (10% affiliate when selling another creator's pass) |
| Subscriptions | Monthly perks | not stated |
| Private servers | Paid servers for friend groups | — |
| Paid access | Entry fee in Robux or local currency | — |
| Creator rewards | Automatic payouts when Active Spenders engage with your game (engagement-based) | automatic |
| Avatar items in-game | Sell UGC directly inside your game | — |
| Rewarded video ads | 6–30s videos players opt into for a reward | — |
| Immersive ads | Billboards, portals, video in your world | — |

## Cashing out (DevEx)
- *(As researched Dec 2026 — verify current figures.)*
- **$0.0038 per Robux** (about 263 Robux = $1) for Robux earned since 5 Sep 2025; $0.0035 before that
- **$0.0054 per Robux** on qualifying spend by age-verified US 18+ players in eligible "novel" R15 games (since 8 Jun 2026)
- Minimum **30,000 Robux** (about $114); age 13+, government ID, Tipalti tax form; under-18 developers need parental consent
- Rough math: a player spends 1,000 R$ on your pass → you get 700 R$ → **about $2.66**

## What works (from the hits)
- Sell **speed and convenience** (2× growth, auto-collect, skip timers) and **luck boosts**
- Restock skips and instant rare purchases during FOMO moments (events)
- Base shields and extra slots (protection = loss aversion)
- Benchmark payer conversion is 2–5% of players
- ⚠️ Overly pay-to-win design gets backlash (Polygon criticized Steal a Brainrot for it)

## Rules you must follow: paid random items
Any random outcome bought with Robux (eggs, crates, spins, luck boosts, pity systems):
- Show **exact odds totaling 100%** before purchase (a labeled "Info" pop-up for long lists)
- Luck boosts must show their numerical effect and update the displayed odds while active
- Check `PolicyService:GetPolicyInfoForPlayerAsync()` → if `ArePaidRandomItemsRestricted`, offer an alternative (direct purchase, fixed order, free path, or hide it)
- Respect `IsPaidItemTradingAllowed`
