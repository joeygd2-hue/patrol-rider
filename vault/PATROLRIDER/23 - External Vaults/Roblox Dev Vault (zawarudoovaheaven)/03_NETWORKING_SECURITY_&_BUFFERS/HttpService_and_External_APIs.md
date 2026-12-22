---
aliases: [HttpService, RequestAsync, HTTP Requests]
tags:
  - roblox-dev
  - networking/http
type: api
last_updated: 2026-12-12
status: complete
---
# HttpService and External APIs
> HttpService lets servers call external web APIs and encode/decode JSON, subject to rate limits and security rules.

Up: [[MOC_Networking_Security]]

## Overview
Use `HttpService` to reach your own backend, webhooks (Discord alerts, analytics), or public APIs. It is server-only: never expect it from clients, and never put credentials in client-visible code. Requests need HTTP enabled in Game Settings ("Allow HTTP Requests"). Credentials belong in the [[Secrets_Store]]; for cross-server communication within Roblox prefer [[MessagingService]] or [[Open_Cloud]].

## Key API
- `HttpService:RequestAsync({ Url, Method, Headers, Body })` returns a table with `Success`, `StatusCode`, `StatusMessage`, `Headers`, `Body`. Prefer it over `GetAsync`/`PostAsync` for status codes and headers. It yields and can throw on network failure, so `pcall` it ([[Error_Handling_pcall_xpcall]]).
- `JSONEncode` / `JSONDecode` convert tables and strings. Only plain data survives (no Instances, functions or mixed tables); decode can error on bad input.
- `GenerateGUID(false)` creates unique ids, useful for idempotency keys ([[Economy_Exploit_Prevention]]).
- **Limits:** a per-server request cap exists (historically about 500 per minute); responses and requests have size limits; some Roblox domains are blocked. Check current docs.
- **Reliability:** retry with exponential backoff on 429 and 5xx, respect `Retry-After`, and queue requests ([[Task_Library]]) to avoid bursts.
- **Proxying:** game servers cannot call the legacy roblox.com web APIs, so people used proxies. Many [[Open_Cloud]] endpoints (apis.roblox.com) can now be called straight from HttpService, with an API key from the Secrets Store where needed; check current docs for which ones. Do not trust third-party proxies with secrets.

## Example
```lua
--!strict
local HttpService = game:GetService("HttpService")

local function postJson(url: string, payload: { [string]: any }): (boolean, any)
	local ok, res = pcall(function()
		return HttpService:RequestAsync({
			Url = url,
			Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode(payload),
		})
	end)
	if not ok then return false, res end
	if not res.Success then return false, res.StatusCode end
	local decoded, data = pcall(HttpService.JSONDecode, HttpService, res.Body)
	return decoded, data
end
```

## Gotchas and best practices
- Never send player-private data to third parties without a privacy basis; see [[Privacy_GDPR_and_Data_Deletion]].
- Validate and bound everything you decode from external sources; treat it as untrusted.
- Do not hardcode API keys or webhook URLs in scripts; use [[Secrets_Store]].
- Throttle webhook calls; a loop that posts per-event will hit limits and get blocked.
- HTTP calls do not work from the client; do not design features around them.
- Failed requests must not block gameplay; run them on a separate thread ([[Task_Library]]).

## Related
- [[Secrets_Store]] — safe credentials
- [[MessagingService]] — in-platform pub/sub
- [[Open_Cloud]] — Roblox's external API
- [[Error_Handling_pcall_xpcall]] — handle failures
- [[Task_Library]] — non-blocking calls
- [[Privacy_GDPR_and_Data_Deletion]] — data sent out
- [[Economy_Exploit_Prevention]] — idempotency keys
- [[Server_Validation]] — untrusted responses
