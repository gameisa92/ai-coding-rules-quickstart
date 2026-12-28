# 3-CLI Headless CI/CD Matrix: Claude Code, Codex CLI & Gemini CLI (2026)

Three CLIs, three headless entry points: **Claude Code** runs `claude -p` (add `--bare` in CI), **OpenAI Codex CLI** runs `codex exec`, and **Google Gemini CLI** runs `gemini -p`. All three accept a prompt, run once and print an answer — but "non-interactive" means three different things. A `claude -p` run with no permission mode starts in Manual mode and denies every call that would need approval, Codex CLI starts in a read-only sandbox, and Gemini CLI's default approval mode removes shell and write tools from the model's context — so a run that exits 0 can leave zero files changed.

Everything below was verified on December 28, 2026 against first-party documentation: Claude Code's [Run Claude Code programmatically](https://code.claude.com/docs/en/headless) and [permission modes](https://code.claude.com/docs/en/permission-modes) pages, Codex CLI's [Non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode) and [Codex GitHub Action](https://learn.chatgpt.com/docs/github-action) pages, and Gemini CLI's [headless automation tutorial](https://geminicli.com/docs/cli/tutorials/automation/), [headless mode reference](https://geminicli.com/docs/cli/headless/), [Trusted Folders](https://geminicli.com/docs/cli/trusted-folders/) and [Troubleshooting](https://geminicli.com/docs/resources/troubleshooting/) pages. Flags move fast; re-check the linked source before you copy a value.

## At a glance: the three headless commands

| Dimension | Claude Code (`claude -p`) | Codex CLI (`codex exec`) | Gemini CLI (`gemini -p`) |
| --- | --- | --- | --- |
| Headless entry | `-p` / `--print` (CI: add `--bare`) | `codex exec` (alias `codex e`) | `-p` / `--prompt`, piped stdin, or `CI=true` / `GITHUB_ACTIONS=true` |
| Default stance | Manual (v2.1.302+): calls that need approval are denied | read-only sandbox | `default` approval mode: shell, file writes, `web_fetch` excluded from the model's context (`interactive = false`) |
| Edit approval | `--permission-mode acceptEdits` | `--sandbox workspace-write` | `--approval-mode=auto_edit` |
| Full / YOLO | `--permission-mode auto` / `dontAsk` | `--sandbox danger-full-access` | `--approval-mode=yolo` |
| Structured output | `--output-format json` / `stream-json` | `--json` (JSONL) / `-o last.txt` | `-o json` / `-o stream-json` |
| Schema | `--json-schema` → `.structured_output` | `--output-schema ./schema.json` | prompted JSON → `jq -r '.response'` |
| Error signal | check `.is_error` (`.subtype` stays `"success"`) | non-zero exit + `turn.failed` / `error` | exit 0, 1, 42, 53 (+ 41, 44, 52, 54, 55, 130) |
| Session / trust | `--continue` / `--resume` / `--max-turns` | `--ephemeral` / `resume --last` / `--trust` | `--skip-trust` / `GEMINI_CLI_TRUST_WORKSPACE` |

The difference that bites first is the default stance. Since v2.1.302, a `claude -p` run with no permission mode starts in Manual mode, where any call that would prompt is denied unless an allow rule or hook approves it. Codex CLI starts in a read-only sandbox, so it can read a repo but not write to it. Gemini CLI starts in `default` approval mode, where tools flagged `interactive = false` — shell, file writes, `web_fetch` — never reach the model's context at all.

---

## 1. Claude Code: `claude --bare -p` for CI

`claude -p` (or `--print`) runs one prompt non-interactively and prints the answer. Not every flag combines with it: Claude Code rejects `--bg`, and rejects `--cloud` with a task description. The flags you actually pair with `-p` are `--continue`, `--allowedTools` and `--output-format`.

For CI, add `--bare`. It skips auto-discovery of hooks, skills, custom commands, subagents, MCP servers, auto memory and `CLAUDE.md`, so the run starts faster and loads nothing from the working directory or `~/.claude`. In bare mode Claude Code still reads settings files and their permission rules, but a hook in `~/.claude/settings.json` or an MCP server in the project's `.mcp.json` does not run. Bare mode needs `ANTHROPIC_API_KEY` in the environment, or an `apiKeyHelper` in the `--settings` JSON — it does not use your claude.ai login, your Console login, or the `CLAUDE_CODE_OAUTH_TOKEN` variable.

Omit `--bare` and the behavior flips in the other direction: `claude -p` runs the hooks in a project's `.claude/settings.json` and connects the MCP servers in its `.mcp.json`, even in a folder you have never trusted. There is no workspace trust dialog and no per-server approval prompt. The docs note `--bare` will become the default for `-p` in a future release.

| Claude Code flag | What it does | CI note |
| --- | --- | --- |
| `-p`, `--print` | One prompt, non-interactive | Pair with `--output-format json` |
| `--bare` | Skips hooks, skills, commands, subagents, MCP, auto memory, `CLAUDE.md` discovery | CI default; needs `ANTHROPIC_API_KEY` or `apiKeyHelper` — no OAuth / `CLAUDE_CODE_OAUTH_TOKEN` |
| `--output-format` | `text` (default), `json`, `stream-json` | `json` has `is_error`, `result`, `session_id`, `total_cost_usd` |
| `--json-schema` | Validates the answer against a JSON Schema; data in `.structured_output` | `format` is annotation only; field absent if Claude declines |
| `--allowedTools` | Pre-approves tools, e.g. `"Read,Bash(git commit *)"` | Space before `*` matters; auto mode drops a bare `Bash` entry |
| `--permission-mode` | `auto`, `dontAsk`, `acceptEdits` (also `default`, `plan`) | `dontAsk` is the locked-down CI choice |
| `--max-turns` | Caps the number of agent turns | Stops runaway loops |
| `--max-budget-usd` | Caps spend for the run | Stops background work when reached |
| `--continue` / `--resume` | Continues the last conversation or one by session ID | `--resume "$session_id"` for two-stage jobs |

### JSON output, `--json-schema` and the `.is_error` gate

`--output-format` takes `text` (default), `json` (one object with result, session ID and metadata), or `stream-json` (newline-delimited events; add `--verbose` and `--include-partial-messages` to watch tokens stream). The `json` object includes `total_cost_usd` and a per-model breakdown — both are client-side estimates.

The trap is the success signal. If an API error such as a failed sign-in or a rate limit ends the run, `is_error` is `true` while the `subtype` field is still `"success"`. Check `.is_error` before you consume `.result`. For schema-bound output, add `--json-schema` with a JSON Schema definition: the response keeps its metadata and puts the validated data in `structured_output`. Claude Code accepts the `format` keyword (such as `"format": "email"`) but treats it as an annotation and does not enforce it, and if a run ends without valid structured output — because Claude declined, for example — the response has no `structured_output` field at all.

| JSON field | Type | What to check before you trust the run |
| --- | --- | --- |
| `.is_error` | boolean | Check first; `true` on auth or rate-limit failure even when `.subtype` is `"success"` |
| `.subtype` | string | `"success"` alone is not proof the run answered |
| `.result` | string | Final text; if background work started another turn it holds only the last turn |
| `.structured_output` | object | Present only when `--json-schema` produced valid output; gate on `!= null` |
| `.earlier_results` | array | v2.1.353+; earlier turns' answers as strings, oldest first |
| `.total_cost_usd` | number | Client-side estimate; `--continue` / `--resume` reports the whole conversation |
| `.session_id` | string | Feed to `--resume` for the next stage |

```
# Bare mode skips hooks, skills, MCP, auto memory and CLAUDE.md discovery.
# Needs ANTHROPIC_API_KEY or apiKeyHelper — OAuth / CLAUDE_CODE_OAUTH_TOKEN is ignored.
SCHEMA='{"type":"object","properties":{"pass":{"type":"boolean"},"summary":{"type":"string"}},"required":["pass","summary"]}'
claude --bare -p "Review this diff for security issues" --output-format json --json-schema "$SCHEMA" --allowedTools "Read,Bash(git diff *)" --max-turns 8 --max-budget-usd 0.50 > out.json
jq -e '.is_error == false' out.json >/dev/null || exit 1
jq -e '.structured_output != null' out.json >/dev/null || exit 1
jq -r '.structured_output.summary' out.json
```

### Permissions, tool allow-lists and run limits

With no permission mode set, a `claude -p` run (v2.1.302+) starts in Manual mode and denies any call that needs approval. Pre-approve tools with `--allowedTools`, or set a baseline with `--permission-mode`: `auto` has a classifier model review most actions, `dontAsk` denies anything that would prompt (useful for locked-down CI), and `acceptEdits` writes files without prompting plus common filesystem commands such as `mkdir`, `touch`, `mv` and `cp`.

`--allowedTools` uses permission-rule syntax. With the trailing space-star, `Bash(git commit *)` matches `git commit` with or without arguments; the space before `*` is important because without it `Bash(git commit*)` would also match `git commit-tree`. In a run that starts in auto mode, Claude Code drops a bare `Bash` entry as a broad allow rule and evaluates each command instead. Bound the loop with `--max-turns` and the spend with `--max-budget-usd`.

Two hard limits apply to piped and background work. Piped stdin is capped at 10MB; exceed it and Claude Code exits with a clear error and non-zero status — write the content to a file and reference the path in the prompt instead. After Claude's last turn and closed stdin, a run can wait for background work 10 minutes by default, then stops it and discards partial results. Change the ceiling with `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS` (milliseconds, or `0` for no cap). If a run exits 0 but the answer is missing background work, check stderr for a line starting with `Background tasks still running`. When background work starts another turn, the `result` field holds only the last turn's text; on v2.1.353 or later the earlier answers are in the `earlier_results` array.

---

## 2. Codex CLI: `codex exec`, sandboxes and the removed `--full-auto`

`codex exec` (alias `codex e`) runs Codex once without the TUI. While it runs, progress streams to stderr and only the final agent message goes to stdout, so `codex exec "..." | tee notes.md` works like any Unix filter. By default it runs in a **read-only sandbox**: allow edits with `--sandbox workspace-write`, and broader access with `--sandbox danger-full-access` only in an isolated runner or container.

`--full-auto` is no longer supported. Update scripts to `--sandbox workspace-write`, or use `--approve-for-me` to route approval requests through automatic review with the workspace-write sandbox. Local `codex exec` and `codex review` load project configuration and project-defined MCP servers only for trusted projects, even in a writable sandbox — pass `--trust` to save trust for this and future chats. Trust persists with `--ephemeral`, and `--trust` cannot be combined with `--ignore-user-config`. Use `--ignore-user-config` to skip `$CODEX_HOME/config.toml` and `--ignore-rules` to skip user and project execpolicy `.rules` files. Codex requires a Git repository; override that check with `--skip-git-repo-check`.

| Codex CLI flag | Effect | Default / caveat |
| --- | --- | --- |
| `codex exec` (`codex e`) | Runs one task non-interactively | Progress on stderr, final message on stdout |
| `--sandbox workspace-write` | Allows edits inside the workspace | Default is read-only |
| `--sandbox danger-full-access` | Full filesystem and network access | Only in an isolated runner or container |
| `--full-auto` | Removed | Use `--sandbox workspace-write` or `--approve-for-me` |
| `--ephemeral` | No session rollout files on disk | `--trust` still persists with it |
| `--trust` | Saves project trust; loads project config and MCP for this and later chats | Cannot combine with `--ignore-user-config` |
| `--ignore-user-config` | Skips `$CODEX_HOME/config.toml` | For hermetic CI runs |
| `--ignore-rules` | Skips user and project execpolicy `.rules` files | Controlled automation only |
| `--skip-git-repo-check` | Allows a run outside a Git repository | A Git repo is required by default |

### JSONL events, `--output-schema` and `-o`

With `--json`, stdout becomes a JSON Lines stream of every event Codex emits. Event types include `thread.started`, `turn.started`, `turn.completed`, `turn.failed`, `item.*` and `error`; item types cover agent messages, reasoning, command executions, file changes, MCP tool calls, web searches and plan updates. Only need the final message? `-o <path>` / `--output-last-message <path>` writes it to a file and still prints it to stdout.

For structured data, `--output-schema ./schema.json` asks for a final response that conforms to a JSON Schema — useful for job summaries, risk reports or release metadata — and pairs naturally with `-o`. On stdin: if you pipe input and also pass a prompt argument, Codex treats the prompt as the instruction and the piped content as extra context. Omit the prompt argument and Codex reads the prompt from stdin; `codex exec -` forces that behavior explicitly.

| Output flag | What you get |
| --- | --- |
| `--json` | JSONL events on stdout: `thread.started`, `turn.started`, `item.*`, `turn.completed`, `turn.failed`, `error` |
| `--output-schema file` | Final answer forced into the given JSON Schema |
| `-o`, `--output-last-message path` | Final message written to a file and still printed to stdout |

| JSONL event | Meaning | CI gate |
| --- | --- | --- |
| `thread.started` | Session begins; carries `thread_id` | Capture it to resume |
| `turn.started` | A turn begins | Log only |
| `item.started` / `item.updated` / `item.completed` | Agent messages, reasoning, command executions, file changes, MCP calls, web searches, plan updates | Inspect `item.type` and `item.status` |
| `turn.completed` | Turn finished with usage tokens (input, cached_input, output, reasoning_output) | Require it before trusting the run |
| `turn.failed` | The turn failed | Fail the job |
| `error` | Error event | Fail the job and print the message |

### GitHub Actions: `openai/codex-action@v1` and the two-job pattern

In GitHub Actions the docs point to `openai/codex-action@v1` instead of installing the CLI and passing the API key to a shell step. The action installs Codex, starts a Responses API proxy when you supply `openai-api-key`, and runs `codex exec` under the permissions you set. Its `safety-strategy` defaults to `drop-sudo`, which removes sudo before Codex runs and is irreversible for the job; `unprivileged-user` pairs with `codex-user` to run as a specific account. The `read-only` option keeps Codex from changing files or using the network but still runs with elevated privileges, so do not rely on it alone to protect secrets. `allow-users` and `allow-bots` restrict who can trigger the workflow.

The least-privilege pattern is two jobs. Job 1 has `contents: read`, gets the API key only inside the Codex action step (through its proxy), and uploads the diff as a patch artifact. Job 2 has `contents: write` and `pull-requests: write` and no API key at all: it downloads the patch, applies it and opens a PR. The docs are blunt about the rule that makes this safe: do not set `OPENAI_API_KEY` or `CODEX_API_KEY` as a job-level environment variable in workflows that check out or run repository-controlled code, because build scripts, tests, dependency lifecycle hooks or a compromised action in the same job can read them.

```
codex exec --sandbox workspace-write --json "Run npm test --silent, fix only the failure" -o last.txt

# .github/workflows/codex-fix.yml — two jobs, two token scopes
jobs:
  fix:
    permissions: { contents: read }
    outputs: { has_patch: "${{ steps.diff.outputs.has_patch }}" }
    steps:
      - uses: actions/checkout@v5
        with: { ref: "${{ github.event.workflow_run.head_sha }}", persist-credentials: false }
      - uses: openai/codex-action@v1
        with:
          openai-api-key: ${{ secrets.OPENAI_API_KEY }}
          prompt: "Run npm test --silent, fix only what fails, rerun tests."
      - id: diff
        run: git add -N . && git diff --binary HEAD > codex.patch; [ -s codex.patch ] && echo has_patch=true >> "$GITHUB_OUTPUT"
      - uses: actions/upload-artifact@v4
        if: steps.diff.outputs.has_patch == 'true'
        with: { name: codex-fix-patch, path: codex.patch }
  open_pr:
    needs: fix
    permissions: { contents: write, pull-requests: write }
    steps:
      - uses: actions/checkout@v5
      - uses: actions/download-artifact@v4
        with: { name: codex-fix-patch }
      - run: git apply --index codex.patch && git switch -c codex/auto-fix && git commit -m "Codex auto-fix" && git push origin HEAD
        env: { GH_TOKEN: "${{ github.token }}" }
```

---

## 3. Gemini CLI: `gemini -p`, `--approval-mode` and exit codes

`gemini -p "..."` (or `--prompt`) runs once and prints to stdout. Headless mode is also entered when input or output is piped or redirected, and — in the source, though not the docs page — when `CI=true` or `GITHUB_ACTIONS=true`. A bare positional prompt in a real terminal opens the interactive UI; pipe or redirect it and the same command runs headless. A headless run with no prompt and no stdin exits with code 42. Piped stdin goes in front of the `-p` text.

`--output-format` (alias `-o`) takes `text` (default), `json` or `stream-json`. The `json` shape is `{response, stats, error?}` — the answer in `response`, token and latency metrics in `stats`, error details only if the request failed; the source's JSON output type adds `session_id` and `warnings`, which the docs leave out. `stream-json` emits JSONL events: `init`, `message`, `tool_use`, `tool_result`, `error` and `result`.

`--approval-mode` accepts `default`, `auto_edit`, `yolo` and `plan`. `auto_edit` auto-approves edit tools (replace, write_file) while prompting for others; `plan` is read-only; `yolo` approves all tool calls. The older `--yolo` / `-y` flag is deprecated and cannot be combined with `--approval-mode` — use `--approval-mode=yolo` instead. Add `-s` / `--sandbox` to run tools in the sandbox. For folder trust, pass `--skip-trust` or set `GEMINI_CLI_TRUST_WORKSPACE=true`; with folder trust enabled, an untrusted folder in a headless environment throws `FatalUntrustedWorkspaceError` and exits.

| Gemini CLI flag | What it does | Note |
| --- | --- | --- |
| `-p`, `--prompt` | Forces headless mode and prints to stdout | Pipe or redirect, or `CI=true` / `GITHUB_ACTIONS=true`, also enters headless; no prompt and no stdin → exit 42 |
| `-o`, `--output-format` | `text` (default), `json`, `stream-json` | `json` is `{response, stats, error?}`; source adds `session_id` and `warnings` |
| `--approval-mode` | `default`, `auto_edit`, `yolo`, `plan` | `auto_edit` approves edit tools only; `plan` is read-only |
| `--yolo`, `-y` | Auto-approves all actions | Deprecated; cannot combine with `--approval-mode` (use `--approval-mode=yolo`) |
| `-s`, `--sandbox` | Runs tools inside the sandbox | Pair with `auto_edit` in CI |
| `--skip-trust` | Trusts the workspace for this session | Or `GEMINI_CLI_TRUST_WORKSPACE=true`; untrusted folder → exit 55 in headless |

### Exit codes: four in the docs, six more in the source

Branch on the exit code first, not on the JSON. The headless reference documents four codes: 0 success, 1 general error or API failure, 42 input error, and 53 turn limit exceeded. The troubleshooting page and the source define more: 41 authentication error, 44 sandbox error, 52 config error (such as an admin-disabled YOLO mode), 54 fatal tool error, 55 untrusted folder in headless mode, and 130 cancelled.

| Exit code | Meaning | Defined in |
| --- | --- | --- |
| 0 | Success | Headless docs |
| 1 | General error or API failure | Headless docs |
| 42 | Input error (invalid prompt or arguments; also no prompt + no stdin) | Docs / source |
| 53 | Turn limit exceeded (maxSessionTurns) | Headless docs |
| 41 | Authentication error | Troubleshooting / source |
| 44 | Sandbox error (Docker, Podman, Seatbelt) | Troubleshooting / source |
| 52 | Config error, e.g. admin-disabled YOLO | Source |
| 54 | Fatal tool error | Source |
| 55 | Untrusted folder in headless mode | Source |
| 130 | Cancelled | Source |

### The silent trap: default approval mode hides write tools

In the default approval mode, Gemini CLI's policy engine marks tools that need approval as `interactive = false` and excludes them from the model's context — shell, file writes, `web_fetch` and the like. The model never learns those tools exist, so the run can answer cheerfully, exit 0, and have modified zero files. A CI run that is supposed to edit code needs `--approval-mode=auto_edit` (or `yolo` in an isolated sandbox) plus `-s`.

```
# Headless + sandbox + trusted workspace, machine-readable JSON
gemini -p "Fix the failing lint errors and summarize the change" --approval-mode=auto_edit -s --skip-trust -o json > gemini.json
code=$?
[ "$code" -eq 0 ] || { echo "gemini exited $code"; exit "$code"; }
jq -e '.error == null' gemini.json >/dev/null || exit 1
jq -r '.response' gemini.json > answer.txt
# exit codes: 0 ok · 1 error · 42 bad input · 53 turn limit
# source: 41 auth · 44 sandbox · 52 config · 54 fatal tool · 55 untrusted · 130 cancel
```

---

## Exit codes and error gates: one table for all three

| CLI | Success signal | Failure signal | Gate |
| --- | --- | --- | --- |
| Claude Code | `.is_error == false`, and `.structured_output != null` when `--json-schema` is used | `.is_error: true` even when `.subtype` is `"success"` (auth error, rate limit) | `jq -e '.is_error == false'` before reading `.result` |
| Codex CLI | `turn.completed` in the `--json` stream, no `turn.failed` / `error` | `turn.failed`, `error`, or a non-zero exit | `grep -q '"type":"turn.completed"'`; reject `turn.failed` |
| Gemini CLI | exit 0 and `.error == null` in `-o json` | exit 1, 42, 53 (docs) + 41 auth, 44 sandbox, 52 config, 54 fatal tool, 55 untrusted, 130 cancelled (source); `.error` non-null | check `$?` first, then `jq -e '.error == null'` |

### One jq gate for all three CLIs

Each CLI reports failure in a different shape, so a wrapper script that normalizes the three payloads into one exit status keeps the workflow YAML readable. Save the three outputs (Claude `--output-format json`, Codex `--json`, Gemini `-o json`) and run this gate.

```
#!/usr/bin/env bash
# ci-gate.sh <claude.json> <codex.jsonl> <gemini.json>
set -euo pipefail
jq -e '.is_error == false and (.structured_output // .result) != null' "$1" >/dev/null || { echo "Claude Code failed"; exit 1; }
grep -q '"type":"turn.completed"' "$2" || { echo "Codex never completed"; exit 1; }
grep -q '"type":"turn.failed"' "$2" && { echo "Codex reported turn.failed"; exit 1; }
jq -e '(.error == null) and (.response | length > 0)' "$3" >/dev/null || { echo "Gemini CLI failed"; exit 1; }
echo "All three headless runs passed"
```

---

## CI authentication and secret isolation

Each CLI has its own way to authenticate an unattended run and its own way to leak a key if you misconfigure it.

| Topic | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| CI credential | `ANTHROPIC_API_KEY` or `apiKeyHelper` in `--bare` (OAuth and `CLAUDE_CODE_OAUTH_TOKEN` ignored) | `OPENAI_API_KEY` to the `codex-action@v1` proxy, or `CODEX_API_KEY` set inline for one run | An authenticated CLI; `--skip-trust` or `GEMINI_CLI_TRUST_WORKSPACE=true` for folder trust |
| Do not expose | Hooks and `.mcp.json` from untrusted repos (`--bare` skips them) | `OPENAI_API_KEY` / `CODEX_API_KEY` in job-level env where repo code runs | Trusting an untrusted folder; default approval hides write tools anyway |
| Safe default | Manual mode (v2.1.302+): calls that need approval are denied | read-only sandbox; project config and MCP only for trusted projects | default approval excludes shell, file writes and `web_fetch` from context |
| Hardening flags | `--bare`, `--allowedTools`, `--permission-mode dontAsk`, `--max-turns`, `--max-budget-usd` | `safety-strategy: drop-sudo` (default), `unprivileged-user`, `allow-users` / `allow-bots` | `--approval-mode=auto_edit`, `-s`, `--skip-trust`, `--output-format json` |

---

## Five silent traps in production headless CI

These five failure modes are easy to miss because none of them looks like a crash.

| # | CLI | Trap | Symptom | Fix |
| --- | --- | --- | --- | --- |
| 1 | Claude Code | `subtype: "success"` with `is_error: true` | Auth errors and rate limits leave `.subtype` `"success"` while `.is_error: true` | Gate on `jq -e '.is_error == false'` before `.result` |
| 2 | Claude Code | Omitting `--bare` in untrusted repos | Hooks in `.claude/settings.json` and `.mcp.json` servers run with no trust dialog; `--bare` needs an API key, not OAuth | Add `--bare` and set `ANTHROPIC_API_KEY` |
| 3 | Codex CLI | Job-level API key & removed `--full-auto` | Job-level `OPENAI_API_KEY` is readable by npm / pytest lifecycle hooks | `codex-action@v1` (`drop-sudo`), two jobs, `--sandbox workspace-write` |
| 4 | Gemini CLI | Untrusted folder exit 55 & silent write deny | Untrusted folder aborts headless; default mode marks write/shell tools `interactive=false` → exit 0, zero files written | `--skip-trust`, `--approval-mode=auto_edit`, `-s` |
| 5 | Claude Code | 10MB stdin cap & 10-minute background cap | Piped stdin over 10MB fails; background subagents stop after 10 min (stderr warning, exit 0) | Pass a file path; raise `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS` |

### 7-step checklist before wiring an AI CLI into CI

1. **Pick the entry** — `claude --bare -p`, `codex exec` or `gemini -p`; prompt in a file.
2. **Keys out of job env** — Claude `ANTHROPIC_API_KEY` / `apiKeyHelper` (not OAuth); Codex `codex-action@v1` proxy or inline `CODEX_API_KEY`.
3. **Least permission** — `--allowedTools` or `dontAsk`; `--sandbox workspace-write`; `--approval-mode=auto_edit` + `-s`.
4. **Trust explicitly** — Codex `--trust`; Gemini `--skip-trust` or `GEMINI_CLI_TRUST_WORKSPACE=true`; never omit `--bare` in untrusted repos.
5. **Parse structured output** — Claude `--output-format json` + `--json-schema`; Codex `--json` + `--output-schema`; Gemini `-o json`.
6. **Gate success** — Claude `.is_error false` and `.structured_output != null`; Codex `turn.completed`, no `turn.failed`; Gemini exit 0, `.error null`.
7. **Bound turns and cost** — `--max-turns`, `--max-budget-usd`, `CLAUDE_CODE_PRINT_BG_WAIT_CEILING_MS`; stdin under 10MB; writes in job 2.

---

## Official sources

- [Claude Code Docs — Run Claude Code programmatically (headless)](https://code.claude.com/docs/en/headless)
- [Claude Code Docs — Choose a permission mode](https://code.claude.com/docs/en/permission-modes)
- [OpenAI — Codex CLI non-interactive mode](https://learn.chatgpt.com/docs/non-interactive-mode)
- [OpenAI — Codex GitHub Action](https://learn.chatgpt.com/docs/github-action)
- [Gemini CLI Docs — Automate tasks with headless mode](https://geminicli.com/docs/cli/tutorials/automation/)
- [Gemini CLI Docs — Headless mode reference](https://geminicli.com/docs/cli/headless/)
- [Gemini CLI Docs — Trusted Folders](https://geminicli.com/docs/cli/trusted-folders/)
- [Gemini CLI Docs — Troubleshooting (exit codes)](https://geminicli.com/docs/resources/troubleshooting/)

Full walkthrough with the tables and FAQ: [Headless CI/CD Automation Across Claude Code (claude -p), Codex CLI (codex exec) & Gemini CLI (gemini -p) (2026): Flags, JSON Schemas, Exit Codes & 5 Silent Traps](https://techpulsedaily92.blogspot.com/2026/12/headless-cicd-automation-across-claude.html)

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — size your token spend before you wire an agent into CI.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
