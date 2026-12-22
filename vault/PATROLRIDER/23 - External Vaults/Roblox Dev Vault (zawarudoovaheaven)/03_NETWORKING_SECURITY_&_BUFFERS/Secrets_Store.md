---
aliases: [HttpService GetSecret, API Key Storage]
tags:
  - roblox-dev
  - security/secrets
  - networking/http
type: api
last_updated: 2026-12-12
status: complete
---
# Secrets Store
> The Secrets Store keeps API keys server-side and injects them into HTTP requests without exposing the value to scripts.

Up: [[MOC_Networking_Security]]

## Overview
Anything inside a script, ModuleScript or replicated asset can be read by someone with source access, a stolen place file, or a [[Backdoors_and_Malicious_Models|backdoor]]. The Secrets Store holds credentials encoded and scoped to the experience; scripts get an opaque handle via `HttpService:GetSecret`. Use it for [[HttpService_and_External_APIs]] calls to your own backend, webhooks and third-party APIs. How secrets are created, domain-scoped and permitted can change, so check current docs.

## Key API
- Create a secret in the Creator Dashboard (or Studio's Secrets UI) with a name and value, optionally restricting which domains it may be sent to.
- `HttpService:GetSecret("Name")` returns a Secret object, not a string. You cannot print or concatenate it meaningfully.
- Pass it in request headers or use helper methods such as `AddPrefix` (for `Bearer ` style values); the engine substitutes the real value when sending to an allowed domain.
- Secrets are only available on the server, and generally not usable in Studio local tests unless configured (check current docs).
- Rotate by editing the stored secret; no code change is needed.

## Example
```lua
--!strict
local HttpService = game:GetService("HttpService")

local function callBackend(path: string)
	local token = HttpService:GetSecret("BackendToken")
	return HttpService:RequestAsync({
		Url = "https://api.example.com" .. path,
		Method = "GET",
		Headers = {
			["Authorization"] = token:AddPrefix("Bearer "),
		},
	})
end
```

## Gotchas and best practices
- Never commit real keys to Git or put them in ReplicatedStorage; even private repositories leak.
- A secret only protects the key from reading, not from misuse: a malicious server script can still make authorized calls, so guard against [[Backdoors_and_Malicious_Models]].
- Give each integration its own key with minimum scope and rotate it periodically.
- Never log full request headers.
- For Open Cloud API keys used by CI, keep them in the CI secret store instead ([[GitHub_Actions_CI_CD]]).
- If a key leaks, revoke it first, then investigate.

## Related
- [[HttpService_and_External_APIs]] — where secrets are used
- [[Backdoors_and_Malicious_Models]] — how keys get abused
- [[Open_Cloud]] — API keys elsewhere
- [[GitHub_Actions_CI_CD]] — CI secret handling
- [[Server_Authority]] — server-only secrets
- [[Privacy_GDPR_and_Data_Deletion]] — handling data externally
- [[Error_Handling_pcall_xpcall]] — guarding GetSecret and requests
- [[Task_Library]] — non-blocking request threads
