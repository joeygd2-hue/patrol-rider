---
aliases: [Flamework, Flamework roblox-ts]
tags:
  - roblox-dev
  - framework/architecture
type: framework
last_updated: 2026-12-12
status: complete
---
# Flamework
> Flamework is a roblox-ts framework that uses decorators, dependency injection and a compile-time transformer to wire up services, controllers, components and typed networking.

Up: [[MOC_Frameworks_Toolchain]]

## Overview
Flamework (by fireboltofdeath) requires [[roblox-ts]] and a custom transformer. Classes marked `@Service` (server) or `@Controller` (client) are discovered at build time, constructed with their constructor-injected dependencies, and ignited in order by `Flamework.ignite()`. Lifecycle interfaces (`OnInit`, `OnStart`, `OnTick`, `OnPlayerJoin`-style hooks via add-ons) replace manual boot code. It is the closest spiritual successor to [[Knit]], with compile-time rather than runtime wiring.

## How it works
- **Dependency injection**: constructor parameters are resolved by type, so a `CoinService` can request `DataService` without a global lookup.
- **Components**: `@Component` classes attach to instances by [[CollectionService_and_Tags]] tags, with attribute validation from type definitions ([[Attributes]]). Components get lifecycle hooks and are created and destroyed as tags change.
- **Networking**: `Networking.createEvent<ClientToServer, ServerToClient>()` defines typed remotes; middleware can validate and rate limit. Guards are generated from TypeScript types, so [[Server_Validation]] of argument shapes becomes largely automatic.
- **Flamework.addPaths** registers directories to scan; the transformer generates metadata for decorators.
- **Reflection**: `Modding` APIs expose metadata for custom decorators.

## Example
```typescript
import { Service, OnStart } from "@flamework/core";
import { Players } from "@rbxts/services";

@Service()
export class WelcomeService implements OnStart {
	constructor(private readonly data: DataService) {}

	onStart() {
		Players.PlayerAdded.Connect((player) => {
			this.data.load(player);
		});
	}
}
```
```typescript
// shared/network.ts
interface ServerEvents { buyItem(itemId: string): void }
interface ClientEvents { coinsChanged(coins: number): void }
export const GlobalEvents = Networking.createEvent<ServerEvents, ClientEvents>();
```

## Gotchas and best practices
- You need the Flamework transformer plugin in `tsconfig.json`; build errors from a missing plugin are cryptic.
- Decorator metadata inflates output; keep services coarse-grained and avoid thousands of tiny injectables.
- DI cycles are a design smell; break them with events or an intermediary.
- Treat generated guards as the first line of defence only. Business-rule checks (ownership, cooldowns) remain your job; see [[Server_Authority]].
- Networking layers like [[Zap_and_Blink_IDL]] are Luau-side alternatives if you leave TypeScript.
- Check current docs for maintenance status and compatibility with your roblox-ts version before adopting.

## Related
- [[roblox-ts]] — required compiler.
- [[Knit]] — the older runtime-wired framework.
- [[Single_Script_Architecture]] — manual bootstrapping alternative.
- [[CollectionService_and_Tags]] — powers components.
- [[Networking_Libraries]] — broader typed network options.
