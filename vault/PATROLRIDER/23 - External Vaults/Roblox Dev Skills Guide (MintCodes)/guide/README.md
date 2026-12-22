# The Roblox AI Development Handbook

The full guide. Not a link list, not a prompt pack: a sequenced manual for
building and shipping a Roblox game with an AI agent doing part of the work,
and a human deciding what ships.

Written for two readers at once:

- **A beginner** who has opened Studio twice and wants a published game.
- **An agent** that needs the same knowledge in a form it can follow without
  guessing an API.

Every chapter ends with what to do next, which skill file covers the tactical
detail, and the mistakes that chapter exists to prevent.

## How the repo fits together

| Layer | Where | Use it for |
|---|---|---|
| Handbook | `guide/` (this folder) | Learning the whole craft in order |
| Skills | `skills/` | Doing one task properly, with code |
| Reference | `references/` | Looking up a number, a limit, a spec |
| Templates | `templates/` | Starting a real project |
| Example | `examples/coin-rush/` | Seeing the shape of working code |
| Vault | `vault/` | Planning and running the project |

The handbook teaches. The skills execute. The references settle arguments.

## Contents

### Part 0: Orientation
- [00 How to use this repo](00-how-to-use.md)

### Part 1: Foundations
- [01 The Roblox platform model](part-1-foundations/01-the-roblox-platform.md)
- [02 Luau for AI assisted development](part-1-foundations/02-luau.md)
- [03 Studio and the filesystem](part-1-foundations/03-studio-and-filesystem.md)
- [04 Project architecture](part-1-foundations/04-project-architecture.md)
- [05 Debugging and errors](part-1-foundations/05-debugging.md)

### Part 2: The AI workflow
- [06 The AI development loop](part-2-ai-workflow/06-the-ai-dev-loop.md)
- [07 Context engineering](part-2-ai-workflow/07-context-engineering.md)
- [08 Prompt patterns that work](part-2-ai-workflow/08-prompt-patterns.md)
- [09 Studio MCP reference](part-2-ai-workflow/09-studio-mcp.md)
- [10 Reviewing AI code](part-2-ai-workflow/10-reviewing-ai-code.md)
- [11 Testing with an agent](part-2-ai-workflow/11-testing.md)
- [12 Agent safety and permissions](part-2-ai-workflow/12-agent-safety.md)

### Part 3: Systems
- [13 Player data](part-3-systems/13-player-data.md)
- [14 Economy and progression](part-3-systems/14-economy.md)
- [15 Combat](part-3-systems/15-combat.md)
- [16 Inventory](part-3-systems/16-inventory.md)
- [17 Quests](part-3-systems/17-quests.md)
- [18 Trading](part-3-systems/18-trading.md)
- [19 NPCs and enemies](part-3-systems/19-npcs.md)
- [20 UI systems](part-3-systems/20-ui-systems.md)

### Part 4: Art and feel
- [21 The Blender pipeline](part-4-art/21-blender.md)
- [22 Materials and lighting](part-4-art/22-lighting.md)
- [23 VFX](part-4-art/23-vfx.md)
- [24 Animation](part-4-art/24-animation.md)
- [25 Audio](part-4-art/25-audio.md)

### Part 5: Shipping
- [26 Performance](part-5-shipping/26-performance.md)
- [27 Analytics](part-5-shipping/27-analytics.md)
- [28 Monetization](part-5-shipping/28-monetization.md)
- [29 Publishing](part-5-shipping/29-publishing.md)
- [30 Community and live operations](part-5-shipping/30-liveops.md)

### Part 6: Reference
- [31 Glossary](part-6-reference/31-glossary.md)
- [32 Troubleshooting](part-6-reference/32-troubleshooting.md)
- [33 Checklists](part-6-reference/33-checklists.md)
- [34 Where to go deeper](part-6-reference/34-further-reading.md)

## Reading paths

**The three-day game.** 00, 01, 04, 06, 08, 13, 20, 29. Then the sprint doc
[`../docs/first-game-in-3-days.md`](../docs/first-game-in-3-days.md).

**Learn to build properly.** Read Part 1 in order, then Part 2, then pick
chapters from Parts 3 to 5 as your game needs them.

**Already ship games, want the AI part.** 06, 07, 08, 09, 10, 11, 12.

**Stuck on one bug.** [32 Troubleshooting](part-6-reference/32-troubleshooting.md).

**Deciding whether to trust a number.** [Platform limits](../references/platform-limits.md),
then verify with `skills/roblox-docs-retrieval`.

## Conventions used in every chapter

- Code blocks say where they run: `server`, `client`, or `Studio`.
- Placeholder asset ids look like `<your_id>`. Never ship one.
- Numbers carry units.
- "Do this now" is a small exercise, not homework.
- "Handoff" points at the skill or reference with the tactical detail.

## A note on size and honesty

This guide is long because Roblox is a platform, not a language. It is not
long because every chapter is equally important to you today.

Nothing here claims a player count, a revenue figure, or a benchmark we did
not measure. Where a number comes from Roblox, it is dated in
[`references/platform-limits.md`](../references/platform-limits.md). Where it
comes from experience, the chapter says so.
