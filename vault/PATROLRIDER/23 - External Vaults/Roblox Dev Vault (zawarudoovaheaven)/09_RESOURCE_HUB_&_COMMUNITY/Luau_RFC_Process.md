---
aliases: [Luau RFC Process, Luau RFCs, Language Proposals]
tags:
  - roblox-dev
  - community/rfcs
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Luau RFC Process
> Luau language changes are proposed as written RFCs in a public repository, discussed openly, and accepted or declined by the Luau team.

Up: [[MOC_Resource_Hub]]

Synthesized description, not a quote of the repository. Check the repository's README for the current template and rules.

## Overview
Luau is open source under the luau-lang organization (https://github.com/luau-lang). Syntax and semantic changes of any size go through a request-for-comments process so that the community can see the motivation, design and trade-offs before implementation. Reading RFCs is the best way to understand why a feature works the way it does; summaries are in [[Notable_Luau_RFCs]].

## How it works
1. **Idea and discussion**: search existing RFCs and issues first. Small ideas are often raised on the DevForum or as repository discussions before drafting.
2. **Draft**: a markdown document following the repository template: summary, motivation, design, drawbacks, alternatives, and compatibility impact. Backward compatibility is a major concern because millions of scripts exist.
3. **Pull request**: the RFC is submitted as a PR to the RFC repository; community and the Luau team comment. Authors revise in response.
4. **Decision**: the Luau team accepts, rejects or asks for changes. Accepted RFCs are merged and get a status marker; rejected ones stay in the record with reasons.
5. **Implementation**: acceptance does not mean immediate availability. Features are implemented, often behind flags, tested, and then released in the standalone Luau and the Roblox runtime on separate timelines. Roblox rollouts sometimes need a beta or feature flag; check [[Release_Notes_and_Beta_Tracking]].
6. **Documentation**: final behavior lands on https://luau.org and the engine docs at https://create.roblox.com/docs.

Not every change needs an RFC: bug fixes, performance work and internal library additions usually go straight through normal review. See [[Luau_Compiler_Optimizations]] for work of that kind.

## Example
How an accepted RFC shows up in code you write:
```lua
--!strict
-- From the string interpolation RFC: backtick strings with {expr}
local name: string = "Ada"
local level: number = 12
print(`{name} reached level {level}`)

-- From generalized iteration: no pairs/ipairs needed
local scores: {[string]: number} = { a = 1, b = 2 }
for key, value in scores do
	print(key, value)
end
```

## Gotchas and best practices
- Accepted is not shipped; verify support with a snippet or the docs before depending on it.
- Syntax proposals that break existing code are very unlikely to be accepted.
- A good RFC states real use cases; vague "it would be nice" proposals rarely succeed.
- Link the RFC in code comments when using a recent feature so teammates can read the rationale.
- Features may differ between Studio, live servers and your CI toolchain; keep [[Luau_LSP]], [[Selene]] and [[StyLua]] updated.

## Related
- [[Notable_Luau_RFCs]] — the most important accepted ones
- [[Luau_Language_Overview]] — language-level context
- [[Essential_Resources]] — where the repositories live
- [[Luau_Type_System]] — the area with the most RFC activity
