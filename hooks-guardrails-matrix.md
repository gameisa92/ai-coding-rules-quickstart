# Hooks & Lifecycle Guardrails Matrix: Claude Code vs OpenAI Codex CLI vs Gemini CLI (2026)

A hook is the one part of an AI coding CLI that runs while nobody is watching the terminal: a script fires before a tool call, after an edit, when a turn ends, and its exit code decides whether the agent keeps going. **Claude Code**, **OpenAI Codex CLI** and **Google Gemini CLI** all ship hooks in 2026 and all three grade the exit code on the same 0 / 2 / anything-else scale — but they disagree on the unit of a timeout, the name of the JSON field, and whether an unreadable hook blocks an action or quietly lets it through. This page lines the three up on one screen: event mapping, exit-code contract, deny and rewrite JSON, timeout units, trust gates, the 5 silent traps and a 7-step checklist.

Everything below comes from the first-party hook documentation, checked on **December 29, 2026**: Claude Code's [Hooks reference](https://code.claude.com/docs/en/hooks) and [Automate actions with hooks](https://code.claude.com/docs/en/hooks-guide) guide, the Codex CLI [Hooks](https://learn.chatgpt.com/docs/hooks) page, and Gemini CLI's [Hooks](https://geminicli.com/docs/hooks/), [Hooks reference](https://geminicli.com/docs/hooks/reference/) and [Hooks best practices](https://geminicli.com/docs/hooks/best-practices/) pages. Every field name, default and exit code below comes from those pages.

**TL;DR:** exit 0 reads JSON, exit 2 blocks and sends stderr as the reason, and every other exit code is a non-fatal failure that lets the action through unless Claude Code's `onFailure: "block"` is set. Claude Code takes timeouts in **seconds** (600 s default), Codex CLI in **seconds** (600 s, with `SessionEnd` and `Interrupt` at 1 s and capped at 3 s), and Gemini CLI in **milliseconds** (60,000 ms default) — so a `timeout: 30` copied from a Codex file becomes a 30 ms budget on Gemini. Codex will not run a non-managed hook until you trust its hash in `/hooks`, and Gemini falls back to Allow if anything other than one JSON object reaches stdout.

## At a glance: three hook systems, one exit-code contract

Every CLI nests hooks the same way: an event key, a matcher group, then one or more handlers. Claude Code and Codex CLI call these a hook event, a matcher group and a hook handler; Gemini CLI uses the same three levels inside `settings.json`. What changes when you port a hook is everything around that shape.

| Capability | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Before a tool call | `PreToolUse` | `PreToolUse` | `BeforeTool` |
| After a tool call | `PostToolUse` | `PostToolUse` | `AfterTool` |
| Config location | `hooks` in `.claude/settings.json` (user, project, local, managed, plugin, skill frontmatter) | `.codex/hooks.json` or inline `[hooks]` in `config.toml` (user, project, system, plugin) | `hooks` in `.gemini/settings.json` (project > user > system > extensions) |
| Tool matcher | Exact name or list, otherwise JavaScript regex; optional `if` permission rule | Regex string (for example `^Bash$`, `Edit / Write`) | Regex for tool events, exact string for lifecycle events |
| Timeout unit | Seconds (600 s default for command, HTTP and MCP tool hooks) | Seconds (600 s default; `SessionEnd` and `Interrupt` 1 s, max 3 s) | Milliseconds (60,000 ms default) |

The decision contract — how each CLI spells a block, a rewrite and who has to approve the hook — is where the JSON shapes diverge:

| Capability | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Block with JSON | `hookSpecificOutput.permissionDecision: "deny"` | `hookSpecificOutput.permissionDecision: "deny"` or legacy `decision: "block"` | `decision: "deny"` (alias `"block"`) |
| Rewrite tool input | `hookSpecificOutput.updatedInput`, replacing the whole input | `permissionDecision: "allow"` plus `updatedInput` | `hookSpecificOutput.tool_input`, merged over the model's arguments |
| Trust gate | Workspace trust for settings files; `/hooks` is a read-only browser | Hash of the exact hook definition, reviewed in `/hooks` | Fingerprint of name + command; warns when a project hook changes |

Two rows in these tables cause most of the support questions. The timeout unit is seconds on Claude Code and Codex CLI but milliseconds on Gemini CLI, and the block payload differs: Claude Code and Codex CLI use `hookSpecificOutput.permissionDecision: "deny"` on `PreToolUse`, Codex also accepts the older top-level `{"decision":"block","reason":"..."}`, and Gemini CLI uses a top-level `decision: "deny"` everywhere.

---

## Event mapping: same lifecycle, different vocabulary

All three fire around a session, a prompt, a tool call and the end of a turn, but the naming splits in two directions. Claude Code and Codex CLI name the moment (`PreToolUse`, `PostToolUse`); Gemini CLI names the object (`BeforeTool`, `AfterTool`) and adds model-level hooks — `BeforeModel`, `AfterModel`, `BeforeToolSelection` — that the other two only approximate with model-request, model-switch or permission hooks.

| Lifecycle point | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Session begins | `SessionStart` (startup, resume, clear, compact, fork) | `SessionStart` (startup, resume, clear, compact, fork) | `SessionStart` (startup, resume, clear) |
| Session ends | `SessionEnd` (clear, resume, logout, prompt_input_exit, other) | `SessionEnd` (reason is currently only `other`) | `SessionEnd` (exit, clear, logout, prompt_input_exit, other) |
| User prompt | `UserPromptSubmit` | `UserPromptSubmit` | `BeforeAgent` |
| Before tool | `PreToolUse` | `PreToolUse` | `BeforeTool` |
| After tool | `PostToolUse` (plus `PostToolUseFailure`) | `PostToolUse` | `AfterTool` |
| Permission prompt | `PermissionRequest` | `PermissionRequest` | no hook; `Notification` (ToolPermission) is observability only |

| Lifecycle point | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Model call | `PreModelSwitch` / `PostModelSwitch` (model switch) | `PreModelRequest` / `PostModelRequest` (diagnostic only) | `BeforeModel` / `AfterModel` (request / every chunk) |
| Tool selection | none | none | `BeforeToolSelection` (mode, allowlist) |
| Compaction | `PreCompact` / `PostCompact` | `PreCompact` / `PostCompact` (manual, auto) | `PreCompress` (advisory only) |
| Turn finished | `Stop` / `StopFailure` | `Stop` | `AfterAgent` |
| Subagent | `SubagentStart` / `SubagentStop` | `SubagentStart` / `SubagentStop` | none |
| Interrupt | `Interrupt` | `Interrupt` (not for subagents) | none |

Claude Code's list is the longest by far. Beyond the overlapping events above it has `Setup`, `UserPromptExpansion`, `PreSkillShellCommand`, `PostToolUseFailure`, `PostToolBatch`, `PermissionDenied`, `Notification`, `MessageDisplay`, `TaskCreated`, `TaskCompleted`, `TeammateIdle`, `InstructionsLoaded`, `ConfigChange`, `CwdChanged`, `DirectoryAdded`, `FileChanged`, `WorktreeCreate`, `WorktreeRemove`, `Elicitation` and `ElicitationResult` — 35 events in total. Codex CLI has 14 and Gemini CLI 11, so a guardrail that depends on a Claude-only event has to be rebuilt on the other two rather than copied.

---

## 1. Claude Code: settings locations, the `if` filter and exit 2

Claude Code reads hooks from JSON settings files, plugins and frontmatter. Where you put a hook decides its scope and whether it can be shared:

| Location | Scope | Shareable |
| --- | --- | --- |
| `~/.claude/settings.json` | All your projects | No, local to your machine |
| `.claude/settings.json` | Single project | Yes, can be committed to the repository |
| `.claude/settings.local.json` | Single project | No, gitignored when Claude Code saves a setting |
| Managed policy settings | Organization-wide | Yes, controlled by the administrator |
| Plugin `hooks/hooks.json` | While the plugin is enabled | Yes, bundled with the plugin |
| Skill or subagent frontmatter | While the skill or subagent runs | Yes, defined in the file |

Then the matcher. The `matcher` field is evaluated in three ways depending on what it contains:

- `"*"`, `""` or no matcher at all fires on every occurrence of the event.
- Only letters, digits, `_`, `-`, spaces, commas and `|` is an exact string or a list — `Bash` matches the Bash tool, `Edit|Write` and `Edit, Write` each match either tool.
- Anything else is an unanchored JavaScript regular expression. `Edit.*` also matches `NotebookEdit`, so wrap the pattern as `^Edit$` when you need a whole-string match.

MCP tools appear as `mcp__<server>__<tool>`. To match every tool from one server you must write `mcp__memory__.*`: `mcp__memory` contains only exact-match characters, is compared as a string, and matches nothing. A matcher on an event that has no matcher support is silently ignored; on tool events you can narrow further with the per-handler `if` field, which takes one permission rule such as `Bash(rm *)` or `Edit(*.ts)` and is only evaluated on `PreToolUse`, `PostToolUse`, `PostToolUseFailure`, `PermissionRequest`, `PermissionDenied` and `PreSkillShellCommand` — a hook with `if` set never runs on any other event. The docs also call the `if` filter best-effort: when Claude Code cannot split a Bash command into subcommands it runs the hook without applying the pattern, so use the permission system rather than a hook to enforce an allow or deny.

Each handler carries a `type` — `command`, `http`, `mcp_tool`, `prompt` or `agent` — plus common fields `timeout` (seconds), `statusMessage`, `if` and `once` (skill frontmatter only). Command hooks add `command`, optional `args` (exec form, no shell), `async`, `asyncRewake`, `shell` and `onFailure`. When several hooks match one event they run in parallel — a deny from one does not undo a write another already started, which is why the guide says not to rely on one hook's deny to suppress side effects in another hook.

### Exit codes: exit 2 blocks, exit 1 usually does not

Exit 0 means success: Claude Code applies any JSON your hook printed, and the action proceeds unless that JSON blocks or denies it. Exit 2 is a blocking error, and stderr becomes the reason Claude sees. Any other exit code — including 1 — is a non-blocking error: the action proceeds unless the hook set `onFailure: "block"` (Claude Code v2.1.295 or later). Stdout changes that table too:

| Stdout | Exit 0 | Exit 2 | Any other exit code |
| --- | --- | --- | --- |
| JSON object that passes schema validation | Success: the fields apply | Blocking error: a `PreToolUse` call stays blocked even if the JSON says `"allow"` | Claude Code ignores the exit code and the JSON fields alone decide; with `onFailure: "block"` it counts as a failure instead |
| JSON that fails to parse or validate | Non-blocking error; the notice carries the parse message | Blocking error; stderr is the reason | Non-blocking error; the notice carries the parse message |
| Plain text, or nothing | Success (plain text reaches Claude only on some events) | Blocking error; stderr is the reason | Non-blocking error |

Exit 2 still blocks a `PreToolUse` call even when the same hook printed JSON that says `"allow"` or `continue: false`. Some events bend the rule: `PermissionRequest` does not read exit 2 as a decision and wants `hookSpecificOutput.decision.behavior` instead; on `Stop`, `SubagentStop`, `TaskCompleted` and `TeammateIdle`, exit 2 means "keep working", so the guide recommends printing `{"decision":"block","reason":"..."}` with exit 0 for those events. A timed-out hook is canceled and its output discarded, and on `PreToolUse` the call then continues through the normal permission flow — unless you set `onFailure: "block"`, which turns a crash, a timeout, a missing script or invalid JSON into a block.

The settings entry and script below are the smallest fail-closed pair: `timeout` is in seconds, `onFailure: "block"` covers the hook-never-ran case, and the script exits 2 whenever `jq` cannot read its stdin.

```
# .claude/settings.json
{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"${CLAUDE_PROJECT_DIR}/.claude/hooks/guard-bash.sh","timeout":10,"onFailure":"block"}]}]}}

#!/bin/bash
# .claude/hooks/guard-bash.sh — exit 2 blocks, and fails closed on unreadable input
cmd=$(jq -er '.tool_input.command // ""') || { echo "Blocked: hook could not read its input" >&2; exit 2; }
case "$cmd" in
  *"rm -rf"*|*"git push --force"*|*"git push -f"*)
    echo "Blocked by guard-bash: $cmd" >&2; exit 2 ;;
esac
exit 0
```

A `PreToolUse` hook also has four decision values inside `hookSpecificOutput`: `allow`, `deny`, `ask` and `defer`, with precedence `deny` > `defer` > `ask` > `allow` when several hooks answer for the same call. `updatedInput` replaces the entire input object — include the unchanged fields — and `permissionDecision: "deny"` blocks the tool in every permission mode, including `bypassPermissions` and `dontAsk`. The deprecated top-level `decision` and `reason` fields are still the documented way to refuse on other events such as `PostToolUse` and `UserPromptSubmit`, where `decision: "block"` is the supported shape.

Two Claude Code traps are easy to miss because both end in exit 0 with no error shown. If anything prints before the JSON — a shell profile echo, for example — the output no longer starts with `{` and is treated as plain text, so the JSON has no effect; the debug log shows `Hook output does not start with {`. And a `permissionDecision` or `additionalContext` placed at the top level instead of inside `hookSpecificOutput` parses fine and is ignored, leaving `Hook JSON output had unrecognized keys` in the debug log. Run `claude --debug` (log at `~/.claude/debug/<session-id>.txt`) or `claude --debug-file /tmp/claude.log` to see either. `additionalContext`, `systemMessage` and `initialUserMessage` strings are also capped at 10,000 characters; anything longer is saved to a file and replaced by a 2,000-character preview.

---

## 2. Codex CLI: `hooks.json`, `config.toml` and the `/hooks` trust hash

Codex looks for a standalone `hooks.json` in four places, and every directory that holds one can also declare hooks inline under `[hooks]` in `config.toml`: `/etc/codex/hooks.json` on macOS and Linux (system), `%ProgramData%\OpenAI\Codex\hooks.json` on Windows, `$CODEX_HOME/hooks.json` for the user (`~/.codex/hooks.json` when `CODEX_HOME` is unset) and `.codex/hooks.json` in a trusted project. Enabled plugins can bundle `hooks/hooks.json`. Matching hooks from every source run: the same command registered in two files can run twice, and a layer that declares hooks in both `hooks.json` and `config.toml` loads both and warns at startup — pick one format per layer.

Before any non-managed hook can run, Codex requires you to review and trust the exact definition. Trust is recorded against the hook's current hash, so a new or edited hook is marked for review and skipped until you open `/hooks` and approve it; when hooks need review at startup, Codex prints a warning that tells you to open `/hooks`. Managed hooks from system, MDM, cloud or `requirements.toml` sources are trusted by policy. For one-off automation that vets hook sources outside Codex, `--dangerously-bypass-hook-trust` runs enabled hooks without persisted trust for that invocation. Command hooks are the supported default — `prompt` and `agent` handlers are parsed but skipped — and `mcp_tool` handlers call a tool on an already-connected MCP server.

```
# .codex/hooks.json
{"hooks":{"PreToolUse":[{"matcher":"^Bash$","hooks":[{"type":"command","command":"python3 $(git rev-parse --show-toplevel)/.codex/hooks/pre_tool_use_policy.py","timeout":30,"statusMessage":"Checking Bash command"}]}]}}

# config.toml — the same hook inline; use one format per layer
[[hooks.PreToolUse]]
matcher = "^Bash$"

[[hooks.PreToolUse.hooks]]
type = "command"
command = 'python3 "$(git rev-parse --show-toplevel)/.codex/hooks/pre_tool_use_policy.py"'
timeout = 30
statusMessage = "Checking Bash command"
```

Codex's handler fields look familiar to anyone who has read a Claude Code settings file: `timeout` is in seconds and defaults to 600 for most hooks; `SessionEnd` and `Interrupt` default to 1 second and accept at most 3. `statusMessage` shows progress, `additionalContextLimit` sets how much `additionalContext` reaches the model before the rest spills to a file under the temp directory with a head-and-tail preview (default 2,500 tokens), `async: true` runs the hook in the background (up to eight per session, and a background hook cannot block, approve or rewrite), and `commandWindows` overrides the command on Windows. Hooks are on by default; `[features] hooks = false` turns them off, and `codex_hooks` still works as a deprecated alias.

`PreToolUse` accepts a deny in three shapes: `hookSpecificOutput.permissionDecision: "deny"` with a `permissionDecisionReason`, the older top-level `{"decision":"block","reason":"..."}`, or exit code 2 with the reason on stderr. To rewrite a call without blocking, return `permissionDecision: "allow"` together with `updatedInput` — for Bash and `apply_patch` that object must include a string `command` field, and any other `updatedInput` shape is reported as an error. The fields that are parsed but not supported yet are the quiet part:

| What your hook returns | Codex CLI behavior |
| --- | --- |
| `exit 0`, no output | Success; the tool call continues |
| `hookSpecificOutput.permissionDecision: "deny"` (exit 0) | Blocks the call; `permissionDecisionReason` is the reason |
| Legacy `{"decision":"block","reason":"..."}` | Blocks the tool call |
| `exit 2` with a message on stderr | Blocks the tool call; stderr is the reason |
| `permissionDecision: "allow"` plus `updatedInput` | Runs the rewritten call; Bash and `apply_patch` need a string `command` field |
| `hookSpecificOutput.additionalContext` | Adds model-visible context without blocking |
| `ask`, legacy `decision: "approve"`, `continue: false`, `stopReason`, `suppressOutput` on PreToolUse | Parsed but not supported: run marked failed, error reported, call continues |
| Plain text on stdout (tool events) | Ignored |
| A command that times out | Hook fails (600 s default; SessionEnd/Interrupt 1 s, max 3 s); only exit 2 or a deny blocks |

`PostToolUse` cannot undo a command that already ran. A `decision: "block"` there, or exit 2 with stderr, replaces the tool result with your feedback and continues the model from that message instead. `PreModelRequest` and `PostModelRequest` are diagnostic only and cannot block; `Stop` and `SubagentStop` expect JSON on stdout when they exit 0 (plain text is invalid), and `decision: "block"` on `Stop` means "continue" — Codex creates a new continuation prompt using your `reason`. If any matching hook returns `continue: false` on `Stop`, that wins over continuation.

---

## 3. Gemini CLI: pure JSON on stdout, timeouts in milliseconds

Gemini CLI keeps its hooks under the `hooks` object in `settings.json` and merges four layers, highest precedence first: project `.gemini/settings.json`, user `~/.gemini/settings.json`, system `/etc/gemini-cli/settings.json` and installed extensions. Each event holds an array of hook definitions — `matcher`, `sequential` (true runs the group one after another, false in parallel) and `hooks` — and each handler takes `type: "command"` (the only type supported), `command`, `name`, `timeout` in milliseconds (default 60,000) and `description`. Hooks run with a sanitized environment that includes `GEMINI_PROJECT_DIR`, `GEMINI_PLANS_DIR`, `GEMINI_SESSION_ID` and `GEMINI_CWD`, plus `CLAUDE_PROJECT_DIR` as a compatibility alias. Tool events take a regex matcher such as `write_file|replace` or `read_.*`; lifecycle events take exact strings; `"*"` or `""` matches everything.

Gemini CLI is the strictest of the three about stdout. The docs call it the golden rule: your script must not print any plain text to stdout other than the final JSON object, because a single `echo` or `print` before the JSON breaks parsing — and when parsing fails, Gemini CLI defaults to Allow and shows the whole output as a `systemMessage`. All logging and debugging goes to stderr, which Gemini captures but never parses as JSON. Exit codes follow the same 0 / 2 / other scale: 0 parses stdout as JSON, 2 is a system block with stderr as the rejection reason, and any other code is a warning, a non-fatal failure after which the CLI proceeds with the original parameters.

```
// .gemini/settings.json
{"hooks":{"BeforeTool":[{"matcher":"write_file|replace","hooks":[{"name":"secret-scanner","type":"command","command":"$GEMINI_PROJECT_DIR/.gemini/hooks/block-secrets.sh","timeout":5000,"description":"Scans writes for API keys"}]}]}}

#!/bin/bash
# .gemini/hooks/block-secrets.sh — stdout must be ONE JSON object and nothing else
input=$(cat)
echo "debug: tool=$(echo "$input" | jq -r '.tool_name')" >&2
secret=$(printf '%s' "$input" | jq -r '.tool_input.content // .tool_input.new_string // ""') || { echo "unreadable input" >&2; exit 2; }
if printf '%s' "$secret" | grep -Eq 'sk-[A-Za-z0-9]{20,}|ghp_[A-Za-z0-9]{36}|AKIA[0-9A-Z]{16}'; then
  jq -n '{decision:"deny",reason:"Possible secret detected in write"}'
else
  echo '{}'
fi
```

| What your hook does | Gemini CLI behavior |
| --- | --- |
| `exit 0` + one JSON object | Success; stdout is parsed for decisions |
| `exit 2` + reason on stderr | System block; stderr is the rejection reason (tool blocked, turn continues) |
| Any other exit code | Warning; non-fatal failure, and the CLI proceeds with the original parameters |
| Plain text on stdout | Parse fails; defaults to Allow and the output becomes a `systemMessage` |
| `{"decision":"deny","reason":"..."}` | BeforeTool blocks; AfterTool hides; BeforeAgent discards prompt; AfterAgent retries |
| `{"continue": false}` | Kills the whole agent loop immediately |
| `hookSpecificOutput.tool_input` | BeforeTool: merges over the model's arguments |
| `hookSpecificOutput.additionalContext` | Appended to the tool result or the prompt |
| `hookSpecificOutput.tailToolCallRequest` | AfterTool: runs another tool right after; its result replaces the original response |
| SessionEnd, Notification, PreCompress, SessionStart | Advisory: flow control ignored; PreCompress is async and cannot block |

A note that belongs in any 2026 guide to Gemini CLI hooks: the Gemini CLI documentation now carries a banner saying that for unpaid-tier and Google One users, Gemini CLI was replaced by Antigravity CLI on June 18, 2026. The hooks pages are still published and were last updated on December 9, 2026, and the mechanics above are what those pages specify. Gemini CLI also fingerprints project hooks on the hook's name and command: a hook that changes through a `git pull` is treated as a new, untrusted hook and triggers a warning before it executes. `/hooks panel` shows execution counts and recent output; `/hooks enable-all`, `/hooks disable-all`, `/hooks enable <name>` and `/hooks disable <name>` manage the list, and `hooks.disabled` in `settings.json` is the config-level off switch.

Gemini's best-practices page adds two security details that catch people out. Hooks run with your user privileges and inherit the Gemini CLI environment, and environment redaction is **off by default** — turn it on with `security.environmentVariableRedaction.enabled` and an `allowed` list for the variables a hook really needs. Hooks also run synchronously, so a slow hook delays the agent loop; use specific matchers instead of `*`, cache expensive work, and set tighter timeouts such as `timeout: 5000` for a fast validator.

---

## Side by side: the same deny decision in three JSON dialects

Porting a hook mostly means rewriting two strings: the block payload and the reason field. This is the same "refuse this tool call" answer written for each CLI, all with exit 0.

```
# Claude Code — PreToolUse (exit 0)
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Destructive command blocked by hook"}}

# Codex CLI — PreToolUse (exit 0): new shape, then the legacy block shape
{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"Destructive command blocked by hook"}}
{"decision":"block","reason":"Destructive command blocked by hook"}

# Gemini CLI — BeforeTool (exit 0): stdout must be pure JSON
{"decision":"deny","reason":"Destructive command blocked by hook"}
```

The shapes differ in more than spelling. Claude Code's decision lives inside `hookSpecificOutput` with the event name repeated in `hookEventName`; Codex CLI accepts the same shape and the legacy top-level block; Gemini CLI puts `decision` and `reason` at the top level, and on `AfterTool` a deny does not block anything — it hides the real tool output from the agent and sends your `reason` as the replacement.

---

## Exit code × stdout: one table for all three CLIs

Put the three contracts next to each other and the safe instruction is short: exit 2 or return a JSON deny, and never lean on exit 1 or on stderr noise.

| Outcome | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| `exit 0` + valid JSON | Fields apply: allow, deny, ask, defer, updatedInput, additionalContext | Parses hook-specific JSON: deny, additionalContext, allow + updatedInput | Parses JSON: decision, reason, hookSpecificOutput fields |
| `exit 2` + stderr | Blocking error; a PreToolUse call stays blocked even if the JSON says allow | Blocks the tool call; stderr is the reason | System block; stderr is the rejection reason |
| Any other exit code | Non-blocking error; the action proceeds unless `onFailure: "block"` (valid JSON can still decide) | No blocking effect; exit 0 and exit 2 are the two documented outcomes | Warning; non-fatal failure, and the CLI proceeds with the original parameters |
| Non-JSON noise on stdout | Read as plain text; the JSON is ignored, still exit 0 | Ignored on PreToolUse, PermissionRequest and PostToolUse; added as developer context on SessionStart and UserPromptSubmit | Parse failure → defaults to Allow and turns the output into a systemMessage |

---

## Timeouts: seconds, seconds and milliseconds

| CLI and hook kind | Default | Unit |
| --- | --- | --- |
| Claude Code — command, HTTP, MCP tool | 600 s | seconds |
| Claude Code — prompt / agent | 30 s / 60 s | seconds |
| Claude Code — UserPromptSubmit, Interrupt, PreModelSwitch, PostModelSwitch | 30 s | seconds |
| Claude Code — MessageDisplay / SessionEnd | 10 s / shared 1.5 s budget (up to 60 s when a hook sets a longer timeout) | seconds |
| Codex CLI — most hooks | 600 s | seconds |
| Codex CLI — SessionEnd, Interrupt | 1 s default, max 3 s | seconds |
| Gemini CLI — all command hooks | 60,000 ms | milliseconds |

The practical trap is the unit. A hook copied from a Codex CLI file with `timeout: 30` means 30 seconds there and 30 milliseconds in a Gemini `settings.json`, where the hook is canceled before it can even start; Gemini's best-practices page writes `timeout: 5000` for a 5-second validator. Claude Code cancels a timed-out hook and discards its output, and on `PreToolUse` the call then continues through the normal permission flow unless `onFailure` is `"block"`.

---

## Trust gates: who gets to run a hook

| CLI | What has to be trusted | Review and bypass | Until then |
| --- | --- | --- | --- |
| Claude Code | Workspace trust before any hook from a settings file | `/hooks` lists configured hooks and where each is defined; `--settings '{"disableAllHooks": true}'` or `--bare` for an untrusted repo | Interactive sessions hold back hooks from every settings file, including `~/.claude/settings.json`, until you accept the workspace trust dialog; `-p` and SDK sessions treat the folder as trusted |
| Codex CLI | The exact hook definition, by hash | `/hooks`: inspect sources, review, trust or disable; managed hooks are trusted by policy; `--dangerously-bypass-hook-trust` for one run | New or changed non-managed hooks are marked for review and skipped, and a startup warning points to `/hooks` |
| Gemini CLI | Fingerprint of the hook's name and command | `/hooks panel`, `/hooks enable` / `disable`, and the `hooks.disabled` list in `settings.json` | A new or changed project hook (for example after `git pull`) is treated as a new, untrusted hook and triggers a warning before it executes |

The sharpest edge is Claude Code's workspace trust. Before scripting `claude -p` over a repository you did not write, review its `.claude/` settings files, add `--bare`, or turn hooks off for that run with `--settings '{"disableAllHooks": true}'`; frontmatter hooks in a project subagent follow a stricter rule than settings-file hooks. On Codex CLI, a hash change from any edit — including a one-character tweak — sends the hook back to review, and managed hooks from `requirements.toml` cannot be disabled from the user hook browser. Gemini CLI's fingerprint changes when the hook name or command changes, which protects against a swapped command but also re-prompts after every edit.

---

## Beyond blocking: context, rewrites and switches

| Feature | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Handler types | command, http, mcp_tool, prompt, agent | command, mcp_tool (prompt and agent parsed but skipped) | command only |
| Several matching hooks | Run in parallel; permission precedence deny > defer > ask > allow | Run concurrently across all sources; a duplicate command can run twice | Run in parallel unless `sequential: true` |
| Context injection | `hookSpecificOutput.additionalContext`; capped at 10,000 characters | `additionalContext`; 2,500-token default limit, then spills to a file | `hookSpecificOutput.additionalContext` |
| Rewrite tool input | `updatedInput` replaces the whole input object | `allow` + `updatedInput`; Bash and apply_patch need a string `command` | `hookSpecificOutput.tool_input` merges over the model's arguments |

| Feature | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Background hooks | `async` / `asyncRewake` | `async: true`; up to 8 per session; cannot block | None — hooks run synchronously |
| Turn hooks off | `disableAllHooks` in settings, `--settings`, or delete the entry | `[features] hooks = false` (`codex_hooks` is a deprecated alias) | `/hooks disable-all` or the `hooks.disabled` list |

The one rule that survives every column: a hook is a guardrail, not a security boundary by itself. Claude Code's own docs call the `if` filter best-effort and tell you to use the permission system for allow and deny rules; Codex CLI says hosted tools and direct MCP App calls never reach the tool hook path and to treat hooks as a useful guardrail; Gemini CLI's best-practices page leads with "hooks execute arbitrary code with your user privileges" and recommends validating every input and limiting permissions. Layer hooks over sandboxing and permission rules rather than replacing them.

---

## Five silent traps that fail open

Every item below lets a blocked action run without stopping the agent, and none of them throws an error you would notice in the transcript unless you go looking.

| # | Trap | Why it fails open | Fix |
| --- | --- | --- | --- |
| 1 | Exit 1 to block | Only exit 2 blocks: Claude non-blocking error, Gemini warning + original params, Codex no blocking effect | Exit 2 + stderr, or exit 0 + JSON deny; Claude `onFailure: "block"` |
| 2 | Echo on stdout (Gemini) | Plain text breaks the JSON parse → defaults to Allow, output shown as `systemMessage` | Logs to stderr (`>&2`); one JSON object, checked with `jq` |
| 3 | Untrusted hook (Codex CLI) | Non-managed hooks are skipped until trusted by hash; edited hooks never run | `/hooks` review and trust; managed hooks via `requirements.toml` |
| 4 | Seconds vs milliseconds | Codex 600 s, Gemini 60,000 ms: `timeout: 30` on Gemini is 30 ms | Gemini in ms (5000 = 5 s); Claude / Codex in seconds |
| 5 | Unsupported Codex fields | PreToolUse `ask`, `approve`, `continue: false`, `stopReason`, `suppressOutput`: unsupported → run failed, call continues | `deny`, `allow`+`updatedInput` or exit 2; `continue: false` only where supported |

---

## 7-step checklist for production hooks

1. **Narrowest event and matcher** — `PreToolUse` / `BeforeTool` on `Bash` or `write_file|replace`, not `*`; add an `if` rule like `Bash(rm *)` on Claude Code.
2. **Exit 2 or a JSON deny, never exit 1** — put the reason on stderr; all three CLIs use stderr as the reason on exit 2.
3. **Keep stdout clean** — one JSON object, nothing else; any echo means Allow on Gemini CLI and a silently ignored JSON at exit 0 on Claude Code.
4. **Fail closed on purpose** — `onFailure: "block"` on Claude Code policy hooks; exit 2 from the script when `jq` cannot parse its input.
5. **Match the timeout unit** — seconds on Claude Code and Codex CLI, milliseconds on Gemini CLI; keep guard hooks under a second.
6. **Trust it, then re-trust after edits** — workspace trust on Claude Code, the `/hooks` hash on Codex CLI, the fingerprint warning on Gemini CLI.
7. **Test with real input** — pipe sample JSON and check `$?`, then use `/hooks`, `/hooks panel` and Claude Code's debug log.

---

## Official sources

- [Claude Code Docs — Hooks reference](https://code.claude.com/docs/en/hooks)
- [Claude Code Docs — Automate actions with hooks](https://code.claude.com/docs/en/hooks-guide)
- [OpenAI — Codex CLI Hooks](https://learn.chatgpt.com/docs/hooks)
- [Gemini CLI Docs — Hooks](https://geminicli.com/docs/hooks/)
- [Gemini CLI Docs — Hooks reference](https://geminicli.com/docs/hooks/reference/)
- [Gemini CLI Docs — Hooks best practices](https://geminicli.com/docs/hooks/best-practices/)

Full walkthrough with the tables and FAQ: [Hooks & Lifecycle Guardrails Across Claude Code, OpenAI Codex CLI & Gemini CLI (2026): Events, Exit Codes, JSON Contracts & 5 Silent Traps](https://techpulsedaily92.blogspot.com/2026/12/hooks-lifecycle-guardrails-across.html)

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — size your token spend before you wire hooks around an agent.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
