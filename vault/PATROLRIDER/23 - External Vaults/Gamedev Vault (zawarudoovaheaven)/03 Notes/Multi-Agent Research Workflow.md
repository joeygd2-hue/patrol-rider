---
tags: [note, workflow, subagents]
updated: 2026-12-10
---
# Multi-Agent Research Workflow

**Status: Tested** (run once on a real game-study task; the numbers below are from that run).

How to study a reference game or topic by splitting the work across cheap parallel agents, then synthesising with one strong model and finishing with a fresh critic. Companion to [[Subagent Critic Loop]].

## Steps
1. **Vault first:** read [[00 Home]], the latest session note and the one reference hub relevant to the topic. Run one web search to get the real name of the thing and the best guide URLs.
2. **Split by question, one agent each, run in parallel (background):**

   | Agent | Model | Scope | Output |
   |---|---|---|---|
   | Loop + economy | midrange model | loop, stats, rarities, prices, meta stats | `research/01 Loop and economy (raw).md` |
   | UI | lightweight model | HUD, menus, reveal animations, controls | `research/02 UI (raw).md` |
   | Map + engagement | midrange model | zones, layout, events, return triggers | `research/03 Map and engagement (raw).md` |

   Each prompt gives starting URLs, the exact scope, "tag every fact `[src: url]`, flag CONFLICT/UNVERIFIED, no invention", and the file path to write.
3. **Synthesis (one strong model, main session):** one study note (how it works, UI, map, why it works, weak spots) plus one adaptation design note (mapping table, loop, numbers, priorities, open questions).
4. **Critic (one fresh strong-model agent):** fact-checks the study against the raw files and reviews the design note; fix every MUST finding.
5. **Log:** session note, project note, Home "Now" list, Reference Index.

## Lessons
- Guide sites disagree on gates and prices (silent patches): keep both values and say so; never pick one quietly.
- A cheap model was fine for UI capture; a mid-tier model for the number-heavy parts. About 270K agent tokens in total and roughly 2 minutes wall clock when run in parallel.
- Text guides cannot confirm HUD corners, colours or game feel: plan a short live recording for UI studies.
- Cheaper next time: one agent covering loop plus map would have overlapped less (both fetched the same list).
- The critic's first round scored the study 7/10 and the design note 5/10. It caught two real data errors (two columns swapped; a huge multiplier misread), over-confident claims, and a design note with no formulas, numbers, spawn rules or server checks. A design note needs formulas and numbers, not just a summary table.
