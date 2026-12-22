---
aliases: [roblox-ts, rbxtsc, RbxTS, TypeScript for Roblox]
tags:
  - roblox-dev
  - framework/compiler
type: framework
last_updated: 2026-12-12
status: complete
---
# roblox-ts
> roblox-ts (`rbxtsc`) compiles TypeScript to Luau, giving Roblox projects TypeScript's type system, npm tooling and the `@rbxts` package ecosystem.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
The compiler type-checks with the TypeScript compiler API and emits Luau that [[Rojo]] syncs into Studio. Roblox APIs are typed through `@rbxts/types`, and packages are installed with npm under the `@rbxts` scope, so the workflow resembles web development. It targets developers who prefer TypeScript's structural typing, enums, generics and mature editor support over [[Luau_Type_System]].

## How it works
- `rbxtsc` reads `tsconfig.json`, compiles `src/` to an `out/` folder, and the Rojo project maps `out` into the DataModel. `rbxtsc -w` rebuilds on change.
- Output includes a small runtime library (`@rbxts/compiler-types`, `TS` module) for features Luau lacks natively: classes, arrays with JS methods, `Map`/`Set`, spread and exceptions.
- Arrays are 1-indexed tables under the hood but exposed with 0-based indexing; the compiler adjusts indices.
- Packages compile to Luau and are consumed as `node_modules/@rbxts/*` mapped via Rojo.
- Framework options built on it: [[Flamework]] (decorators, DI) and roblox-ts-first UI libraries for [[React_Lua]].
- Studio-only features (instance paths) are typed by tools such as Rojo-generated includes or rbxts-transformer plugins.

## Example
```typescript
import { Players, RunService } from "@rbxts/services";

interface PlayerState {
	coins: number;
}

const states = new Map<Player, PlayerState>();

Players.PlayerAdded.Connect((player) => {
	states.set(player, { coins: 0 });
});

Players.PlayerRemoving.Connect((player) => {
	states.delete(player);
});

RunService.Heartbeat.Connect((dt) => {
	for (const [, state] of states) state.coins += dt;
});
```

## Gotchas and best practices
- Trade-off: build step, extra layer between source and runtime errors, and a smaller community than pure Luau. Debugging maps through generated Luau; source maps are limited.
- Many Luau libraries lack typings; you write `.d.ts` declarations or use `@rbxts` ports. Check the package exists before choosing the ecosystem.
- Avoid heavy use of JS features that expand to runtime helpers in hot loops; profile with [[MicroProfiler]].
- Server code in a Roblox script cannot import client-only modules; model boundaries with folders as in [[Remote_Architecture_Patterns]].
- The compiler version must match `@rbxts/compiler-types`; pin both and install tools via [[Toolchain_Managers]].
- Cleanup and signal patterns still apply: use [[Cleanup_Libraries]] equivalents (`@rbxts/janitor`, `@rbxts/trove`).
- Confirm maintenance status of the project and packages in current docs before committing.

## Related
- [[Flamework]] — framework layered on roblox-ts.
- [[Rojo]] — syncs compiled output.
- [[Luau_Type_System]] — the alternative typing approach.
- [[Cleanup_Libraries]] — ported libraries.
- [[Knit]] — framework with `@rbxts` bindings, now archived.
