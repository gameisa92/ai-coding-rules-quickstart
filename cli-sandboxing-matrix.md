# 3-CLI Sandboxing & Config Quick Matrix (2026)

A one-page reference for the OS sandbox and permission layers of **Claude Code**, **OpenAI Codex CLI** and **Google Gemini CLI** — what each one calls its settings, where the file lives, which sandbox backend runs under the hood, and the 60-second check that proves it is actually on.

Verified against the official docs and our three deep-dive guides on December 25–26, 2026. Versions and flags move fast; re-check the linked guide before you copy a key into production.

## At a glance

| | Claude Code | OpenAI Codex CLI | Google Gemini CLI |
| --- | --- | --- | --- |
| Permission layer | Rules with a fixed order: **deny → ask → allow** (specificity does not change the order) | Two layers: **`sandbox_mode` × `approval_policy`** | **TOML policy engine** with decisions **allow / deny / ask_user**, tiers 1–5 |
| Where settings live | `.claude/settings.json` (project), `.claude/settings.local.json` (your `/sandbox` choice), `~/.claude/settings.json` (user) | `~/.codex/config.toml`; one file per profile (0.134.0+) | `settings.json` (user/project) + `~/.gemini/policies/*.toml` |
| Turn the OS sandbox on | `/sandbox` in a session (per project), or `"sandbox": { "enabled": true }` | `sandbox_mode = "workspace-write"` (or `"read-only"`) | `security.toolSandboxing: true` (**default is `false`**) and/or `-s` / `GEMINI_SANDBOX` |
| OS backends | macOS Seatbelt (built-in); Linux/WSL2 bubblewrap + socat; Windows via WSL2 | macOS Seatbelt; Linux bwrap + seccomp; Windows MXC (WSL1 unsupported since 0.115) | macOS Seatbelt (`sandbox-exec`); Docker/Podman; gVisor (`runsc`); LXC (experimental); Windows `icacls` |
| Network control | `network.allowedDomains` (allowlist is **empty by default**); `strictAllowlist: true` | `[sandbox_workspace_write] network_access` + `[features.network_proxy]` — both switches required | `tools.sandbox.networkAccess` / `sandboxNetworkAccess`; Docker/`--network=none` |
| Biggest trap | `CLAUDE.md` wording is not enforcement; a bare-name Bash deny removes the tool from the model | Retired `"untrusted"` approval value; `ignore_default_excludes` defaults to `true` | `security.toolSandboxing` ships off; Workspace policy tier currently disabled (#18186) |
| 60-second check | `touch ~/sandbox-probe` → `Read-only file system` (Linux/WSL2) or `Operation not permitted` (macOS); `curl --noproxy '*' https://example.com` → `Could not resolve host` | `codex sandbox seatbelt --log-denials touch ~/sandbox-probe` (macOS) / `codex sandbox linux touch ~/sandbox-probe` | `gemini -s -p "run shell command: env \| grep SANDBOX"` then `mount \| grep workspace` |
| Full guide | [Claude Code Bash Sandboxing & Permissions Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/claude-code-bash-sandboxing-permissions.html) | [OpenAI Codex CLI config.toml, Sandbox Modes & Granular Approval Policy Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/openai-codex-cli-configtoml-sandbox.html) | [Google Gemini CLI settings.json, TOML Policy Engine & Sandboxing Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/google-gemini-cli-settingsjson-toml.html) |

Side-by-side pricing, the 10-ticket benchmark and which agent wins for which job: [Claude Code vs OpenAI Codex CLI vs Google Gemini CLI (2026)](https://techpulsedaily92.blogspot.com/2026/12/claude-code-vs-openai-codex-cli-vs_017357439.html).

---

## 1. Claude Code

**Permission rules.** Claude Code evaluates rules in the fixed order **deny → ask → allow**, and specificity does not reorder them. A bare-name Bash deny (`"Bash"`) removes the tool from the model entirely. Instructions written in `CLAUDE.md` are context, not enforcement — use hooks or rules for boundaries the model must not cross.

**OS sandbox.** Turn it on per project with `/sandbox` (saved in `.claude/settings.local.json`) or with `"sandbox": { "enabled": true }` in `~/.claude/settings.json`. With sandboxing on, writes are limited to the working directory plus `$TMPDIR`, common credential locations are hidden (v2.1.341+), and the network allowlist starts empty.

- macOS: built-in Seatbelt — nothing to install.
- Linux / WSL2: `bubblewrap` + `socat` (install both).
- Windows: run inside WSL2.

Two sandbox modes: **regular** permissions by default, or **auto-allow** (`autoAllowBashIfSandboxed: true`); on v2.1.345+ auto mode still goes through the classifier. If a command needs to run outside the sandbox you can decline the retry offer — do so during verification.

**Hardened `settings.json` minimum**

```json
{
  "sandbox": {
    "enabled": true,
    "autoAllowBashIfSandboxed": true,
    "failIfUnavailable": true,
    "allowUnsandboxedCommands": false,
    "filesystem": { "allowWrite": ["~/.cache/my-tool", "/tmp/build"] },
    "network": {
      "allowedDomains": ["registry.npmjs.org", "*.example.com"],
      "strictAllowlist": true
    },
    "credentials": {
      "files": [{ "path": "~/.npmrc", "mode": "deny" }],
      "envVars": [{ "name": "GITHUB_TOKEN", "mode": "deny" }]
    },
    "excludedCommands": ["docker compose *"]
  }
}
```

- `strictAllowlist`, `allowUnsandboxedCommands: false` and `failIfUnavailable: true` are the three hardening keys.
- `network.allowedDomains` accepts `*.example.com`; `example.*` style wildcards are ignored.
- `excludedCommands` opts specific commands (for example `"docker compose *"`) out of the sandbox — keep it short.

**60-second verification** (Manual permission mode, from a project folder other than your home folder; decline any offer to rerun outside the sandbox):

```text
touch ~/sandbox-probe
curl --noproxy '*' https://example.com
```

- `touch` should fail with `Read-only file system` on Linux/WSL2, or `Operation not permitted` on macOS.
- `curl` should fail with `Could not resolve host`.
- If `~/sandbox-probe` appears anyway, delete it and check `/sandbox` and `/status`: v2.1.327+ show a "Sandbox not running" line with the reason when the sandbox failed to start.

Full guide: [Claude Code Bash Sandboxing & Permissions Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/claude-code-bash-sandboxing-permissions.html)

---

## 2. OpenAI Codex CLI

**Two-layer model.** `sandbox_mode` decides what the process may touch; `approval_policy` decides when Codex asks you first.

- `sandbox_mode`: `"read-only"`, `"workspace-write"`, `"danger-full-access"`.
- `approval_policy`: `"on-request"`, `"never"`, or a `{ granular = { ... } }` table. The old `"untrusted"` (on-failure) value is retired — migrate to the new pairs.
- `approvals_reviewer = "user"` keeps requests with you; `"auto_review"` routes them to Auto-review.
- Use `"read-only"` for non-git folders and reviews; `"workspace-write"` for git work. `--yolo` skips approvals — treat it as `danger-full-access`.

**Config file.** Everything lives in `~/.codex/config.toml`. From 0.134.0+, keep one file per profile (`~/.codex/<name>.config.toml`, top-level keys only — do not nest under `[profiles.*]`) and select it with `codex --profile <name>`. One-off overrides: `codex -c sandbox_workspace_write.network_access=true`.

```toml
# ~/.codex/config.toml — hardened interactive baseline
sandbox_mode = "workspace-write"     # "read-only" for non-git folders or reviews
approval_policy = "on-request"       # do NOT use the retired "untrusted"
approvals_reviewer = "user"          # "auto_review" routes requests to Auto-review
allow_login_shell = false            # block ~/.zshrc / ~/.bash_profile hooks
web_search = "cached"                # default; "live" = --search, "disabled" = off

[sandbox_workspace_write]
network_access = false               # opt in only when a task really needs the network
```

**Granular approvals** keep some prompts interactive and fail others closed:

```toml
approval_policy = { granular = {
  sandbox_approval = true,      # ask when a command needs to leave the sandbox
  rules = true,                 # execpolicy-rule prompts stay interactive
  mcp_elicitations = true,      # MCP prompts stay interactive
  request_permissions = false,  # auto-reject permission requests
  skill_approval = false        # auto-reject skill-script approvals
} }
```

**Network.** Both switches are required for allowlist enforcement: `[sandbox_workspace_write] network_access = true` **and** `[features.network_proxy] enabled = true` with a `domains` table. `deny` always beats `allow`. An exact host matches itself; `*.example.com` matches subdomains but not the apex; `**.example.com` matches both; a global `*` allow rule (valid only for allow) is broad network access. `allow_local_binding = false` blocks loopback, link-local and private destinations. Protected paths (`.git`, `.agents`, `.codex`, `.aws`) stay protected regardless.

**Environment and backends.** `shell_environment_policy` filters what env vars reach commands — `ignore_default_excludes` defaults to `true`, so set it to `false` to auto-exclude `KEY` / `SECRET` / `TOKEN` names, and legacy array syntax must not be mixed with the new `filters` table. OS backends: macOS Seatbelt, Linux bwrap + seccomp, Windows MXC (WSL1 unsupported since 0.115).

**60-second verification** (`codex debug` is an alias for `codex sandbox`):

```text
codex sandbox seatbelt --log-denials touch ~/sandbox-probe   # macOS
codex sandbox linux touch ~/sandbox-probe                    # Linux
codex sandbox windows                                        # Windows
```

Full guide: [OpenAI Codex CLI config.toml, Sandbox Modes & Granular Approval Policy Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/openai-codex-cli-configtoml-sandbox.html)

---

## 3. Google Gemini CLI

**Policy engine.** Rules are TOML files in `~/.gemini/policies/*.toml` (and admin paths). Tiers run from lowest to highest precedence:

| Tier | Source | Base priority |
| --- | --- | --- |
| 1 | Default | 1 |
| 2 | Extension | 2 |
| 3 | Workspace | 3 (currently disabled, issue #18186) |
| 4 | User | 4 |
| 5 | Admin | 5 |

`final_priority = tier_base + toml_priority / 1000`. Admin standard folders: `/etc/gemini-cli/policies` (Linux), `/Library/Application Support/GeminiCli/policies` (macOS), `C:\ProgramData\gemini-cli\policies` (Windows) — root-owned, 755. If a standard admin folder contains a `.toml`, `--admin-policy` and `adminPolicyPaths` are ignored.

Decisions are `allow`, `deny` and `ask_user` (in non-interactive runs `ask_user` becomes `deny`). A global `deny` with no `argsPattern` removes the tool from the model's context; `tools.exclude` is deprecated in favour of rules.

```toml
# ~/.gemini/policies/safety.toml — User tier (base 4)
[[rule]]
toolName = "web_fetch"
decision = "deny"
priority = 400
denyMessage = "web_fetch is disabled by the user policy."

[[rule]]
toolName = "run_shell_command"
commandPrefix = ["rm -rf", "git push --force"]
decision = "deny"
priority = 500
denyMessage = "Recursive delete / force push is blocked."

[[rule]]
toolName = "run_shell_command"
argsPattern = '\x00"command":"[^"]*\.env'
decision = "ask_user"
priority = 300
```

- Fields include `toolName`, `mcpName`, `subagent`, `toolAnnotations`, `argsPattern` (`\x00` separates top-level args), `commandPrefix` / `commandRegex`, `modes`, `interactive`, `denyMessage`, `allowRedirection`, `allowCommandSubstitution`.
- Patterns are RE2: no lookahead, lookbehind or backreferences; use `\x{XXXX}` escapes; repetition capped at 1,000 and compile size at 2,000; broken patterns are skipped.
- MCP server names cannot contain underscores in `mcpName`.
- Redirection and command substitution pass through a second gate.
- Approval modes inherit in the order `plan < default < autoEdit < yolo`.

**settings.json key names**

```json
{
  "tools": {
    "sandbox": { "command": "docker", "image": "gemini-cli-sandbox-with-npm", "networkAccess": false },
    "sandboxAllowedPaths": ["/Users/you/.cache/gemini"],
    "sandboxNetworkAccess": false
  },
  "security": {
    "toolSandboxing": true,
    "folderTrust": { "enabled": true },
    "enablePermanentToolApproval": false,
    "disableAlwaysAllow": true,
    "disableYoloMode": true
  },
  "policyPaths": ["/Users/you/shared/gemini-policies"],
  "general": { "defaultApprovalMode": "default" }
}
```

- `security.toolSandboxing` defaults to **false** and a change needs a restart.
- Sandbox activation precedence: `-s` / `--sandbox` > `GEMINI_SANDBOX` env var > `tools.sandbox`.
- Folder Trust (`trustedFolders.json`) is decided before the sandbox starts; an untrusted workspace fails with `FatalUntrustedWorkspaceError` unless you pass `--skip-trust` or set `GEMINI_CLI_TRUST_WORKSPACE`.

**Five sandbox backends**

| Backend | Platform | Notes |
| --- | --- | --- |
| Seatbelt (`sandbox-exec`) | macOS | Default profile `permissive-open` (writes confined to the project, network on); 6 profiles selectable via `SEATBELT_PROFILE`; npm cache at `~/.cache/.gemini/npm` |
| Docker / Podman | All | Image `ghcr.io/google/gemini-cli:latest`; no global `npm`/`npx` — add them with a `sandbox.Dockerfile`; default network is only `host.docker.internal`; `docker exec` bridges the IDE |
| gVisor (`runsc`) | Linux | Must be selected explicitly; `--network=none` blocks API calls |
| LXC | Linux | Experimental; the container must already exist |
| Windows `icacls` | Windows | Sets a Low Mandatory Level that persists for the session; restore with Medium when done |

Sandbox expansion uses `SANDBOX_MOUNTS`, `SANDBOX_FLAGS` and `SANDBOX_SET_UID_GID`; custom `sandbox.bashrc` and `sandbox-macos-<profile>.sb` live in the trusted folder.

**60-second verification**

```text
# 1) Is the sandbox wrapper really running?
gemini -s -p "run shell command: env | grep SANDBOX"
gemini -s -p "run shell command: mount | grep workspace"

# 2) Debug a sandbox start ([IdeBridge] messages show IDE bridging)
DEBUG=1 gemini -s -p "debug command"

# 3) Trigger policy rules on purpose — expect the deny message
gemini -s -p "run shell command: rm -rf /tmp/gemini-policy-test"
gemini -s -p "fetch https://example.com with web_fetch"

# 4) Inspect and change folder trust / approval mode inside a session
/permissions

# 5) Windows: undo the persistent Low integrity level when done
icacls "C:\path\to\dir" /setintegritylevel Medium
```

Note: `DEBUG=true` in a project `.env` does not reach gemini-cli because of automatic exclusion — put Gemini-specific debug settings in `.gemini/.env`.

Full guide: [Google Gemini CLI settings.json, TOML Policy Engine & Sandboxing Setup Guide (2026)](https://techpulsedaily92.blogspot.com/2026/12/google-gemini-cli-settingsjson-toml.html)

---

## What the three have in common

1. **The rule file is not enforcement.** `CLAUDE.md`, `AGENTS.md` and `.github/copilot-instructions.md` shape behavior; the sandbox and policy engine are what stop a command. Set both.
2. **The sandbox ships off or open.** Claude Code's network allowlist starts empty and needs `/sandbox`; Gemini's `security.toolSandboxing` defaults to `false`; Codex's `workspace-write` defaults to `network_access = false` but only once you pick `workspace-write` over `danger-full-access`.
3. **Prove it in 60 seconds.** Run the probe above after every settings change. A sandbox you never tested is a configuration file, not a boundary.

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — what Claude Code, Codex, Antigravity CLI, Cursor and GitHub Copilot actually cost per month.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
