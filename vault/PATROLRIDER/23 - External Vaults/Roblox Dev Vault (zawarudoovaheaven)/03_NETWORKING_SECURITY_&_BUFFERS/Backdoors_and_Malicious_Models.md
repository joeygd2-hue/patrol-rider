---
aliases: [Backdoors, Malicious Free Models, require(id) Backdoor]
tags:
  - roblox-dev
  - security/supply-chain
type: concept
last_updated: 2026-12-12
status: complete
---
# Backdoors and Malicious Models
> Backdoors are hidden scripts in free models and plugins that give a third party server-side control of your game; prevention is auditing and avoiding untrusted code.

Up: [[MOC_Networking_Security]]

## Overview
A server `Script` has full authority, so a script that pulls in code from an outside source gives its author the same power as you. Malicious models and plugins hide such loaders inside otherwise useful assets. This is a supply-chain risk and bypasses everything in [[Server_Authority]]: the attacker is not a client but your own server. Detection tooling belongs in [[Anti_Cheat_Architecture]]-style monitoring plus code review. Only class-level description follows; no loader code.

## How it works
- **Typical pattern:** a hidden script calls `require` with an asset id (a ModuleScript hosted elsewhere) or reads data from a remote URL, then runs whatever the owner serves. Because the module lives off-place, the loader looks small and innocuous and the payload can change over time.
- **Hiding techniques:** obfuscated strings, scripts nested deep in unrelated models, misleading names ("Lighting", "Handler"), `Disabled` or hidden inside sounds/meshes, spawned later via timers.
- **Impact:** admin access for strangers, shutdown or ban of players, stolen keys, injected ads, wiped data.
- **Audit:** search all scripts for `require(` with numeric ids, `getfenv`, `setfenv`, `loadstring`, and unusual `HttpService` use; use Studio's find-in-scripts ([[Studio_Plugins_Development]] ecosystem has scanners, but treat them skeptically). Review everything inserted from the Toolbox before publishing.
- **Reduce exposure:** keep `LoadStringEnabled` off, avoid free-model scripts, build on code you control ([[Studio_vs_Filesystem_Workflow]] with [[Rojo]] and version control makes unexpected changes visible in diffs).
- **Plugins:** they run with Studio privileges and can modify your place; install only from creators you trust and review permissions.

## Gotchas and best practices
- Diff your place on every publish; unexpected new scripts are a red flag.
- Treat free models as untrusted input: take the meshes, discard the scripts.
- Rotate secrets ([[Secrets_Store]]) if you suspect compromise and review group/collaborator permissions.
- Backdoors often check for the developer's presence and stay dormant; absence of symptoms proves little.
- Document what third-party code is allowed; ban `require` of unknown asset ids in code review.
- If you find one, remove it, republish, and check DataStores for tampering ([[Economy_Exploit_Prevention]]).

## Related
- [[Server_Authority]] — what a backdoor bypasses
- [[Anti_Cheat_Architecture]] — monitoring
- [[Secrets_Store]] — rotate credentials
- [[Rojo]] — visible diffs
- [[Studio_vs_Filesystem_Workflow]] — source control workflow
- [[Studio_Plugins_Development]] — plugin risk
- [[Exploit_Taxonomy]] — server compromise class
- [[ModuleScripts_and_require]] — how require works
- [[Open_Source_Projects_to_Study]] — prefer reviewed sources
