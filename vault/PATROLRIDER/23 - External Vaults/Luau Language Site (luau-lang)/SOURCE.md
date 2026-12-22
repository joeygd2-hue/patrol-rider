---
tags: [external-vault, source]
retrieved: 2026-12-22
---
# Source: Luau Language Site (luau-lang)

| | |
|---|---|
| URL | https://github.com/luau-lang/site (published at https://luau.org) |
| Author | Roblox Corporation and Luau contributors |
| Licence | MIT (`LICENSE.md`). |
| Version | a7e2295add83030279627dfbc8ed7c1c2bbd1bd6 (2026-12-18), retrieved 2026-12-22 |

**What it is.** The official Luau language documentation: getting started, the type system, reference, and the performance, profiling and sandboxing guides written by the language's developers.

**What was copied.** All 23 documentation pages and four recap posts (runtime 2025 and 2026, language 2026, origins).

**What was left out.** Website code, other news posts, images (the one flame-graph SVG contains a script, so it is linked online instead).

**Good for (PATROLRIDER).** `docs/guides/performance.md`: what the Luau VM and compiler actually optimise (fast paths for builtins, table shape, closures, upvalues) and how to profile.

**Quality caveat.** Official and expert; not about graphics.

**Changes made by PATROLRIDER.** Copied Markdown and images only; no scripts, plugins or agent-instruction files (`CLAUDE.md`, `AGENTS.md`); images downscaled/recompressed to keep the repository small. Text otherwise unchanged unless stated above. Index and digests: [[00 Index]].

**Link fixes.** Site-relative links (for example `../../syntax`) were rewritten to the matching local `.md` page; two links to a page that does not exist in the repository were reduced to plain text or pointed at `refinements.md`. The flame-graph image link points to luau.org.
