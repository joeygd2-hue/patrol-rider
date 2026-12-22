# 13 Player data

A save is the only part of your game you cannot patch back into existence. You can hotfix a damage number in a minute. A player who lost a week of progress is gone, and they tell other people why.

## The problem

Player data fails in four places, and the naive implementation fails at each. `GetAsync` on join and `SetAsync` on leave has no answer for two servers loading the same player, a crash between the two calls, a new field added to an old save, or a load that errors and gets treated as "new player". Each of those produces the same support ticket: my stuff is gone.

The fix is not a better retry loop. It is a different shape: one active session per player, one server allowed to write, a template that defines the shape, and a load that either succeeds or refuses to start the session.

## The data model

One profile per player, one key, and the key contains the UserId: `Player_<UserId>`, in a versioned store like `PlayerData_v1`. Usernames change; UserIds do not. Erasure requests are answered by finding keys, so a key you cannot trace back to a person is a liability.

The profile is a plain table, defined once in a server-only template:

```lua
-- server: PlayerData template, defined once
local TEMPLATE = {
    _schemaVersion = 1,
    Coins = 0,
    Inventory = {},
    Quests = { Active = {}, Completed = {} },
    Settings = { Music = true, SFX = true },
}
```

`_schemaVersion` exists from day one, even if you never migrate. Every field has a safe default. Depth stays shallow enough to read on one screen.

Store state, not history. Current coins, current inventory, current quest progress. Not every transaction, not every kill, not a log of the session. A key holds about 4 MB as JSON; a normal profile is a few KB. Near megabytes means something is being appended that should be summarised or moved out.

Decide where state lives before you write it:

| State | Lives in |
|---|---|
| Coins, inventory, quests, unlocks | Profile |
| Round score, combo counter, current target | Server memory |
| Global leaderboard | OrderedDataStore |
| Matchmaking queue, cross-server event state | MemoryStoreService |

Round state in the profile costs a write per round. A leaderboard in the profile means reading every profile to render one board.

## The server/client split

The profile is server-only. It does not go in ReplicatedStorage, and no client script holds a reference to it. All access goes through a `PlayerData` module with a small API: `Get`, `IsReady`, `AddCoins`, `SpendCoins`, and the mutators your systems actually need.

Two rules make that API worth having:

1. Gameplay waits for `IsReady(player)`. A quest handler that fires before the profile loads either errors or, worse, grants into a table that is about to be replaced.
2. Every mutator checks `profile:IsActive()` and does not yield between the check and the write. A `task.wait`, a remote call, or a DataStore call in that gap lets the session end underneath you, and the write lands in a profile that will never save.

The client gets a projection, not the profile. Send a snapshot when the player is ready, then deltas for the fields the UI shows. The client asks to do things ("buy this", "equip that"); the server decides and replies. A client that can ask "what is player X's inventory" is a data leak with a remote attached.

## Saving and load failures

Save on leave, autosave on the library's cadence, and let the library's shutdown handling run. The reference design is autosave every 3 to 5 minutes plus `EndSession` on `PlayerRemoving`. Saving on every coin pickup will exhaust the request budget (per server, roughly 60 + 40 per player read and write requests per minute) and multiply your failure surface. If a number matters that much, it can wait three minutes.

The load path is where the design earns its keep:

```lua
-- server: join path, session or refusal
local profile = Store:StartSessionAsync("Player_" .. player.UserId, {
    Cancel = function() return player.Parent ~= Players end,
})
if not profile then
    if player.Parent == Players then
        player:Kick("We couldn't load your data safely. Please rejoin in a moment.")
    end
    return
end
profile:Reconcile()
migrate(profile.Data)
```

`StartSessionAsync` returning nil means the profile is locked elsewhere or the load failed. Neither is a reason to let someone play unsaved. A polite kick costs the player thirty seconds. Unsaved play costs them the session and teaches them the game loses data.

`Reconcile()` fills missing fields from the template. It does not rename fields, change types, or fix structure. That is migration work, and it runs after reconcile, before the player is marked ready.

## Schema versioning

Version the shape and migrate in steps. One function per step, `migrate_1_to_2`, run in order, idempotent, no yields. Bump `_schemaVersion` as each step completes. Test against a fixture of the old shape, not live data.

The classic failure is a rename without a migration. You change `Cash` to `Coins` in the template and ship. Reconcile adds `Coins = 0` to every old save and leaves `Cash` orphaned. Every returning player appears reset, and the data was there the whole time.

Keep migrations for the oldest version you still support. A player gone for a year is still a player.

## Failure cases

**The double session.** A player joins server A, leaves, and rejoins fast enough to hit server B before the lock expires. Without locking, both servers hold a copy and the last save wins. With locking, the second join gets a polite kick and a retry hint. That is correct, though it looks like a bug.

**The failed load treated as new.** A DataStore error makes the load return nil. The code creates a default profile and saves it on leave. Real progress is now overwritten with zeros. A failed load is never a new player.

**The yield in the mutator.** A purchase checks `IsActive`, plays a confirmation animation with `task.wait`, then deducts. The player leaves during the animation. The item is granted, the deduction is written to a dead profile, and the economy has a free item.

## Do this now

Write your template and the state table above for your own game. Then write one migration from a fake version 0 fixture that renames a field, and run it before any real save exists. If you cannot name the old shape, you are not ready to change the new one.

## Failure modes

- Load failure falls through to a default profile and later overwrites real data.
- No session lock, or a raw DataStore fallback when the lock is held.
- A yield between the `IsActive` check and the mutation.
- Template-only renames and type changes, with no migration.
- Instances, `Vector3`, `CFrame`, or metatables stored in the profile.
- Unbounded tables in the profile: history, logs, every item ever owned.
- Studio API access left on against a live place.
- Two stores or two libraries owning the same fields.
- Rewards granted before the player is marked data-ready.

Handoff: [14 Economy and progression](14-economy.md), `skills/datastore-profileservice`, `references/datastore-limits.md`.
