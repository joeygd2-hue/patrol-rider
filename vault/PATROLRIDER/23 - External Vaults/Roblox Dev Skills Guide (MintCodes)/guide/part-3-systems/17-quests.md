# 17 Quests

A quest is a promise: do this, and the game will pay you once. Most quest bugs are that promise being paid twice, or being paid for something the player did not do.

## The problem

Quest progress is the easiest thing in a game to fake. A client that reports "I killed ten goblins" can report it ten thousand times. The second problem is turn-in. It grants currency and items across two systems, and any yield between the state change and the grant creates a window where a double click, a laggy retry, or a reconnect pays twice.

The third problem is content drift. Objectives change in updates while players are mid-quest. Without a policy, the progress array no longer lines up and the quest completes instantly or never again.

## The data model

Quest definitions live in a shared module so the client can render text, but the server copy decides. Each definition has a stable id, a giver, prerequisites, a list of objectives, rewards, a repeatable mode, and an abandonable flag. An objective is `{ Type = "Kill", TargetId = "goblin", Count = 10 }`.

Per player, the profile holds:

```lua
-- server: quest state inside profile.Data.Quests
Quests = {
    Active = { [questId] = { Progress = { 3, 0 }, AcceptedAt = unix } },
    Completed = { [questId] = 1 }, -- completion count, not a log
    DailyDay = 20454,
    WeeklyWeek = 2922,
}
```

The progress array is positional, aligned with the objective order in the definition. That is compact. It is also why a definition change needs a policy: pad, truncate, or reset the affected quest with a note to the player. Never let the array silently misalign.

Cap active quests and the completed set. An uncapped log becomes a save-size and UI problem at once.

## The objective state machine

States are `NotStarted`, `Active`, `ReadyToTurnIn`, `Completed`, plus `Failed` or `Abandoned` if the design has them. Transitions are server functions with guards, not assignments scattered through handlers.

| From | Event | Guard | To |
|---|---|---|---|
| NotStarted | Accept | Prerequisites, giver distance, active cap | Active |
| Active | All objectives met | Progress from server events only | ReadyToTurnIn |
| ReadyToTurnIn | Turn in | Giver distance, reward capacity | Completed |
| Active | Abandon | Abandonable flag | NotStarted, progress cleared |
| Active | Timer or NPC fail | Designed fail condition | Failed |
| Completed, daily | Day rolls over | Server UTC day changed | NotStarted |

`ReadyToTurnIn` can be derived from progress instead of stored. Deriving it is self-healing and removes a state that can go stale. Either way, the guard runs on the server at turn-in time.

## Progress persistence

Progress lives in the profile, which means the normal autosave covers it. Do not write to a DataStore per kill. If the server crashes, the player loses at most the autosave window, and that is the same window as every other piece of progress.

Progress is counted by the systems that own the events. The combat death funnel emits a kill credit. The inventory grant emits a collect event. A talk objective is a server distance check plus an interaction validation. A reach objective is a server position inside a zone volume. A client saying it arrived is not an event.

One event bus beats every system poking quest tables. `QuestEvents.Fire(player, "Kill", enemyId)` gives you one place to add logging, one place to enforce credit rules, and one place to answer "why did this not count".

Collect objectives need a rule for drop and re-pickup. Counting every inventory grant means one herb can finish a collect-ten quest if the player drops and picks it up nine times. Count net acquisition from loot sources, or track unique instance GUIDs for quest items. Pick one and write it down.

## Reward atomicity

Turn-in has a strict order: validate state, pre-check capacity for every item reward, flip the state, grant everything, replicate, log. The capacity pre-check happens before the flip so a full bag blocks the turn-in instead of eating the reward. The flip and the grants happen in one non-yielding block so a double click cannot pass the state guard twice.

```lua
-- server: turn-in, capacity checked before the state flip
function Quests.TurnIn(player, questId)
    local def, q = QuestDefs[questId], questsOf(player)
    local active = q and q.Active[questId]
    if not def or not active or not isReady(def, active) then return false end
    for _, item in def.Rewards.Items or {} do
        if not Inventory.CanAdd(player, item.Id, item.Count) then
            return false, "inventory_full"
        end
    end
    q.Active[questId] = nil
    q.Completed[questId] = (q.Completed[questId] or 0) + 1
    PlayerData.AddCoins(player, def.Rewards.Coins or 0)
    for _, item in def.Rewards.Items or {} do
        Inventory.Add(player, item.Id, item.Count)
    end
    return true -- no yield since the capacity check
end
```

## The server/client split

The server owns the state machine, counts progress, and grants rewards. The client displays the quest log, tracker, and markers, and sends two requests: accept and turn in. The server validates that the player is near the giver, that the prerequisites are met, that the active cap is not exceeded, and that the quest is in the right state.

Replication is a snapshot on join and deltas after: progress tick, state change, completion. Objective text is generated from the definition plus progress, so text and counter cannot disagree. "3 of 10" came from the table the turn-in check reads.

## Failure cases

**Client-counted kills.** An `EnemyKilled` remote increments progress because the client saw the death animation. Someone fires it ten thousand times and farms the reward loop. Delete the remote; count in the server death funnel.

**Double turn-in.** Turn-in grants coins, waits for a fanfare, then marks the quest completed. A double click during the fanfare grants twice. Flip the state first and grant in the same block; put the fanfare on the client.

**The reward eaten by a full bag.** Turn-in flips the state, then the item grant fails because the inventory is full. The quest is complete and the sword is gone. Pre-check capacity before the flip, and block the turn-in with a clear message.

## Do this now

Pick one quest and trace a single objective from the server event that counts it to the pixel that displays it. Name every function in that path. If the path starts at a client remote, you have found the chapter's first bug. Then fire turn-in twenty times in a row and confirm exactly one reward.

## Failure modes

- Progress counted from a client remote, or from the dialogue UI opening.
- A yield between the reward grant and the state flip.
- Item rewards granted into a full inventory, or capacity checked after the flip.
- Daily resets computed from the client clock or the player's timezone.
- An objective count changed in an update with no policy for in-flight progress.
- Collect objectives recounted by drop and re-pickup.
- Unbounded completed history in the profile.
- Quest ids renamed, orphaning progress and breaking chains.
- Prerequisites checked only in the UI, so a forged accept passes.

Handoff: [18 Trading](18-trading.md), `skills/roblox-quest-system`, `skills/roblox-inventory-system`.
