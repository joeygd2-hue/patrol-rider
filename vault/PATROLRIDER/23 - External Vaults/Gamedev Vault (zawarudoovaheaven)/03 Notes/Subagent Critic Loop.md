---
tags: [note, workflow, subagents]
updated: 2026-11-14
---
# Subagent Critic Loop

**Status: Tested** (used for 3-4 review rounds on models, motion and maps; scores moved from about 6 to 9 out of 10).

Pattern: cheap workers build; critics score and list MUST/NICE findings; fix every MUST; repeat. Finish with exactly one strong-model reviewer as the final gate.

## Setup
- Two critics by area: **models/art style** and **motion + map**. Keep the same two agents across rounds (resume with SendMessage to their agent id) so they remember earlier rounds.
- Each round: render, make crop/contact sheets of the frames that changed, message both critics with the change list and the exact files.

## Rules that worked
- Fix every MUST before the next round; do cheap NICEs too.
- Push back with evidence on false positives (e.g. sling pyramid read as "roof changes shape").
- Keep the brief's timings current after timing changes.
- A critic's "ruin" finding was really a bug (shared mesh data) — check whether a finding is art or code.
