---
aliases: [Glossary, Terms, Dictionary]
tags:
  - roblox-dev
  - meta/glossary
type: concept
last_updated: 2026-12-12
status: complete
---
# Glossary
> Short definitions of common Roblox and Luau terms; each points to the note that explains it properly.

Up: [[Roblox_Dev_Home]]

| Term | Meaning | Note |
|---|---|---|
| Actor | Instance whose scripts may run in parallel | [[Actors_and_SharedTable]] |
| Anchored | Part fixed in place, not simulated | [[Assemblies_and_Anchoring]] |
| Assembly | Parts rigidly joined and simulated as one body | [[Assemblies_and_Anchoring]] |
| Attribute | Custom typed value stored on an Instance | [[Attributes]] |
| Backdoor | Hidden code in a model that gives someone remote control | [[Backdoors_and_Malicious_Models]] |
| Bitpacking | Storing several small values inside the bits of one number | [[Bitpacking]] |
| Buffer | Fixed-size mutable block of raw bytes | [[Buffer_Library]] |
| CanvasGroup | Frame rendered to a texture so it fades as one | [[CanvasGroup]] |
| CFrame | Position plus rotation in one value | [[CFrame_Math]] |
| Closure | Function together with the variables it captured | [[Closures_and_Upvalues]] |
| Collision group | Named set of parts with custom collision rules | [[Collision_Groups]] |
| Constraint | Physics joint or mover between attachments | [[Constraints_and_Mechanisms]] |
| Coroutine | Function that can pause and resume | [[Coroutines]] |
| DataModel | The root `game` object and its tree | [[DataModel_Hierarchy]] |
| DataStore | Persistent key-value storage across servers | [[DataStoreService]] |
| Deferred events | Signal mode where handlers run later in the frame | [[Signals_and_Events]] |
| DevEx | Exchanging earned Robux for real money | [[DevEx]] |
| Developer product | Item a player can buy many times | [[Developer_Products]] |
| Draw call | One batch of geometry sent to the GPU | [[Instancing_and_Draw_Calls]] |
| ECS | Entity Component System architecture | [[ECS_Architecture]] |
| FilteringEnabled | The rule that client changes do not replicate | [[Historical_Engine_Changes]] |
| Fusion | Reactive declarative UI library | [[Fusion]] |
| Gamepass | One-time purchase that unlocks a perk | [[Gamepasses]] |
| Heartbeat | Event fired every frame after physics | [[RunService_and_Frame_Events]] |
| Hitbox | Volume used to decide what an attack hit | [[Hitbox_Systems]] |
| Humanoid | Object that gives a model character behaviour | [[Humanoid_and_Characters]] |
| Lag compensation | Judging hits as the shooter saw them | [[Lag_Compensation]] |
| Luau | Roblox's typed, fast dialect of Lua | [[Luau_Language_Overview]] |
| Maid / Janitor / Trove | Objects that clean up connections and instances | [[Cleanup_Libraries]] |
| MemoryStore | Fast shared temporary storage across servers | [[MemoryStoreService]] |
| Metatable | Table that changes how another table behaves | [[Metatables]] |
| MicroProfiler | Per-frame timing tool | [[MicroProfiler]] |
| ModuleScript | Script that returns a value to `require` | [[ModuleScripts_and_require]] |
| Native codegen | Compiling Luau to machine code | [[Native_Code_Generation]] |
| Network owner | Machine that simulates a given assembly | [[Network_Ownership]] |
| Open Cloud | Roblox's web APIs for external tools | [[Open_Cloud]] |
| Parallel Luau | Running scripts on several cores | [[Parallel_Luau]] |
| Pathfinding | Finding a walkable route for an NPC | [[PathfindingService]] |
| PolicyService | Tells which features a player may legally see | [[PolicyService_and_Paid_Random_Items]] |
| ProcessReceipt | Callback that grants a developer product | [[ProcessReceipt_Handling]] |
| ProfileStore | Session-locked player data library | [[ProfileStore]] |
| Quantization | Lowering precision to save bytes | [[Quantization]] |
| Rate limiting | Capping how often a player may call something | [[Rate_Limiting]] |
| RemoteEvent | One-way message between server and client | [[RemoteEvents]] |
| RemoteFunction | Request that waits for a reply | [[RemoteFunctions]] |
| Replication | Copying server state to clients | [[Replication_Engine]] |
| Rojo | Tool that syncs files on disk into Studio | [[Rojo]] |
| RunContext | Setting that decides where a Script runs | [[Script_RunContext]] |
| Session locking | Letting only one server own a player's data | [[Session_Locking]] |
| StreamingEnabled | Sending clients only the nearby world | [[StreamingEnabled]] |
| Strict mode | Full type checking for a script | [[Type_Checking_Modes]] |
| Tag | Label on an Instance, read through CollectionService | [[CollectionService_and_Tags]] |
| Task scheduler | Engine loop that runs scripts, physics and rendering | [[Task_Scheduler]] |
| Type refinement | Narrowing a type after a check | [[Type_Refinement]] |
| Unreliable remote | Remote that may drop or reorder messages | [[UnreliableRemoteEvent]] |
| Upvalue | Outer local captured by a closure | [[Closures_and_Upvalues]] |
| Wally | Package manager for Roblox code | [[Wally]] |
| Weak table | Table whose keys or values do not keep objects alive | [[Weak_Tables]] |
| ViewportFrame | GUI that renders 3D objects | [[ViewportFrames]] |
