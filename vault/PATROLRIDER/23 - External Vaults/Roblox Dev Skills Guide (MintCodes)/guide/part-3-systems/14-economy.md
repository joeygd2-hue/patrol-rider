# 14 Economy and progression

A currency is a promise of a later choice. The promise holds only if the number is scarce and there is something to spend it on.

## The problem

Sources create currency, sinks remove it. When sources run faster than sinks, every player ends up rich and the reward for playing stops being a decision. When a sink has no reachable source, the game is a wall with a shop painted on it. Most teams tune drop rates before they can list where money enters and where it leaves.

## The data model

One `Economy` module owns balances, prices, and the audit trail. A currency record says its name, cap, whether it is an integer, who may grant it, and which sinks accept it. Every grant and spend carries a tag: `quest:goblin_menace`, `shop:iron_sword`, `upgrade:speed_3`. Without the tag you have a balance, not an economy.

Upgrades are data, not code. Each track has a base cost, a growth rate, a max level, and an effect curve:

```lua
-- shared: upgrade tracks are read by server and client, server decides
local UPGRADES = {
    Speed = { Base = 120, Growth = 1.35, MaxLevel = 12, Stat = "WalkSpeed", PerLevel = 0.8 },
    Capacity = { Base = 200, Growth = 1.4, MaxLevel = 10, Stat = "Slots", PerLevel = 2 },
}
```

The cost curve and the effect curve are separate decisions. A steep cost with a flat effect produces a grind. A flat cost with a steep effect produces a runaway. Tune both, and write down the intended sessions-to-next-tier before you pick numbers.

## Sources and sinks

List every resource in a table before tuning. If a row is hard to fill, that resource is not designed yet.

| Resource | Sources | Sinks | Cap |
|---|---|---|---|
| Coins | core verb, quests, selling drops | upgrades, consumables, repairs | yes |
| Gems | purchase, rare drop | cosmetics, convenience | none |
| XP | milestones, quests | level gates | level cap |
| Materials | drops, gathering | crafting, quest turn-ins | stack cap |

The sinks that matter are the ones the player chooses repeatedly, close to the core verb. Upgrades are strongest in a progression game because they feed back into earning. Consumables and repairs suit games with risk; entry fees suit rounds. Cosmetics absorb players who care about identity, not an optimizer with nothing else to buy.

Trading is not a sink. It moves currency between players and leaves the total unchanged. A trade fee is a sink; the trade itself is a transfer. Count it wrong and your faucet/sink dashboard will look balanced while the money supply climbs.

## Inflation and what to measure

Inflation means currency per active player rising while prices stay fixed. The symptom is a player who can afford the next three upgrades without playing, and who stops caring about the next drop.

Measure a small set of things, from events you already emit:

| Metric | Why it matters |
|---|---|
| Faucet/sink ratio per day | Above 1 for long stretches means the money supply grows |
| Median balance by days since first session | Shows whether new players can afford the first sink |
| Time to first upgrade | The first session either teaches the loop or does not |
| Share of players at the currency cap | A cap that is reached is eating rewards |
| Grants minus removals per item id | A persistent gap is a dupe or a missing sink |

Log grant and spend events with tags, and sample balances into buckets on save. That gives a trend without reading every profile. If you keep one dashboard, make it the faucet/sink ratio by source tag.

## The upgrade curve

The common shape is `cost(n) = Base * Growth^(n - 1)`. Growth around 1.2 to 1.5 keeps each tier feeling like a similar multiple of income. Below that, upgrades arrive too fast and the sink stops mattering. Above it, the next tier is a wall.

Those numbers are a starting knob, not a benchmark. Derive the base from measured income per session in your own playtest: if a session earns 400 coins, a first upgrade at 120 to 200 coins lands in the first session, and tier ten should be several sessions away. Re-derive after any change to drops, quest rewards, or session length.

## The server/client split

The server owns balances, prices, caps, and the purchase. The client owns formatting. The client sends a track id or item id, never a cost. The server looks up the price, checks balance and cap, deducts and grants in one non-yielding block, then replicates.

A replicated copy of the upgrade table lets the client draw the next cost before a click. That copy is a display. The purchase recomputes from the server copy, so a tampered client gets a rejection, not a discount.

```lua
-- server: one upgrade purchase, price recomputed on the server
function Economy.BuyUpgrade(player, trackId)
    local track, profile = UPGRADES[trackId], PlayerData.Get(player)
    if not track or not profile or not profile:IsActive() then return false end
    local level = profile.Data.Upgrades[trackId] or 0
    if level >= track.MaxLevel then return false end
    local cost = math.floor(track.Base * track.Growth ^ level)
    if profile.Data.Coins < cost then return false end
    profile.Data.Coins -= cost
    profile.Data.Upgrades[trackId] = level + 1
    return true -- replicate balance and level after this returns
end
```

## Failure cases

**The sink nobody needs.** Cosmetic hats are the only sink. Players who play most have no use for currency. Fix: a sink tied to power or access, priced from measured income.

**The cap that eats rewards.** A quest grants 500 coins at the 10,000 cap. The grant clamps and the reward is gone. Check headroom first, or pay into another currency.

**The trade economy that was not counted.** Trades move value between players, fees are zero, and the dashboard looks healthy because trades were logged as spending. Count transfers and sinks separately.

## Do this now

Fill the sources and sinks table for every currency in your game. Then paper-simulate one efficient player for ten sessions using your measured income per session, and find the first session where there is nothing worth buying. That session is your next design task.

## Failure modes

- A source with no sink, or a sink with no reachable source.
- Prices set from another game's numbers instead of your own measured income.
- Trading counted as a sink, hiding an inflation problem.
- Upgrade cost and effect curves tuned independently, so the reward is illegible.
- Caps applied silently, deleting rewards at the boundary.
- A shop price sent by the client, or a discount computed on the client.
- Grants with no source tag, so an anomaly cannot be traced.
- Premium currency made tradeable for soft currency without a plan for the exchange rate.

Handoff: [15 Combat](15-combat.md), `skills/game-loop-design`, `skills/monetization-gamepasses`.
