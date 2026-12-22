# 33 Checklists

Four gates, in order. Each one is a stop sign, not a suggestion. A box is only
ticked when there is evidence: console output, a screenshot, a version number, a
named person. "Tested" is not evidence. "Tested on a phone, fresh account, save
survived a rejoin, clip at `vault/06 Playtests/`" is.

| Gate | Protects against | Sign-off |
|---|---|---|
| Pre-playtest | wasting a tester's time and learning nothing | the builder |
| Pre-publish | launching a broken or misleading page | the publisher |
| Pre-monetization | taking money you cannot reliably deliver | the owner |
| Pre-update | breaking live data or trust with a release | the release owner |

## Pre-playtest

Before a stranger, or a fresh account, touches the build.

- [ ] Build is in a private or test place, not pointed at live player data
- [ ] Join works from a fresh account, not an admin or studio character
- [ ] Spawn is safe: no fall-through, no instant death, no geometry trap
- [ ] The first 60 seconds contain a visible goal, not a menu tour
- [ ] Controls are explained in game, not only in your head
- [ ] Save and load tested: leave, rejoin, progress persists
- [ ] No known save-loss or duplication bug
- [ ] One cheat attempt fails: a forged remote does not change currency or score
- [ ] Console has no unhandled errors; warnings are triaged or listed
- [ ] Phone preset pass: text readable, buttons reachable, nothing overlapping
- [ ] Sound-off pass: the game is understandable muted
- [ ] Reset and restart work without reloading the place
- [ ] A player leaving mid-round does not break the round for others
- [ ] Feedback questions written: three specific questions, not "what do you think"
- [ ] Known issues list and report route shared with the tester
- [ ] Tester account is fresh, with no admin or test-only powers
- [ ] Session length and observation plan written: what you will watch, not ask

## Pre-publish

Before the experience becomes public, or a major update becomes the public face.

- [ ] Owner decided: group or personal. Moving later is painful
- [ ] Two-factor authentication on every account that can publish
- [ ] Permissions least privilege; ex-collaborators removed
- [ ] Name checked for trademark conflict and impersonation
- [ ] Places reviewed: start place correct, unused places private
- [ ] Every teleport destination tested end to end
- [ ] Current published version and previous known-good version identified
- [ ] Revert path tested in private, by the person who would use it
- [ ] Icon 512 by 512 or larger, readable at small size, works on light and dark
- [ ] Thumbnails 1920 by 1080, real gameplay, text clear of the bottom edge
- [ ] Pass and badge icons keep their important art inside the circle crop
- [ ] Description is true of today's build: features, controls, support route
- [ ] No invented player counts, awards, endorsements, or fake "NEW" labels
- [ ] Maturity questionnaire answered truthfully, dated, submitter recorded
- [ ] Licence audit complete; every unknown-provenance asset removed
- [ ] Audio licences checked, since audio is the highest-risk category
- [ ] Report route reaches a human queue; rules posted in plain language
- [ ] Moderation rota staffed for the launch window; ban and appeal process written
- [ ] Analytics events firing in test; error log watched by a named person
- [ ] Max players set deliberately and tested at that count, not left at default
- [ ] Rollback triggers, owner and comms draft written
- [ ] Announcement drafted and scheduled after the go-live check, not before
- [ ] Fresh-account test on phone and desktop, sound off, first reward reached

## Pre-monetization

Before a single real Robux can be spent.

- [ ] The core loop is fun without spending. Answer honestly, not defensively
- [ ] Exactly one `ProcessReceipt` assignment, server-side
- [ ] Receipts route by `ProductId` from one config module
- [ ] `PurchaseId` recorded in the profile before acknowledging
- [ ] Duplicate receipt returns `PurchaseGranted` without granting again
- [ ] Grant and record happen before `PurchaseGranted`, with no yield between
- [ ] `NotProcessedYet` returned when the player or profile is not ready
- [ ] Unknown `ProductId` logged and not acknowledged
- [ ] `ProcessedPurchases` exists in the profile template and in reconcile
- [ ] `UserOwnsGamePassAsync` is `pcall`-wrapped and cached per session
- [ ] `PromptGamePassPurchaseFinished` refreshes the cache and applies benefits
- [ ] Benefits are applied on the server from the cache; the client only reflects
- [ ] All pass and product IDs live in one config; no magic numbers elsewhere
- [ ] Prices fetched with `GetProductInfo`, cached, with an error state in the UI
- [ ] Paid random items show odds from the real loot table
- [ ] `PolicyService` restriction checked, with fail-safe treatment on error
- [ ] No pay-to-win basics; core progression remains earnable
- [ ] No fake discounts, resetting timers, or dark patterns
- [ ] Owned, restricted and purchase-failed states all designed
- [ ] Test purchase paths rehearsed in a test experience
- [ ] Every purchase traceable by `PurchaseId` in server logs
- [ ] Economy impact checked: currency packs do not break sources and sinks
- [ ] Shop announcement and patch note drafted before the shop goes live

## Pre-update

Before a release reaches the live experience.

- [ ] Version number bumped, printed at server start, included in error reports
- [ ] Changelog written: what changed, what was fixed, what is still broken
- [ ] Schema changed? A migration is written and tested on a copy of real data
- [ ] Old save loads under the new code
- [ ] New save still loads if the release is rolled back, or rollback is ruled out
- [ ] Stored data size measured, nowhere near the per-key limit
- [ ] Tested in private, then closed test, with exit criteria met
- [ ] Performance compared with the previous build on the lowest supported device
- [ ] Analytics tagged with the version; cohorts can be compared after release
- [ ] Economy and progression changes announced before they land
- [ ] Nothing earned by players is silently devalued
- [ ] Previous known-good version identified; revert path tested
- [ ] Low-risk window chosen for your audience, with staff online afterwards
- [ ] Rollback owner named, reachable, and knows the triggers
- [ ] Moderation queue clear before the update lands
- [ ] Community post drafted with what, when in a timezone, where, and what to do

## If a box is unticked

| Unticked area | Move |
|---|---|
| Save or load, migration, rollback | Do not ship. Data loss is the one bug players do not forgive |
| Purchase granting or idempotency | Do not enable sales. Disable the shop UI until fixed |
| Packaging or questionnaire | Fix before public. Do not promote a page you know is false |
| Performance on the lowest device | Test before launch; if it crashes, reduce content or delay |
| Moderation coverage | Delay promotion or shrink the release window |
| Licence provenance | Remove or replace the asset. "Probably fine" is not a licence |

Handoff: [32 Troubleshooting](32-troubleshooting.md) when a gate fails,
[26 Performance](../part-5-shipping/26-performance.md) for the device pass,
[29 Publishing](../part-5-shipping/29-publishing.md) for the launch runbook, and
`skills/publishing-launch-checklist` for the full version of these gates.
