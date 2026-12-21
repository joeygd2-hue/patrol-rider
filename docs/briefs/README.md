# Engineering briefs

One brief per engineering role. Each engineer (human or agent) works on its own branch / git worktree and
the lead merges. These rules apply to every brief.

## Ground rules

- **You may be interrupted at any time. Commit early and often** — after every module with its tests —
  and write the files before polishing them. When (re)starting in a worktree that already has work in
  it: read `git log --oneline -15` and `git status`, commit any uncommitted work as a WIP commit, run
  `git merge main` (other systems land there; resolve conflicts in favour of keeping both sides'
  additions), run `tools/check.sh`, then continue from where the previous engineer stopped.
- Read `docs/ARCHITECTURE.md` completely (binding contracts, coding rules) and `tests/README.md`. Read
  research selectively: the sections your brief names, not whole files. API ground truth is
  `research/05-roblox-platform-docs.md` (§17 lists gotchas) and `tools/types/globalTypes.d.luau` (grep it
  for exact members). Never use a Roblox API from memory without checking it there.
- Roblox Studio is not available on the build machine: nothing can be run in the engine. `tools/check.sh`
  (Rojo build + strict type check + offline tests) must be green when you finish;
  `tools/check.sh test <filter>` runs a subset; format with `stylua src tests`.
  `tests/specs/integration/Boot.spec.luau` must keep passing.
- Stay inside your ownership list. Lead-owned files (`Core/*`, `Types`, `GameConfig`, `RemoteDefs`,
  `World/PlanTypes`, `World/RoadGraph`, `World/FixturePlans`, `Traffic/TrafficTypes`,
  `docs/ARCHITECTURE.md`, `tests/harness/Env.luau`, `tests/harness/runSpec.luau`) may only get minimal
  additive edits, listed in your report. Never edit another owner's file; modules whose header says
  `STUB` are being replaced by their owner — code against the signatures in ARCHITECTURE §6.
- Tests are part of the deliverable. Never weaken a test to make it pass. Never fabricate a result:
  every number you report must come from a command you ran. Say "offline-tested", never "tested in
  Studio".
- Everything original: fictional city (Meridian City), agency (Meridian Highway Patrol), invented
  marques; no third-party code pasted in, no real logos, no third-party audio.
- End every commit message with:

      Co-Authored-By: Claude <model name you are running as> <noreply@anthropic.com>
      Claude-Session: https://claude.ai/code/session_01TQq9DgTHLYRYvLR4G9VXFp

  Do not push; do not touch other branches.

## Final report (under 500 words)

Completed work · Files changed · Dependencies on other owners (what you assumed) · Tests performed
(commands, pass counts, key measured numbers) · Shared-file changes · Outstanding problems and
untested-in-engine risks.
