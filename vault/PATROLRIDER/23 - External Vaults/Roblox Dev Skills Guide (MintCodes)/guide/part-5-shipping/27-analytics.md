# 27 Analytics

A Roblox game gives you two kinds of feedback: what players say, and what they
do. The first is loud and unrepresentative. The second is quiet and complete.
Analytics is how you hear the second one.

## Start with what Roblox measures for you

The Creator Dashboard already reports visits, unique players, retention, average
session time, revenue and discovery sources. Read the definitions and date
ranges as the dashboard states them, and write them down. Do not paraphrase a
definition from memory in a meeting; quote the dashboard.

Custom events answer the question the dashboard cannot: why. The dashboard tells
you players leave. A funnel tells you which step loses them.

## Questions first, events second

Write three to five decisions the data must inform. One line each:

- Does the tutorial lose players at step 3?
- Do new players find the first quest without help?
- Which currency source is inflating the economy?
- Did the last update change D1 retention?

Every event maps to one of those decisions. If an event maps to none, delete it.
Logging everything just in case produces a swamp nobody queries and a privacy
surface nobody needs.

| Question | Measure |
|---|---|
| Do new players finish onboarding? | onboarding funnel step completion |
| Do they come back tomorrow? | D1 cohort retention, with cohort size |
| Is the core loop sticky? | D7 retention plus sessions per player |
| Where does currency inflate? | economy sources versus sinks by system |
| Did the update help? | equal-window cohorts before and after |
| Which quest stalls players? | accept to complete funnel and time taken |

## The schema is a file in the repo

| Event | Fired when | Fields |
|---|---|---|
| `tutorial_step` | a tutorial step is completed, server validated | step index |
| `quest_accepted` / `quest_completed` | the quest service changes state | quest id |
| `level_up` | a level changes | new level |
| `currency_flow` | economy event API | source or sink, currency |
| `purchase_granted` | a receipt is processed and granted | product id |
| `session_milestone` | the first quest, kill, trade or purchase of a session | milestone enum |

Rules that keep the table useful:

- One event, one fact. `quest_completed` with fields, not
  `quest_completed_goblin_v2_final`.
- Enums only. No player names, no chat, no free-form strings that explode
  cardinality or leak personal data.
- Server-side for outcomes. The client can be modified by the player.
- Version the schema when a meaning changes. Never redefine an event silently.
- Every event names the decision it informs. No decision, no event.

## Log from the server

| Fact | Log from | Why |
|---|---|---|
| Quest completed | server quest service | the client can forge it |
| Purchase granted | server receipt handler | money truth |
| Tutorial step done | server validation of the step | funnel integrity |
| Currency moved | server mutator | reconciliation |
| UI button clicked | client, labelled directional | no server fact exists |

```lua
-- server/Analytics.lua: the only caller of AnalyticsService
local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}
local ENABLED = true -- kill switch for incidents

local function safe(fn)
	if not ENABLED then return end
	local ok, err = pcall(fn)
	if not ok then
		warn("[Analytics]", err)
	end
end

function Analytics.TutorialStep(player, index, name)
	safe(function()
		AnalyticsService:LogOnboardingFunnelStepEvent(player, index, name)
	end)
end

function Analytics.QuestCompleted(player, questId)
	safe(function()
		AnalyticsService:LogCustomEvent(player, "quest_completed", 1, {
			quest_id = questId,
		})
	end)
end

function Analytics.Currency(player, flowType, currency, amount, endingBalance,
		transactionType, sku)
	safe(function()
		AnalyticsService:LogEconomyEvent(
			player, flowType, currency, amount, endingBalance, transactionType, sku)
	end)
end

return Analytics
```

Check each method signature and enum type against the Creator Hub page before
you ship. `AnalyticsService` has changed before and will change again; the module
above is a shape, not a frozen API. The two things that must not change are the
`pcall` wrapper and the kill switch. Analytics must never break gameplay, and it
must be switchable off during an incident.

## Funnels

Use `LogOnboardingFunnelStepEvent` for tutorial steps and `LogFunnelStepEvent`
for named funnels. For each step record players entering, players completing,
drop-off and time taken. Work on the biggest absolute drop first: a step losing
half of new players outranks a late step losing half of the few who reached it.
Segment by device class, because mobile tutorial friction hides inside blended
numbers.

## Cohorts, not DAU

A cohort is the players who first joined on a given day. Retained on day N means
they played on cohort day plus N; state the minimum session rule you use and keep
it constant. Report the cohort size next to every percentage. Small cohorts
swing wildly, and a decision made on 40 players is noise with a chart.

Compare equal windows before and after a change. A launch spike or a weekend is
not a retention improvement. DAU mixes acquisition and retention into one number
and hides both.

## Reconcile the economy

Log every currency source and sink with `LogEconomyEvent`: flow type, amount,
ending balance, transaction type, item. Sum sources and sinks per currency per
day and compare with design intent. A source with no design owner is how
inflation and dupes first appear in data. A sink nobody uses is a system that is
not doing its job.

## Experiments

One variable, a metric and a window decided before launch, server-side
assignment stored per player, and no peeking. Report the effect with cohort
sizes. Never run a price or reward experiment that deceives players, and check
current policy before testing anything that touches real purchases.

## The review cadence

- **Weekly:** dashboard retention, session time and revenue; funnel drop-offs;
  economy totals; event volume. A silent event usually means a broken deploy,
  not a quiet week.
- **Monthly:** cohort trends, the decision log, schema cleanup.
- **Every release:** tag the version and watch the first cohorts separately.

End every analysis with one line: question, cohort, window, result, decision.
Without that line the same argument returns next month with new adjectives.

## Do this now

Write one question, one event name, one field, and the decision it would change.
Then find the server function where that fact happens and log it there. If you
cannot name the function, the event does not exist yet.

## Failure modes

- Quoting another game's retention or conversion numbers as a target.
- Logging outcomes on the client, then trusting the funnel.
- Free-form field values that explode cardinality and leak personal data.
- Redefining an event silently and lying to your own trend line.
- Treating DAU as retention, so acquisition spikes hide churn.
- Deciding strategy on a cohort small enough to be noise.
- Unlogged currency sources, which is invisible inflation.
- Letting an analytics error break gameplay.
- Logging everything, then querying nothing.
- No decision log, so the same debate returns every month.

Handoff: `skills/roblox-analytics-retention` for the schema, funnels and review
process, [28 Monetization](28-monetization.md) for purchase metrics,
[30 Community and live operations](30-liveops.md) for qualitative feedback, and
[32 Troubleshooting](../part-6-reference/32-troubleshooting.md) when an event
goes silent.
