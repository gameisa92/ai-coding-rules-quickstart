# 3-CLI MCP Setup Matrix: Claude Code, Codex CLI & Gemini CLI (2026)

One open standard, three config files. **Claude Code** keeps MCP servers in `.mcp.json` and `~/.claude.json`, **OpenAI Codex CLI** declares them under `[mcp_servers.<id>]` in `config.toml`, and **Google Gemini CLI** lists them under `mcpServers` in `settings.json`. Copy a server block from one CLI to another and it usually looks right — until one of the three quietly skips the server, or hands the literal text `${TOKEN}` to the server process.

Everything below is taken from first-party documentation checked on December 27, 2026: the [Claude Code MCP docs](https://code.claude.com/docs/en/mcp), the Codex CLI [sample configuration](https://learn.chatgpt.com/docs/config-file/config-sample.md) and [configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference), and Gemini CLI's [MCP server](https://geminicli.com/docs/tools/mcp-server.md) and [configuration](https://geminicli.com/docs/reference/configuration/) pages. Settings move fast; re-check the linked source before you copy a value.

## At a glance: the three MCP config files

| Dimension | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| User config | `~/.claude.json` (top level) | `~/.codex/config.toml` | `~/.gemini/settings.json` |
| Project config | `.mcp.json` (repo root) | `.codex/config.toml` (trusted repos only) | `.gemini/settings.json` |
| Server block | `mcpServers` | `[mcp_servers.<id>]` | `mcpServers` |
| Precedence / scope | Local (default) > Project > User > Plugin > claude.ai connectors | user file plus project file in trusted repos | user file, project file, system override (`/etc/gemini-cli/settings.json`) |
| Transports | `http` (`streamable-http` alias), `sse`, `stdio`, `ws` | stdio, Streamable HTTP | `httpUrl` (Streamable HTTP) > `url` (SSE) > `command` (stdio) |
| Env expansion | `${VAR}` / `${VAR:-default}` | `env = { }` is literal; `env_vars`, `bearer_token_env_var`, `env_http_headers`, `http_headers_helper` | `env` with `$VAR`, `${VAR}`, `%VAR%` (Windows) + automatic host redaction |
| Tool filtering | `permissions.deny`, `disabledMcpjsonServers` | `enabled_tools` allowlist → `disabled_tools` denylist; `omit_tools_from` | `mcp.allowed` / `mcp.excluded`; per server `includeTools` / `excludeTools` (exclude wins) |
| Default limits | 100 ms SIGTERM → 400 ms SIGKILL stop ladder | startup 10 s, tool 60 s | handshake 60 s, discovery 10 s, tool 600 s |

Two structural differences explain most of the confusion. Claude Code spreads one server list across two files and three scopes, while Codex and Gemini use one settings file per scope. And only Claude Code and Gemini CLI share the `mcpServers` wrapper key — Codex CLI uses TOML tables, so a JSON block from a server's README never transfers to it as-is.

---

## 1. Claude Code: `.mcp.json`, three scopes and the precedence order

`claude mcp add` defaults to `local`, stored inside `~/.claude.json` under the current project. `project` writes to `.mcp.json` at the repo root (meant to be committed). `user` lives at the top level of `~/.claude.json` and applies to every project.

| Order | Source | Where it is stored | Note |
| --- | --- | --- | --- |
| 1 | local (default) | `~/.claude.json`, per project | private to you, that project only |
| 2 | project | `.mcp.json` at the repo root | shared with the team through git |
| 3 | user | `~/.claude.json`, top level | every project on your machine |
| 4 | plugin | plugin-provided servers | ranked below user scope |
| 5 | claude.ai connectors | claude.ai account | lowest; above plugins in `claude -p`, Agent SDK and VS Code |

| `type` | Transport | Notes |
| --- | --- | --- |
| `http` | Streamable HTTP (recommended for remote) | `streamable-http` is accepted as an alias |
| `sse` | Server-Sent Events | Deprecated; v2.1.265+ tries HTTP first and falls back to SSE |
| `stdio` | Local process | `command` and `args` go after `--` on the CLI |
| `ws` | WebSocket | JSON only; header auth only |

Copy-paste `.mcp.json`:

```
{
  "mcpServers": {
    "my-remote": {
      "type": "http",
      "url": "https://mcp.example.com/mcp",
      "headers": {
        "Authorization": "Bearer ${MCP_TOKEN}"
      },
      "oauth": { "scopes": "mcp:read mcp:tools" }
    },
    "my-local": {
      "type": "stdio",
      "command": "npx",
      "args": ["-y", "my-mcp-server"],
      "env": {
        "DATABASE_URL": "${DATABASE_URL:-postgresql://localhost/dev}"
      }
    }
  }
}
```

- **A `url` without `type` is read as stdio and skipped.** The warning says it outright: add `"type": "http"` (or `sse` / `ws`).
- **`${VAR}` expands in `command`, `args`, `env`, `url` and `headers`.** An unset variable with no `:-default` loads as the literal text `${VAR}` (warning in `claude mcp list`); a few credential variables in remote `url` and `headers` read as empty instead, with no warning. Values are used exactly as written — leading or trailing whitespace is never trimmed.
- **Approvals:** an interactive session asks the first time it sees a server in `.mcp.json`; `claude mcp reset-project-choices` clears approvals and rejections. Approvals committed to the repo's `.claude/settings.json` are ignored until you trust the folder. `claude -p`, the Agent SDK and `bypassPermissions` with `skipDangerousModePermissionPrompt` load `.mcp.json` servers without a prompt — block them with `disabledMcpjsonServers` or run with `--strict-mcp-config`.
- **Shutdown ladder:** on macOS and Linux SIGINT, then SIGTERM after 100 ms, then SIGKILL after a further 400 ms. On Windows stdin is closed and the process tree ends 300 ms later.
- **OAuth scopes:** `oauth.scopes` is a space-separated list (RFC 6749), so a server cannot request more than you wrote down. Tool-discovery cache is off by default (`MCP_DISCOVERY_CACHE=1` turns it on).

---

## 2. Codex CLI: `config.toml` and `[mcp_servers.<id>]`

User config is `~/.codex/config.toml`; a project can add `.codex/config.toml`, loaded only when you trust the project. Each server gets its own table — stdio (`command`, `args`, `cwd`) or Streamable HTTP (`url`).

```
[mcp_servers.my-remote]
url = "https://mcp.example.com/mcp"
bearer_token_env_var = "MCP_TOKEN"
enabled_tools = ["search_issues", "get_issue"]
disabled_tools = ["delete_issue"]
default_tools_approval_mode = "prompt"
startup_timeout_sec = 10
tool_timeout_sec = 60

[mcp_servers.my-local]
command = "npx"
args = ["-y", "my-mcp-server"]
cwd = "./tools/mcp"
env_vars = ["DATABASE_URL"]
startup_timeout_sec = 10
tool_timeout_sec = 60
```

| Key under `[mcp_servers.<id>]` | What it does |
| --- | --- |
| `command` · `args` · `cwd` | stdio server launch |
| `url` | Streamable HTTP endpoint |
| `env = { KEY = "VAL" }` | literal copy into the server — never commit secrets |
| `env_vars = ["TOKEN"]` | parent env allowlist for a stdio server |
| `bearer_token_env_var` | HTTP bearer token read from an env var |
| `env_http_headers` | header name → env var name (HTTP) |
| `http_headers_helper` | local command printing a JSON header map |
| `enabled_tools` · `disabled_tools` | allowlist, then denylist applied after it |
| `omit_tools_from` | `direct` · `deferred` · `code_mode` |
| `default_tools_approval_mode` | `auto` · `prompt` · `writes` · `approve` |
| `startup_timeout_sec` · `tool_timeout_sec` | default 10 s · 60 s |
| `required` · `startup_readiness` | `true` · `"catalog"` |
| `mcp_optional_startup_grace_ms` | default 1000 ms |
| `tool_input_schema_max_bytes` | default 5,000 bytes |
| `supports_parallel_tool_calls` | default false |
| `tools.<tool>.output_token_limit` | per-tool output cap |

- **Tool filtering runs in two passes.** `enabled_tools` is the allowlist; `disabled_tools` is applied after it, so a tool in both lists is blocked. `omit_tools_from` keeps a server's tools off a particular model-facing surface. A single tool can override `default_tools_approval_mode`.
- **OAuth** is configured with `scopes = [...]`, `oauth_resource`, and a nested `[mcp_servers.<id>.oauth]` table holding `client_id`, `client_secret`, `callback_url` and `callback_port`.

---

## 3. Gemini CLI: `settings.json`, transport priority and the underscore trap

User scope is `~/.gemini/settings.json`, project scope `.gemini/settings.json`, and system-wide overrides sit at paths such as `/etc/gemini-cli/settings.json`.

```
{
  "mcpServers": {
    "my-remote": {
      "httpUrl": "https://mcp.example.com/mcp",
      "timeout": 30000,
      "trust": false,
      "includeTools": ["search_issues", "get_issue"],
      "excludeTools": ["delete_issue"]
    },
    "my-local": {
      "command": "npx",
      "args": ["-y", "my-mcp-server"],
      "env": { "DATABASE_URL": "${DATABASE_URL}" },
      "timeout": 30000,
      "trust": false
    }
  }
}
```

- **Transport order is strict:** `httpUrl` (Streamable HTTP) wins over `url` (SSE), which wins over `command` (stdio). Leaving an old `url` next to a new `httpUrl` is harmless; leaving only the stale `url` is not.
- **No underscores in a server name.** Gemini CLI builds every tool's fully qualified name as `mcp_server_tool` and its policy parser splits at the first underscore after `mcp_`, so `my_server` breaks wildcard rules and security policies silently. Use hyphens: `my-server`.
- **Filtering has two layers:** top-level `mcp.allowed` / `mcp.excluded` decide which servers connect at all; per server `includeTools` is an allowlist and `excludeTools` takes priority over it.
- **`trust` defaults to `false`**, so tool-call confirmations stay on unless you switch it off for that server.
- **Timeouts:** handshake 60,000 ms, discovery 10,000 ms, tool execution 600,000 ms. A per-server `timeout` overrides all three.

---

## Secret-safe env and OAuth: where the token should live

| CLI | Put the secret in | What to watch |
| --- | --- | --- |
| Claude Code | `${VAR}` or `${VAR:-default}` inside `command`, `args`, `env`, `url`, `headers` | Unset `${VAR}` stays literal; whitespace is never trimmed — a pasted token with a trailing newline breaks auth; `claude mcp list` and `/mcp` warn about hidden whitespace and name the field |
| Codex CLI | `env_vars = ["TOKEN"]` (stdio), `bearer_token_env_var`, `env_http_headers`, `http_headers_helper` (HTTP) | `env = { KEY = "VAL" }` copies the string literally into the server — a key written there lives in the config file and in git |
| Gemini CLI | `env` with `$VAR`, `${VAR}`, `%VAR%` (Windows) | Host variables inherited by the server are redacted by default: `GEMINI_API_KEY`, `GOOGLE_API_KEY`, and anything matching `*TOKEN*`, `*SECRET*`, `*PASSWORD*`, `*KEY*`, `*AUTH*` or `*CREDENTIAL*`. Only variables named explicitly in that server's `env` pass through; an undefined variable expands to an empty string |

OAuth in short: Claude Code pins scopes with `oauth.scopes`; Codex CLI uses `scopes`, `oauth_resource` and a `[mcp_servers.<id>.oauth]` table (`client_id`, `client_secret`, `callback_url`, `callback_port`); Gemini CLI has no OAuth table in its server block and relies on the redaction rule above plus its `trust` flag.

---

## Five silent traps in a mixed MCP setup

| # | CLI | Trap | Fix |
| --- | --- | --- | --- |
| 1 | Claude Code | A `url` without `"type": "http"` is read as stdio and skipped | Add `"type": "http"` (or `sse` / `ws`) |
| 2 | Gemini CLI | An underscore in a server alias breaks policy FQN parsing | Use hyphens: `my-server` |
| 3 | Codex CLI | `env = { ... }` copies literals, so tokens end up in git | `env_vars` or `bearer_token_env_var` |
| 4 | Claude Code | Unset `${VAR}` loads literally; whitespace is never trimmed | Add `${VAR:-default}`; read `claude mcp list` warnings |
| 5 | All three | An unfiltered server exposes every tool it has | `enabled_tools` / `disabled_tools`, `includeTools` / `excludeTools`, `permissions.deny` |

### Verify the setup from the terminal

```
# Claude Code — status, details, and the .mcp.json approval reset
claude mcp list
claude mcp get my-remote
claude mcp reset-project-choices

# Codex CLI — what config.toml actually declares
codex mcp list

# Gemini CLI — inside a session: servers, tools, prompts and resources
/mcp
```

`claude mcp list` prints a health status next to each server (connected, needs authentication, or failed to connect) and carries the configuration warnings above — missing variables, hidden whitespace, the same server name in two scopes.

### 7-step checklist before you commit an MCP config

1. **One file per CLI** — `.mcp.json` (Claude Code), `.codex/config.toml` (Codex CLI), `.gemini/settings.json` (Gemini CLI); no tokens.
2. **Explicit `"type"` in Claude Code** — `http`, `sse` or `ws`; a `url` without one is read as stdio and skipped.
3. **Hyphens only in Gemini CLI names** — no underscore in `mcpServers` keys.
4. **Secrets from env** — `${VAR}` or `${VAR:-default}` (Claude Code), `env_vars` or `bearer_token_env_var` (Codex CLI), `env` with `$VAR` (Gemini CLI).
5. **Filter tools first** — `enabled_tools` + `disabled_tools` (Codex), `includeTools` / `excludeTools` (Gemini), `permissions.deny` (Claude Code).
6. **Set the limits** — Codex 10 s startup / 60 s tool timeouts, Gemini `timeout` over 60 s / 10 s / 600 s, Claude's 100 ms / 400 ms stop ladder.
7. **Verify and approve** — `claude mcp list`, `codex mcp list`, `/mcp`; approve project servers interactively, and remember headless runs skip the prompt.

---

## Official sources

- [Claude Code Docs — Connect Claude Code to tools via MCP](https://code.claude.com/docs/en/mcp)
- [OpenAI — Codex CLI sample configuration (config.toml, mcp_servers)](https://learn.chatgpt.com/docs/config-file/config-sample.md)
- [OpenAI — Codex CLI configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference)
- [Gemini CLI Docs — MCP servers with Gemini CLI](https://geminicli.com/docs/tools/mcp-server.md)
- [Gemini CLI Docs — Configuration](https://geminicli.com/docs/reference/configuration/)

Full walkthrough with the tables and FAQ: [MCP Setup Across Claude Code, Codex CLI & Gemini CLI (2026): .mcp.json vs config.toml vs settings.json, Tool Filtering, Secret-Safe Env & 5 Silent Traps](https://techpulsedaily92.blogspot.com/2026/12/mcp-setup-across-claude-code-codex-cli.html)

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — size your token spend before you add more MCP servers.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
