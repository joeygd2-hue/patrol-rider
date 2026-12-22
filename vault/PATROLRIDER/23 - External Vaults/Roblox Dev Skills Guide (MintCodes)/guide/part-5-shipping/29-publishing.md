# 29 Publishing

Publishing is a set of claims. The icon claims what the game looks like, the
description claims what you do, the questionnaire claims who it is for, and the
publish button claims it is ready. Publishing well is making each claim true and
being able to prove it.

## Stage the release

| Stage | Who is in it | Exit criteria |
|---|---|---|
| Private | the team | save and load work, join flow works, core loop runs |
| Closed test | named testers, group members | a fresh tester reaches the first reward unaided on a phone |
| Soft public | anyone, with no promotion | error log clean, no save failures, first-session completion observed |
| Public | everyone | packaging final, moderation staffed, rollback rehearsed |

Write the criteria down before the stage starts. "No known save-loss bug" is a
criterion. "It feels ready" is a mood.

## The dashboard pass

- Owner decided: group or personal account. Moving ownership later is painful.
- Places reviewed: start place correct, unused places private, teleports tested.
- Permissions least privilege. Remove ex-collaborators. Two-factor
  authentication on every account that can publish.
- Version history understood; test the revert path in private before launch.
- Pass and product IDs in the dashboard match the IDs in your config module.

## Packaging that tells the truth

The store page is a promise. Every element must be true of the build a player
joins today, not the roadmap.

**Icon.** 512 by 512 or larger, square, per Roblox's thumbnails page
(`production/publishing/thumbnails`). It is shown as small as roughly 150 by 150
in lists. One subject, strong contrast on light and dark backgrounds, zero to
three words. Test it small before you upload.

**Thumbnails.** 1920 by 1080, 16:9. Non-16:9 uploads are stretched, so crop
deliberately. Up to 10 images or videos. The first thumbnail is the promise: the
core fun in one frame, staged from real gameplay. Keep text away from the bottom
edge and corners, where metadata can cover it. Home-page thumbnails must be under
3 MB.

**Pass and badge icons.** Pass icons are shown as a circle and badge icons are
cropped to a circle. Keep important art inside the circle; corners are cut.

**Description.** Hook sentence, what you do, features that exist now, controls
for keyboard, gamepad and touch, an update note, a support route. No invented
counts, awards or endorsements, no "NEW" on old content.

Every image passes moderation before players see it. Upload early, not on launch
morning.

The honesty test: a player who joins should say "this is what was shown" within
the first minute. If a feature is not in the build, it is not in the description.

## The maturity questionnaire

Answer the questionnaire truthfully for the content present: violence, fear,
humour, gambling-like mechanics, user-generated content, chat. Re-answer it when
content changes materially: new combat, horror, paid random items, UGC.

Keep a dated record of the answers and who submitted them. Never under-declare
to reach a larger audience. Misclassification risks moderation action and, worse,
exposes younger players to content their guardians did not agree to.

Check current guidance for paid random items, trading, off-platform links and
advertising to younger players; these areas change, so verify at launch.

## Audit the licences

| Asset | Type | Source | Licence | Attribution | Verified by / date |
|---|---|---|---|---|---|
|  | model, audio, image, font, code | self-made, marketplace, library, commissioned |  |  |  |

List everything not made by the team, including "free" toolbox items. Record who
made it, what the licence allows, whether commercial use is permitted, whether
attribution is required, and whether redistribution is restricted.

Audio is the highest risk. Use audio you made, licensed for this use, or from a
library whose terms you read. "Royalty-free" somewhere does not clear it
everywhere. Commissioned work needs a written agreement on ownership, payment and
marketing use; a chat message is weak evidence.

Unknown provenance means remove or replace. Know where takedown notices arrive,
who answers, and how fast you can swap an asset. Never re-upload removed content
to evade a strike.

## Moderation before players

- A report route that reaches a human queue.
- Admin tooling tested, with least privilege. Abuse of admin powers is itself a
  moderation incident.
- Chat filtering verified, and rules posted in plain language in game and in the
  description.
- A ban and appeal process: evidence kept, appeal route, who decides.
- UGC surfaces filtered and reviewed for abuse before they go public.
- A launch rota: who is online when, the escalation path, and one person who can
  pause promotion or make the experience private.

## Measure from day one

Define the events before launch; week one cannot be measured retroactively.
Decide which dashboard answers which decision before traffic arrives.

## Rollback, rehearsed

Triggers: save loss or duplication, purchase failures, join failures, a severe
exploit, a moderation emergency, or the wrong build published.

Steps: the named owner decides, revert to the last known-good version in the
dashboard, handle players still in old servers, post what happened and what
players kept or lost, fix in private, re-stage through closed test.

Two cautions. Rollback can corrupt data if the newer build wrote a newer save
schema, so ship schema changes with a migration plan tested on a copy. Making
the experience private is a valid rollback: a short honest closure beats a broken
public game.

Print a version constant once at server start and include it in error reports.
When a player says "it is broken", the first question is which build they were
on.

## Launch day

Before flipping public: final build published and version recorded, fresh-account
join test on phone and desktop with sound off, save and load verified, one test
purchase, report route tested, packaging honesty check, questionnaire current,
analytics firing, error log watched, moderation rota staffed, rollback owner
reachable, known-issues note drafted, and the announcement written but scheduled
after the go-live check.

First hours: watch errors, server counts, save failures and reports. Log every
issue with its version. Fix forward only for small safe fixes; otherwise use the
rollback triggers.

First week: daily review of errors, moderation queue, economy and tutorial
drop-off. One honest update post about what you heard and what changes next.
Then a retro and an update to this checklist.

## Do this now

Open version history and identify the current published version and the previous
known-good one. Confirm you could revert; if that takes over ten minutes, it is a
launch blocker.

## Failure modes

- Clickbait packaging: joins arrive, trust and ratings crater.
- Questionnaire drift: content grew scarier or more violent, rating stayed old.
- Toolbox roulette: unlicensed models or audio cause a takedown mid-launch.
- An unstaffed launch: reports pile up while the team sleeps.
- No rollback rehearsal: the revert path is discovered during the incident.
- Analytics as an afterthought: week-one questions unanswerable forever.

Handoff: `skills/publishing-launch-checklist` for the full launch plan and
licence audit, `skills/roblox-docs-retrieval` for current policy and thumbnail
specs, `skills/anti-exploit-security` for the exploit surface, and
[30 Community and live operations](30-liveops.md) for the week after.
