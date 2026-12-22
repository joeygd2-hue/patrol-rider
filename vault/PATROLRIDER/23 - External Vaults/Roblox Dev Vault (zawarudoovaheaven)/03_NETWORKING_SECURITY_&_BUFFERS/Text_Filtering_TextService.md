---
aliases: [FilterStringAsync, TextChatService Filtering]
tags:
  - roblox-dev
  - networking/filtering
  - compliance/text
type: api
last_updated: 2026-12-12
status: complete
---
# Text Filtering TextService
> All user-generated text shown to other players must be filtered through Roblox's text filter, via TextService or TextChatService.

Up: [[MOC_Networking_Security]]

## Overview
Roblox requires filtering for text that other users can see (names of pets, signs, custom messages, tags). Unfiltered display can get your experience moderated, and the filter is also tuned per recipient (age and chat settings). Chat through the default chat system is filtered automatically by `TextChatService`; custom text paths are your responsibility. See [[Content_Maturity_and_Guidelines]] for policy context and [[Privacy_GDPR_and_Data_Deletion]] for data rules.

## Key API
- `TextService:FilterStringAsync(text, fromUserId, textContext)` returns a `TextFilterResult`. It yields and can fail, so wrap in `pcall`.
- From the result: `GetChatForUserAsync(toUserId)` for chat-like messages to a specific recipient, `GetNonChatStringForBroadcastAsync()` for text everyone sees (signs, pet names), and `GetNonChatStringForUserAsync(toUserId)` for per-user non-chat text.
- Filter on the server, store the filtered text, and display only filtered output; never send the raw string to other clients.
- When the filter fails, show nothing or a placeholder rather than the raw text.
- Names saved to [[DataStoreService]] should be stored raw and re-filtered at display time where policy requires, or stored filtered; check current docs for guidance on re-filtering.
- Rate-limit submissions ([[Rate_Limiting]]); filtering costs time and quota.

## Example
```lua
--!strict
local TextService = game:GetService("TextService")

local function filterForAll(raw: string, author: Player): string?
	local ok, result = pcall(function()
		return TextService:FilterStringAsync(raw, author.UserId, Enum.TextFilterContext.PublicChat)
	end)
	if not ok then return nil end
	local ok2, text = pcall(function()
		return result:GetNonChatStringForBroadcastAsync()
	end)
	return if ok2 then text else nil
end
```

## Gotchas and best practices
- Validate length first ([[Server_Validation]]); filter after.
- Filtering is for display, not for trust; filtered text can still be malicious data like long strings.
- Do not filter on the client and send it up; the server must do it.
- Tags and overhead names are filtered text too.
- Cache results by (text, author) to avoid repeat calls.
- Failures happen; do not block gameplay on filter errors.

## Related
- [[Content_Maturity_and_Guidelines]] — policy background
- [[Privacy_GDPR_and_Data_Deletion]] — data handling
- [[Server_Validation]] — pre-filter checks
- [[Rate_Limiting]] — limit submissions
- [[DataStoreService]] — storing names
- [[MessagingService]] — cross-server text
- [[Accessibility_and_Localization]] — localized text
