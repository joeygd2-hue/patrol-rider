---
aliases: [Content Maturity, Experience Guidelines, Community Standards]
tags:
  - roblox-dev
  - compliance/content
type: concept
last_updated: 2026-12-12
status: complete
---
# Content Maturity and Guidelines
> Every experience declares a content maturity label through a questionnaire, and must follow Roblox's Community Standards and policies, which determine who can play it and which features it may use.

Up: [[MOC_Monetization_Compliance]]

## Overview
Roblox asks creators to describe their experience (violence, fear, crude humor, social features, real-money or random-item mechanics, and so on) and derives a maturity label from the answers. The label controls discovery and who may join, and some features are restricted by label or by player age. The questionnaire, label names and age gates have changed several times; check current docs for the current system. Inaccurate answers risk moderation action, so answer for the content that can actually appear in your game, including user-generated content.

## How it works
- **Questionnaire**: complete it in Creator Hub for each experience; update it when you add features or events.
- **Community Standards**: rules on safety, civility, illegal activity, deceptive practices, privacy and more apply to everything: assets, UI text, chat, ads and monetization.
- **Feature gating**: some features (social, voice, paid random items, ads, links) depend on player age or region. Read policy flags with [[PolicyService_and_Paid_Random_Items]]-style checks and respect them server-side ([[Server_Authority]]).
- **User text**: filter everything players can see from others ([[Text_Filtering_TextService]]).
- **Moderation of assets**: uploaded images, audio and meshes are reviewed; do not use unlicensed or misleading content. Beware free models carrying hidden code ([[Backdoors_and_Malicious_Models]]).
- **Marketing**: thumbnails, descriptions and in-game purchase copy must be truthful and not mislead younger players.
- **Monetization fairness**: do not mislead about what a purchase includes ([[Developer_Products]], [[Gamepasses]], [[Price_Optimization]]).

## Gotchas and best practices
- Treat compliance as a release checklist item: before each content update re-read your questionnaire answers ([[Creator_Dashboard_Metrics]] can show audience age mix).
- Do not hard-code assumptions about player age; query policy per player.
- Update the description for gameplay features such as trading, gifting or randomized rewards.
- Keep a moderation path for reports, such as an in-game report system and logs ([[Anti_Cheat_Architecture]] covers adjacent tooling).
- Avoid collecting personal information in experiences ([[Privacy_GDPR_and_Data_Deletion]]).
- Localized text and cultural context matter ([[Accessibility_and_Localization]]).
- UGC and avatar commerce have separate rules ([[UGC_and_Avatar_Marketplace]]).
- If unsure about a rule, check the official docs and DevForum rather than guessing: https://create.roblox.com/docs

## Related
- [[PolicyService_and_Paid_Random_Items]] — per-player policy flags
- [[Text_Filtering_TextService]] — mandatory filtering
- [[Privacy_GDPR_and_Data_Deletion]] — personal data
- [[UGC_and_Avatar_Marketplace]] — UGC rules
- [[Backdoors_and_Malicious_Models]] — asset hygiene
