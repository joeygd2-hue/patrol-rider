---
aliases: [Essential Resources, Roblox Learning Resources, Official Docs]
tags:
  - roblox-dev
  - community/resources
type: forum-archive
last_updated: 2026-12-12
status: complete
---
# Essential Resources
> The short list of official and community sources worth bookmarking, and what each is best for.

Up: [[MOC_Resource_Hub]]

Synthesized community guidance, not quotes from any thread.

## Overview
Roblox knowledge is spread across the engine docs, the language site, a forum, and a handful of open-source organizations. Knowing which source is authoritative for which question saves hours. When sources conflict, trust the engine docs and release notes over forum posts, and trust newer over older.

## How it works
- **Creator Hub documentation** (https://create.roblox.com/docs): the canonical engine and API reference, tutorials, and per-member thread-safety and replication notes. Start here for any class, property or service. Many pages carry code samples you can adapt; check the date and deprecation banners.
- **Luau site** (https://luau.org): the language reference: syntax, type system, performance notes, compatibility and the grammar. The source of truth for language behavior, independent of the engine. See [[Luau_Language_Overview]].
- **Luau on GitHub** (https://github.com/luau-lang): the compiler/VM repository, the RFC repository (see [[Luau_RFC_Process]]) and issue tracker. Reading the RFCs explains why features behave as they do; see [[Notable_Luau_RFCs]].
- **DevForum** (https://devforum.roblox.com): announcements, release notes, bug reports, feature requests, and engineer replies. Best for "is this a known bug?" and for official statements. Search before posting; see [[Release_Notes_and_Beta_Tracking]].
- **Open-source organizations**: Roblox's own GitHub org (the Luau repo, creator docs, packages), plus community-maintained tooling such as Rojo, Wally and roblox-ts; see [[Rojo]], [[Wally]] and [[roblox-ts]]. Many community libraries are indexed in [[Community_Modules_Index]], and repos worth reading are in [[Open_Source_Projects_to_Study]].
- **This vault**: use [[Learning_Path_Beginner_to_Senior]] for ordering and [[Glossary]] for terms.

## Example
A minimal "does the doc agree with reality" habit: verify an API claim in a throwaway script before building on it.
```lua
--!strict
-- Probe: does this property exist and what type is it on the current engine?
local part = Instance.new("Part")
local ok, value = pcall(function()
	return (part :: any).CollisionGroup
end)
print(ok, typeof(value), value)
part:Destroy()
```

## Gotchas and best practices
- Old tutorials and forum answers can recommend deprecated APIs; cross-check with Deprecated APIs and Migrations.
- Do not paste free-model scripts or obfuscated loaders; see Backdoors and Malicious Models.
- Prefer a reproduction place file when asking for help: minimal, with the exact error text.
- Treat blog and video content as secondary; verify against the docs.
- Behavior and limits change; where this vault says "check current docs", do so.

## Related
- [[MOC_Resource_Hub]] — the rest of the hub
- [[Engine_Quirks_and_Gotchas]] — what the docs rarely warn about
- [[Roblox_Lua_Style_Guide]] — shared code conventions
- [[Studio_Plugins_Development]] — extending Studio when tools are missing
