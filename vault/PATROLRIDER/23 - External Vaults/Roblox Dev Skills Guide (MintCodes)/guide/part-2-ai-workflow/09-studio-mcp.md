# 09 Studio MCP reference

MCP (Model Context Protocol) is how an AI client talks to Roblox Studio. The
server is built into Studio: it is not a plugin you install and not a
third-party bridge.

## What it enables

With a connection, the agent can read the place, edit scripts, run Luau, start
and stop playtests, read the console, take screenshots, and insert assets. It
closes the loop from chapter 06 without a human copying errors back and forth.

The security consequence is immediate: an MCP connection can change your
place. Chapter 12 is not optional reading.

## Enabling it

1. Open Studio and sign in.
2. Open Assistant.
3. Three dots, then **Manage MCP Servers** (older versions: Settings, MCP
   Servers).
4. Turn on **Enable Studio as MCP server**.
5. Open **Quick connect** and turn on your client: Claude Code, Cursor, Codex
   CLI, VS Code, Gemini CLI, Antigravity, Claude Desktop.

Roblox also publishes an official plugin for Claude Code, Claude desktop and
ChatGPT/Codex. In Claude Code: `/plugin`, search **Roblox Studio**, install.
In Codex CLI: `codex plugin marketplace add Roblox/roblox-studio-agent-plugin`.

Manual configuration, Windows:

```json
{
  "mcpServers": {
    "Roblox_Studio": {
      "command": "cmd.exe",
      "args": ["/c", "%LOCALAPPDATA%\\Roblox\\mcp.bat"]
    }
  }
}
```

macOS:

```json
{
  "mcpServers": {
    "Roblox_Studio": {
      "command": "/Applications/RobloxStudio.app/Contents/MacOS/StudioMCP"
    }
  }
}
```

The server runs locally and speaks stdio. Studio must be running. Web clients
cannot reach it.

## The tools, grouped

Read-only:

| Tool | Use |
|---|---|
| `list_roblox_studios` | Find open Studio instances and their `studio_id` |
| `get_studio_state` | Play state and available data model types |
| `get_console_output` | Output log: errors, warnings, prints |
| `script_read` | Read a script by dot path, whole or a line range |
| `script_search` | Find scripts by name, fuzzy, up to 10 results |
| `script_grep` | Search a pattern across all scripts, up to 50 matches |
| `search_game_tree` | The instance hierarchy as flat JSON, filterable |
| `inspect_instance` | All readable properties and attributes of one instance |
| `screen_capture` | Viewport screenshot, optional camera position, can record during playtest |
| `http_get` | Fetch allowed Roblox documentation URLs |
| `skill` | Retrieve Roblox's own built-in skill material |

Mutating:

| Tool | Use |
|---|---|
| `execute_luau` | Run Luau with a chosen data model type: Edit, Client, Server |
| `multi_edit` | Several script edits in one operation; creates scripts if missing |
| `insert_asset` | Insert by numeric asset id |
| `generate_mesh`, `generate_material`, `generate_texture`, `generate_avatar`, `generate_animation` | AI asset generation |
| `generate_procedural_model` | Build from primitives, optional reference image |
| `upload_image` | Upload images from URLs to the asset server |
| `start_stop_play` | Start or stop playtesting |
| `character_navigation`, `user_keyboard_input`, `user_mouse_input` | Drive the player for testing |
| `subagent` | Explore or playtest subagents |
| `open_place`, `save_place`, `close_place`, `list_place` | Place management |
| `open_cloud_invoke` | Call Open Cloud APIs without a key, within granted scopes |
| `create_skill`, `edit_skill` | Write Studio-side skills |

Every call takes a `studio_id`. Call `list_roblox_studios` first, and again
after closing a place, because the id can change.

## A working loop

```
list_roblox_studios                       -> pick the instance
search_game_tree { path: "Workspace" }    -> see what exists
script_read { path: "ServerScriptService.Main" }
multi_edit                                -> make the change
start_stop_play { start: true }
get_console_output                        -> read errors
screen_capture                            -> see the result
start_stop_play { start: false }
save_place                                -> never publishes
```

`save_place` never publishes. Publishing stays a human action. That
separation is deliberate and worth preserving in your own workflows.

## Limits worth knowing

- One place per Studio instance. Opening another closes the current one.
- Playtest automation works across teleports inside the same experience.
- `execute_luau` with `Edit` changes the place; use `Server` or `Client` when
  you want runtime state instead.
- Screenshots are cheaper than video. Use video only for motion problems:
  stutter, flicker, timing.
- Asset generation costs Robux or quota on some accounts. Check before
  generating 40 variants.

## Security rules for the connection

- Only connect clients you would let edit your place.
- Read the tool result before the next call; a failed edit followed by a
  playtest wastes a cycle and can mask the real error.
- Do not let an agent run `execute_luau` copied from a forum post. Read it.
- `open_cloud_invoke` uses your granted scopes. Grant the minimum.
- Disable the server when you are not using it. It is a listener on your
  machine.

## Failure modes

- Tools missing: Studio or the client is out of date, or the JSON has a
  trailing comma.
- Connected but no tools: wrong `studio_id`, or the place is closed.
- Edits do not appear: the agent wrote to a file Rojo is not syncing, or Rojo
  is not running.
- Playtest hangs: a dialog in Studio is waiting for a human, often a save
  prompt during `close_place`.

## Do this now

Connect your client, then ask it to list open Studio windows and read one
script. If both work, the loop from chapter 06 is available to you.

Handoff: `skills/roblox-mcp-workflow` for the full sequence,
[12 Agent safety](12-agent-safety.md) before you let it edit.
