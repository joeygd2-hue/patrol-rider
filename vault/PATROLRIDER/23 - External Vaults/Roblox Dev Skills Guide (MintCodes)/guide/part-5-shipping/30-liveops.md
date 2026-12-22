# 30 Community and live operations

Launch is the first day of the job, not the last. A live game is a service.
Players arrive with bugs, opinions and expectations, and the team's work is to
triage, fix, communicate and repeat at a cadence it can actually sustain.

## Pick a cadence you can keep

Weekly, biweekly or monthly, your choice, kept honestly. A short update that
lands on time beats a promised big update that slips twice. Patch notes say what
changed, what was fixed and what is still broken. A bugfix is not a "massive
update".

Version every release and keep the previous known-good version identifiable.
Announce economy and progression changes before they land. Never silently
devalue something players earned; that is how a community stops believing the
next announcement.

## Three channels, three jobs

| Channel | Job | Rule |
|---|---|---|
| In game | essential information, controls, rules, known issues | must work without Discord |
| Store page | the promise that gets a player to join | true of the current build |
| Discord or community | discussion, bug reports, events, previews | moderated before it is public |

Essential information cannot live only on Discord. Some players cannot join, and
some should not be directed there at all. Mirror the important parts in game.

## Discord, policy first

Read the current Roblox rules on off-platform communication and social links
before you build or publicise anything. Write down the date you checked and what
the rules allow for your audience. Discord's own minimum age and server-owner
duties apply on top of that.

Then apply the hard lines:

- No in-game rewards for joining Discord.
- No codes that only exist off-platform, especially for a young audience.
- No "DM staff" support funnel for minors.
- No passwords, cookies or two-factor codes, ever. Legitimate account linking
  uses OAuth or an in-game code, and stores only the id mapping.
- Webhook URLs are secrets. Server config only, never a client script, a public
  repo or a message. Rotate on leak or when staff leave.

If the audience is young, this section is the most important one in the chapter.
Everything else can be fixed later. A policy mistake aimed at children cannot.

## Structure and permissions

```text
#welcome-and-rules   pinned rules and safety warnings
#announcements       staff and webhook only
#patch-notes         staff only, version tagged
#general             slowmode ready
#bug-reports         structured template, status tags
#feedback
#support-faq         read-only, points at official support
staff only: #mod-log, #mod-chat, #webhook-alerts
```

Fewer active channels beat twenty dead ones. Merge until each channel has a
daily reason to exist.

Least privilege for the default role: no mentions of everyone, no links or
embeds if spam is a problem. Separate Moderator, Admin and Owner roles. Scope
bots to their function and audit permissions before inviting one; a fun bot with
Administrator is a takeover waiting for a bad day.

## Moderation

Before the invite link goes anywhere public:

- AutoMod keyword lists for slurs, scam phrases and invite links, plus mention
  spam limits and raid protection.
- Slowmode presets per channel and a lockdown procedure someone has actually
  run once.
- A mod log with every timeout, kick and ban, with reason and moderator.
- An escalation ladder: warn, timeout, kick, ban, with instant-ban categories
  for NSFW, scams, posting personal data and raids.
- A report path members can find, and mods who acknowledge reports.
- A coverage rota across timezones. If hours are uncovered, set slowmode to
  match reality instead of pretending.

Growth that outpaces moderation capacity is a risk metric, not a success metric.

## Webhooks from the game

Use webhooks for update announcements, event starts, milestones and staff
alerts. Not for per-player joins, which do not scale and leak play patterns.

```lua
-- server only: the URL lives in server config, never ReplicatedStorage
local HttpService = game:GetService("HttpService")

local ok, result = pcall(function()
	return HttpService:RequestAsync({
		Url = Secrets.AnnounceWebhook,
		Method = "POST",
		Headers = { ["Content-Type"] = "application/json" },
		Body = HttpService:JSONEncode({
			content = "Update 0.4.0 is live. Patch notes in the game menu.",
		}),
	})
end)
if not ok or result.StatusCode >= 400 then
	warn("[Discord]", result and result.StatusCode or "request failed")
end
```

That is the smallest correct version. In production, queue and batch messages,
respect a 429 response and its retry delay, use fixed templates, escape any
player-supplied text, and use a separate webhook for staff alerts. If the game
runs many servers, announce from one designated source, not from every server at
once.

## Support intake that closes

A bug report needs five things: game version and place, device or platform,
steps to reproduce, expected versus actual, and a screenshot or clip with no
personal information. Use a forum channel or thread template with tags, and
status tags for acknowledged, fixed and won't fix. Name one person who triages
and how often.

Stale reports get a status, not silence. "We have not looked yet" is a status.

Never grant items, unbans or restorations in a DM. Those decisions come from
server logs and authorised staff, with a record. Staff never ask for a password
or a two-factor code, and the pinned rules say so.

## Reading feedback without being steered by it

Separate bug reports from design opinions. A bug report is a fact with steps. A
design opinion is an argument, and arguments are decided with data plus taste,
not by volume.

Analytics tells you how many players hit a problem and where. The community
tells you why it feels bad. Neither replaces the other. The loudest channel is
not the median player, and a Discord regular with 400 messages is still one
player.

Keep a decision log: question, evidence, decision, date. It ends the monthly
argument about the same feature and lets new team members see why the game is
the way it is.

## Events and giveaways

An announcement answers four questions: what, when with a timezone, where in
game, and what the player needs to do. Check both Roblox and Discord promotion
rules before posting. No giveaways that facilitate off-platform trading or
value transfer, and no Robux or item giveaways that turn your community into a
market for scams.

## Incidents

| Incident | First response |
|---|---|
| Raid or spam flood | slowmode and lockdown, tighten AutoMod, purge, log |
| NSFW posted | delete, ban, check rejoin alts, log |
| Staff impersonation | warn in announcements, ban, report to Discord |
| Personal data posted | delete immediately, do not quote it, timeout or ban |
| Webhook URL leaked | delete and rotate the webhook, audit posts, find the leak |
| Minor safety concern | follow the platform reporting paths, escalate, do not investigate alone in DMs |

Write the first response down while nothing is on fire. During the incident is
the wrong time to invent a process.

## Sunset

If you stop working on the game, announce it clearly, archive the patch notes,
and decide what happens to the community and servers openly. Vanishing teaches
players not to trust the next thing you make. A short, honest ending is part of
operating a live game.

## Do this now

Write your escalation ladder and the coverage rota for the next seven days. Name
one person per day and the hours they cover. If there are uncovered hours, set
slowmode for them now, before the first raid finds the gap.

## Failure modes

- Directing minors off-platform against current policy.
- Credential "verification" that teaches players to hand over passwords.
- A webhook URL in client code or a public repo, then impersonation spam.
- Unmoderated growth: raids and NSFW in a community for children.
- One webhook per event until the channel is muted or the webhook is banned.
- Support through DMs, with no audit trail and inconsistent decisions.
- A bot with Administrator, one compromised token away from losing the server.
- Essential information only on Discord, excluding the players who need it.
- Growth celebrated while moderation capacity stays flat.

Handoff: `skills/roblox-community-discord` for the full structure, moderation
and webhook implementation, `skills/roblox-analytics-retention` for the numbers
behind the feedback, `skills/publishing-launch-checklist` for launch timing, and
[31 Glossary](../part-6-reference/31-glossary.md) when a term in a player report
is unfamiliar.
