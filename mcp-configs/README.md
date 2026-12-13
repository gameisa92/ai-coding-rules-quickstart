# MCP config templates (2026)

Ready-to-copy MCP server configs for the three agents that matter: Claude Code, Codex CLI and Cursor. They pair with the guide [How to Connect MCP Servers to Claude Code, Codex CLI and Cursor (2026)](https://techpulsedaily92.blogspot.com/2026/12/how-to-connect-mcp-servers-to-claude.html).

| Agent | File | Where it goes |
| --- | --- | --- |
| Claude Code | [`claude-mcp-example.json`](claude-mcp-example.json) | `.mcp.json` at the repo root (project scope) or `~/.claude.json` (user scope) |
| Codex CLI | [`codex-config-example.toml`](codex-config-example.toml) | `~/.codex/config.toml` |
| Cursor | [`cursor-mcp-example.json`](cursor-mcp-example.json) | `.cursor/mcp.json` in the project, or `~/.cursor/mcp.json` globally |

## Placeholders

Every value that looks like `${SOMETHING}` or `ghp_replace_me` is a placeholder. Replace it locally and keep the filled file out of git (`.mcp.json` and `.cursor/mcp.json` are worth adding to `.gitignore` once they hold tokens).

## The one mistake that costs an hour

In Claude Code, a server entry with a `url` but no `type` is read as stdio. The client then tries to launch `url` as a command, fails quietly and the tools never appear. Remote servers need `"type": "http"` (or `"sse"`) next to the URL:

```json
{ "type": "http", "url": "https://api.githubcopilot.com/mcp/" }
```

## Scope order

Claude Code loads servers from project `.mcp.json` first, then user scope, then local scope. A project entry with the same name wins, so renaming a server in one place is how you keep two variants side by side.

## License

MIT, same as the rest of this repo. Copy, edit, ship.
