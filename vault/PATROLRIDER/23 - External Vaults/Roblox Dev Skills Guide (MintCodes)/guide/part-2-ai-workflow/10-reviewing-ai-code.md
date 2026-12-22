# 10 Reviewing AI code

The agent writes, you ship. That sentence is the whole quality system. This
chapter is how to do the review fast enough that you actually do it.

## Read the diff, not the summary

The summary is generated from the same model that wrote the code. The diff is
the code. Read the diff.

Three questions, in order:

1. **Who decides?** If any value that matters is set by the client, stop.
2. **What happens when it fails?** Missing player, missing data, failed call,
   double click.
3. **What does it cost per frame, per player, per server?** Loops, instances,
   remotes, connections.

## The twelve failures AI code makes in Roblox

1. **Client authority.** The client computes a reward and tells the server.
2. **Unvalidated remotes.** `OnServerEvent` grants without checking type,
   range, ownership or cooldown.
3. **No `pcall` around DataStore or HTTP calls**, so one failure kills a
   player's session.
4. **Invented properties.** A plausible name that does not exist. Only the
   docs settle it.
5. **Deprecated APIs.** `wait`, `spawn`, `Humanoid:LoadAnimation`,
   `Attachment.Rotation`, `AudioPlayer.AssetId`.
6. **Per-frame work.** `Heartbeat` loops scanning the world or rebuilding UI.
7. **Connection leaks.** `:Connect` with no disconnect, one per respawn.
8. **Instance leaks.** Damage numbers and effects created and never destroyed.
9. **No cleanup on respawn.** `CharacterAdded` handlers stack up.
10. **Hardcoded numbers.** Balance and timing scattered through services.
11. **Data in two places.** A module caches coins and the profile also stores
    them; they drift.
12. **Desktop-only UI.** Offset everywhere, untested at phone size.

If a review finds none of these, either the diff is tiny or the review was
shallow.

## The five-minute review

| Minute | Look at |
|---|---|
| 1 | The file list. Any file outside the brief? Any unrelated reformat? |
| 2 | The server handlers. Every remote validated? |
| 3 | The data path. Load, mutate, save, and what happens on failure |
| 4 | Loops and connections. Anything per frame, anything never disconnected |
| 5 | The acceptance test. Did it actually run, and what did the console say |

## Asking for a self-review

```
Review your own diff against these five checks: server authority, remote
validation, pcall coverage, per-frame work, connection and instance cleanup.
For each finding, quote the line. Do not fix anything yet. Rank by severity.
```

The "do not fix yet" matters: it separates finding from rewriting, and stops a
review from becoming a second unreviewed change.

## Evidence standards

Accept as proof:
- quoted console output from a real playtest
- a screenshot of the behaviour
- a compiler or linter result
- a test that fails before and passes after

Reject: "I implemented it", "this should work", "the logic is correct".

## The security pass

Before any release, not just AI changes:

- Every `RemoteEvent` and `RemoteFunction` has a server handler that validates.
- No secrets in `ReplicatedStorage` or `Workspace`.
- Currency, inventory, progression and ownership changes happen server side.
- Rate limits exist on anything a player can spam.
- Paid grants are idempotent by `PurchaseId`.
- Trade and drop flows are atomic.

## When to reject the change outright

- It rewrites a shared file with no reason.
- It adds a dependency to solve something five lines could solve.
- It changes behaviour you did not ask about.
- It claims a test it did not run.
- It deletes code it does not understand.

## Do this now

Take the last change an agent made in your project and run the twelve-failure
list against it. Most projects find two. Fix the server-authority one first.

Handoff: [11 Testing with an agent](11-testing.md),
`skills/anti-exploit-security`, `skills/luau-scripting`.
