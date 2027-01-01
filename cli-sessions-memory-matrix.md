# CLI Sessions & Memory Matrix: Claude Code vs OpenAI Codex CLI vs Gemini CLI (2026–2027)

Sessions, compaction, checkpoints and memory are the four parts of an AI coding CLI that decide what survives. A **session** is the saved conversation you come back to. **Compaction** is how that conversation gets squeezed into a summary when the context window fills. **Checkpoints** are the undo button for the files the agent touched. **Memory** is what the tool keeps between sessions — the rules you wrote by hand and, in two of the three CLIs, the notes it writes to itself. They sound like one feature until the day you resume a session from a second terminal, watch a compaction drop the rule you relied on, or rewind a file that Bash edited behind the checkpoint's back.

This page lines up **Claude Code**, **OpenAI Codex CLI** and **Google Gemini CLI** on one screen: resume and fork flags, compaction triggers and what survives, rollback models, memory defaults and caps, the 5 silent traps and a 7-step checklist. Everything comes from the first-party documentation, checked on **January 1, 2027**: Claude Code's [Manage sessions](https://code.claude.com/docs/en/sessions), [Checkpointing](https://code.claude.com/docs/en/checkpointing), [Explore the context window](https://code.claude.com/docs/en/context-window), [How Claude remembers your project](https://code.claude.com/docs/en/memory), [Explore the .claude directory](https://code.claude.com/docs/en/claude-directory), [Commands](https://code.claude.com/docs/en/commands) and [CLI reference](https://code.claude.com/docs/en/cli-reference) pages; OpenAI's Codex [Developer commands](https://learn.chatgpt.com/docs/developer-commands), [Command line options](https://learn.chatgpt.com/docs/cli/reference), [Slash commands](https://learn.chatgpt.com/docs/cli/slash-commands), [Memories](https://learn.chatgpt.com/docs/customization/memories), [Configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference) and [Sample configuration](https://learn.chatgpt.com/docs/config-file/config-sample) pages; and Gemini CLI's [Session management](https://geminicli.com/docs/cli/session-management/), [Checkpointing](https://geminicli.com/docs/cli/checkpointing/), [CLI commands](https://geminicli.com/docs/reference/commands/), [Configuration](https://geminicli.com/docs/reference/configuration/), [Settings](https://geminicli.com/docs/cli/settings/) and [Hooks reference](https://geminicli.com/docs/hooks/reference/) pages.

**TL;DR:** Claude Code resumes with `claude --continue` or `--resume [name|session-id|transcript-path]`, branches in-process with `/branch [name]` or forks with `--fork-session` — two processes resuming one session write to one transcript and can lose messages. Its checkpoints are on by default (100 snapshots per session, about 30 days), `/rewind` is also `/undo` or double `Esc`, but Bash-only edits and most background subagent edits are not tracked. Auto memory is on by default and loads only the first 200 lines or 25KB of `MEMORY.md`. Codex CLI resumes with `codex resume` and forks with `codex fork` (a worktree fork needs an explicit session ID), has no documented hidden snapshot store — use Git checkpoints and `codex review` — and its local memories are off by default (`[features] memories = true`). Gemini CLI auto-saves chats under `~/.gemini/tmp/<project_hash>/chats/`, compresses with `/compress` at `model.compressionThreshold` 0.5, and its file checkpointing is off by default: the `--checkpointing` CLI flag was removed in v0.11.0, so enable it in `settings.json` and restore with `/restore`. Five silent traps close the guide.

## At a glance: the four layers across three CLIs

| Layer | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Resume latest | `claude --continue` (`-c`) | `codex resume --last` (`--all` to look beyond the current directory) | `gemini --resume` (`-r`) |
| Resume a specific session | `claude --resume <name>`, `<session-id>` or `<transcript-path>` | `codex resume <SESSION_ID>` (UUID or session name) | `gemini --resume 1` or `gemini --resume <UUID>` |
| Fork / branch | `/branch [name]` in-process, `/fork [prompt]`, `--fork-session` in a new process | `codex fork [--last] [--all] [SESSION_ID]`, `/fork` in the TUI | No fork verb; tagged chat checkpoints with `/resume save <tag>` |
| Manual compaction | `/compact [instructions]` | `/compact` | `/compress` |
| Auto compaction | Auto-compact near the auto-compact window; `/autocompact <tokens>` moves the trigger | `model_auto_compact_token_limit`, `model_post_turn_compact_threshold_percent` | `model.compressionThreshold` default `0.5` (restart required) |
| Checkpoints / undo | On by default; `/rewind` (alias `/undo`, double `Esc`), 100 snapshots per session, ~30 days | No hidden snapshot store documented; Git + `codex review` | Off by default; `general.checkpointing.enabled = true`, then `/restore` |
| Auto memory | On by default; `~/.claude/projects/<project>/memory/MEMORY.md`, loads first 200 lines or 25KB | Off by default; `[features] memories = true`; `$CODEX_HOME/memories_v2/` | No auto-extract store; `GEMINI.md` hierarchy only |
| Instruction file | `CLAUDE.md` (also `AGENTS.md` in its place) | `AGENTS.md` | `GEMINI.md` |

The one-line version: Claude Code is the only one of the three that ships snapshots on by default, the only one with an auto-memory store enabled out of the box and the only one that publishes a full "what survives compaction" table. Codex CLI keeps the state in Git and in a config file you can read. Gemini CLI has the most knobs and the strictest "off until you turn it on" defaults.

| Storage | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Transcripts | `~/.claude/projects/<project>/<session-id>.jsonl` (JSONL) | Codex home sessions, managed with `codex resume`, `archive`, `delete` | `~/.gemini/tmp/<project_hash>/chats/` (full histories, tool I/O, token stats) |
| Auto memory | `~/.claude/projects/<project>/memory/` with `MEMORY.md` index + one topic file per memory; `autoMemoryDirectory` relocates it | `$CODEX_HOME/memories_v2/` for a fresh Codex home; keeps `$CODEX_HOME/memories/` if it already exists; `memories.version` picks explicitly | None — instruction files only |
| File checkpoints | Snapshot files kept by Claude Code, ~30 days (`cleanupPeriodDays`) | Your Git history | Shadow Git repo at `~/.gemini/history/<project_hash>` |
| Cleanup default | `cleanupPeriodDays` 30 days (minimum 1; `0` is a validation error); memory directory excluded | `codex archive` hides, `codex delete <SESSION_UUID> --force` removes | Session auto-cleanup on: `maxAge` `"30d"`, `minRetention` `"1d"`, no count cap |

---

## 1. Sessions: resume, branch and fork without two writers on one transcript

All three CLIs save conversations per project, and all three let you reopen one, copy it, or start a clean one. The differences sit in the flags, in what a branch inherits, and in what happens when the same session is opened twice.

| Action | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Resume latest | `claude --continue` (`-c`), most recent session in the current directory | `codex resume --last`; add `--all` to look beyond the current directory | `gemini --resume` (`-r`) loads the most recent session |
| Resume by handle | `claude --resume <name>`, `<session-id>` or `<transcript-path>`; `--from-pr <number>` filters the picker by PR; `/resume` inside a session | `codex resume <SESSION_ID>`; `--include-non-interactive` adds `codex exec` runs; `/resume` has Cwd / Repo / All scopes, `Ctrl+T` previews | `gemini --resume 1` by index or `gemini --resume <UUID>`; `/resume` opens a browser with `/` search, `x` to delete |
| Clean slate | `/clear [name]` starts fresh and keeps the old session resumable; pass a name to label the session you are leaving | `/clear` starts a fresh chat, `/new` resets context without leaving the CLI, `/rename` names the chat | `/clear` clears conversation context and starts a new session; `Ctrl+L` only redraws the screen |
| Branch or fork | `/branch [name]` in-process (permission grants, background subagents and background Bash keep running); `/fork [prompt]` copies into a new background session; `--fork-session` forks into a separate process | `codex fork [--last] [--all] [SESSION_ID]`; `/fork` in the TUI; `codex exec fork <SESSION_ID> [PROMPT]` for scripted runs | No fork verb; manual tagged chat checkpoints with `/resume save <tag>`, `/resume list`, `/resume resume <tag>` (alias `/chat ...`), scoped to the current project |
| Worktree isolation | `--fork-session` plus your own worktree | `codex fork <SESSION_ID> --worktree` — explicit ID and local execution only; `--last`, the picker and `codex resume` cannot use `--worktree` | Pair parallel sessions with Git worktrees by hand |
| List, archive, delete | `/resume` picker, `claude purge` for a project's transcripts; `cleanupPeriodDays` sweep (default 30 days) | `codex archive` / `codex unarchive <SESSION>`, `codex delete <SESSION_UUID> --force`, `/archive`, `/delete` | `gemini --list-sessions`, `gemini --delete-session <index-or-id>`, `x` in the browser |

The trap worth memorizing lives in Claude Code's sessions page: if you resume the same session in two terminals or two `claude -p` runs at the same time, both write to one transcript, and when you resume it later messages from one of them can be missing. Adding `--fork-session` to each command gives both conversations their own file. `/branch` keeps the same process and carries your "allow for this session" grants; `--fork-session` starts a new process without them, so you re-approve there.

Codex CLI has its own directory wrinkle: when the current directory differs from a session's saved directory, `codex resume` and `codex fork` ask which one to use — set `tui.resume_cwd` to `"current"` or `"session"` to answer once, and an explicit `--cd` (`-C`) overrides both.

```
# Claude Code — resume, branch in-process, fork into a new process
claude --continue
claude --resume auth-refactor
claude --resume 7f3c2a1e-... --fork-session
claude --from-pr 812
# inside a session: /resume   /branch try-streaming-approach   /clear release-prep

# Codex CLI — resume, fork, managed worktree fork
codex resume --last
codex resume 4b1d... --all
codex fork --last
codex fork 4b1d... --worktree
codex exec resume --last "summarize what we changed"
# inside the TUI: /resume (Cwd · Repo · All, Ctrl+T preview)   /fork

# Gemini CLI — resume by index or UUID, manual tagged chat checkpoints
gemini --resume
gemini --resume 1
gemini --resume a1b2c3d4-e5f6-7890-abcd-ef1234567890
# inside a session: /resume   /resume save decision-point   /resume list   /resume resume decision-point
```

---

## 2. Compaction: what triggers it and what actually survives

When a long session fills the context window, each CLI replaces part or all of the conversation with a summary. That summary is lossy by design, so the question is not whether compaction happens but which instructions reload from disk afterward and which get summarized away.

| Layer | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Manual | `/compact [instructions]` — the instructions focus the summary | `/compact` — confirm the summary in the TUI | `/compress` — replaces the entire chat context with a summary |
| Auto trigger | Auto-compact runs near the auto-compact window and works the same way as the manual pass | `model_auto_compact_token_limit` (unset uses model defaults); `model_post_turn_compact_threshold_percent` compacts after a final response at 0–100% of usable context, 0 or unset disables it | `model.compressionThreshold` default `0.5`, requires restart |
| Scope and caps | Window depends on model and configuration; `/autocompact <tokens>` moves the trigger, `/context` shows what is consuming it | `model_auto_compact_token_limit_scope`: `total` (default) counts the whole active context, `body_after_prefix` only growth after the carried prefix | `contextManagement.historyWindow.maxTokens` 150000, `retainedTokens` 40000; `messageLimits.normalMaxTokens` 2500, `retainedMaxTokens` 12000, `normalizationHeadRatio` 0.25 (experimental) |
| Custom summary | Pass instructions to `/compact`, or use `/rewind` → Summarize from here / up to here and type focus notes | `compact_prompt` inline, or `experimental_compact_prompt_file` for a file | Summarizer model aliases in `modelConfigs`; `model.summarizeToolOutput` caps per-tool output (currently `run_shell_command` only) |
| Pre-compaction hook | `SessionStart` hooks whose matcher is `compact` run and their output is added to the compacted context | Not listed as a dedicated compaction knob in the docs checked | `PreCompress` hook (trigger `auto` or `manual`) — advisory, asynchronous, cannot block or modify the summary |

Claude Code is the only one of the three that publishes a full "what survives compaction" table, and it is the most useful page to read before a long session. It reloads:

- the system prompt and output style,
- the project-root `CLAUDE.md` and unscoped rules (including `.claude/rules/` without `paths:` frontmatter),
- auto memory,
- skill descriptions (needs v2.1.304 or later),
- a fresh git status snapshot,
- the plan written in plan mode,
- and — on v2.1.345 or later — the paths of up to five of the most recently modified files so Claude can read them again.

Invoked skill bodies are added back up to per-skill and total token limits, oldest dropped first, and background commands and subagents keep running. What it does **not** keep whole: rules with `paths:` frontmatter and subdirectory `CLAUDE.md` files reload only on demand, so compaction can summarize them away with the rest of the history; context a hook added earlier is summarized like ordinary conversation. If a rule must outlive compaction, put it in the project-root `.claude/rules/` without `paths:` frontmatter, or move it into the root `CLAUDE.md`.

Gemini CLI's `contextManagement` block is labelled Experimental in the settings schema, and its history window, retained tokens and message limits are the numbers to watch when a long session starts trimming turns. `model.maxSessionTurns` defaults to `-1` (unlimited); set a positive number and interactive mode stops sending requests when it is reached. Codex CLI's remote compaction is a provider capability: `remote_compaction = "v2"` sends compaction triggers through the Responses API, while `unsupported` uses local compaction.

```
# Claude Code — steer or inspect compaction from inside a session
/compact focus on the auth bug fix and the failing test names
/context
/autocompact 500k
# keep a SessionStart hook that re-injects state after compaction
# (its matcher must be: compact)
```

```toml
# Codex CLI — ~/.codex/config.toml compaction keys
model_auto_compact_token_limit = 150000
model_auto_compact_token_limit_scope = "total"   # total | body_after_prefix
model_post_turn_compact_threshold_percent = 70   # 0-100; 0 or unset = off
compact_prompt = "Keep the current task, open decisions and file paths verbatim."
# experimental_compact_prompt_file = "/abs/path/compact_prompt.txt"

# Custom provider capability: remote vs local compaction
[model_providers.proxy.capabilities]
remote_compaction = "unsupported"   # unsupported (local) | v2 (via Responses)
```

```json
// Gemini CLI — ~/.gemini/settings.json compaction and context keys
{
  "model": {
    "compressionThreshold": 0.5,
    "maxSessionTurns": -1,
    "summarizeToolOutput": { "run_shell_command": { "tokenBudget": 2000 } }
  },
  "contextManagement": {
    "historyWindow": { "maxTokens": 150000, "retainedTokens": 40000 },
    "messageLimits": { "normalMaxTokens": 2500, "retainedMaxTokens": 12000, "normalizationHeadRatio": 0.25 }
  }
}
```

---

## 3. Checkpoints and rewind: three very different rollback models

Being able to undo a bad edit is where the three CLIs diverge most. Claude Code keeps its own file snapshots for you and switches them on by default. Codex CLI documents no hidden edit-snapshot store at all and points at Git plus its worktree fork and review flow. Gemini CLI has a real shadow-Git checkpointer, but it is off unless you enable it in `settings.json`.

| Layer | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Default | On by default; a new checkpoint on every prompt that starts a turn | No hidden snapshot store documented; Git-first workflow | Off by default |
| How to enable | Nothing to enable; checkpoints travel with the conversation, so `/rewind` works after a resume | Commit or branch in Git before a big change; `codex fork <ID> --worktree` isolates an experiment | `settings.json`: `"general": { "checkpointing": { "enabled": true } }` — the `--checkpointing` CLI flag was removed in v0.11.0 |
| Restore | `/rewind` (alias `/undo`, or double `Esc` on an empty prompt) → Restore code and conversation / Restore conversation / Restore code / Summarize from here / Summarize up to here | `codex review` / `/review` (`--uncommitted`, `--base`, `--commit`) to inspect; `git restore`, `git worktree` to undo | `/restore` lists checkpoints; `/restore <checkpoint_file>` restores files and conversation and re-proposes the original tool call |
| What is captured | File snapshots for files Claude edited with its file tools; keeps the 100 most recent checkpoints per session | Whatever you commit; forked sessions into managed worktrees | Before a file-modifying tool runs: a commit in the shadow Git repo at `~/.gemini/history/<project_hash>`, plus conversation history and the pending tool call |
| Retention | Snapshot files age out with the retention sweep, by default about 30 days after the session last saved one (`cleanupPeriodDays`, minimum 1) | Git history — yours to keep | Local, under `~/.gemini/`; deleted with the project's session data |

Claude Code's rewind has three blind spots the docs spell out:

1. **Bash-only edits are invisible.** A file that only Bash commands changed is not tracked and stays as it is — once Claude edited a file with its file tools, `/rewind` does undo later Bash changes to that file, but a Bash-only file is not in any snapshot.
2. **Most subagent edits are not captured.** Only a foreground forked skill (`context: fork`, `background: false`) is restored like your own turn; any other subagent's edits to files Claude had not already edited stay.
3. **Rewound messages can come back.** The messages you rewound past stay in the session transcript, and if you exit before sending your next prompt they can reappear — run `/rewind` again, pick the prompt and choose Restore conversation, or send a prompt before exiting.

Gemini CLI's `/restore <checkpoint_file>` brings back three things at once: the files in the snapshot, the conversation, and the tool prompt that was about to run, so you can re-run it, edit it or ignore it. Do not confuse it with `/resume save <tag>`: the tagged chat checkpoints only save and resume conversation states, live under `~/.gemini/tmp/<project_hash>/`, and work only inside the same project.

```
# Claude Code — rewind from the prompt, or rewind after a /clear
/rewind          # or /undo, or Esc Esc on an empty prompt
# menu per prompt: Restore code and conversation · Restore conversation · Restore code
#                  Summarize from here · Summarize up to here · Never mind

# Codex CLI — Git is the checkpoint store
git add -A && git commit -m "checkpoint before refactor"
codex fork 4b1d... --worktree      # experiment in a managed worktree
codex review --uncommitted         # or: codex review --base main, --commit <sha>

# Gemini CLI — enable file checkpointing in ~/.gemini/settings.json
{ "general": { "checkpointing": { "enabled": true } } }
/restore
/restore 2026-12-31T10-00-00_000Z-my-file.txt-write_file
```

---

## 4. Persistent memory: instruction files, auto memory and retention sweeps

Memory in these CLIs comes in two flavours: the instruction file you write, and the notes the tool writes for itself. All three read a project instruction file at session start — `CLAUDE.md` (which can load `AGENTS.md` in place of it), `AGENTS.md`, and `GEMINI.md` respectively. Two of the three also ship an auto-memory store, with very different defaults: Claude Code's auto memory is on by default and lives beside its transcripts; Codex CLI's local memories are off by default; Gemini CLI has no equivalent auto-extract store and relies on its hierarchical instruction files.

| Layer | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Instruction file | `CLAUDE.md` (user, project, local, managed); files over 4 MiB are skipped; `AGENTS.md` can load in place of `CLAUDE.md` | `AGENTS.md`; `model_instructions_file` can override the base instructions | `GEMINI.md` loaded hierarchically: global → project root → subdirectories; `/memory show` · `refresh` · `add` |
| Auto memory | On by default in local sessions. Four note types in frontmatter: `user`, `feedback`, `project`, `reference`. Toggle with `/memory` or `autoMemoryEnabled`; `CLAUDE_CODE_DISABLE_AUTO_MEMORY=1` disables it | Off by default. `[features] memories = true` in `config.toml`; TUI `/memories` controls use and generation per chat without changing global settings | No auto-extract store documented — memory is the instruction files you maintain |
| Storage path | `~/.claude/projects/<project>/memory/` with a `MEMORY.md` index and one topic file per memory; `autoMemoryDirectory` relocates it | `$CODEX_HOME/memories_v2/` for a fresh Codex home; if `$CODEX_HOME/memories/` already exists it keeps using that; `memories.version` picks explicitly | Instruction files only; sessions and checkpoints under `~/.gemini/tmp/<project_hash>/` and `~/.gemini/history/` |
| Cap at load | First 200 lines or 25KB of `MEMORY.md`, whichever comes first; the rest stays in topic files | Skips active or short-lived sessions, and skips a background pass when remaining rate-limit percentage is below `memories.min_rate_limit_remaining_percent` | `model.maxSessionTurns` default `-1`; session retention handles cleanup, not memory size |
| Retention sweep | `cleanupPeriodDays` default 30 days — but the memory directory is excluded and stays until you or Claude edits or deletes it | `codex archive` / `unarchive` hide or restore; `codex delete <SESSION_UUID> --force` removes a session | Session auto-cleanup on by default: `maxAge` `"30d"`, `minRetention` `"1d"`, `maxCount` unlimited |
| Privacy | Transcripts and application data are plaintext: anything that passes through a tool — file contents, command output, pasted text — is written to disk | Secrets are redacted from generated memory fields; `memories.disable_on_external_context` keeps chats that used MCP, web search or tool search out of memory generation | Local JSON and shadow Git repositories under `~/.gemini/` |

Two settings in Codex CLI decide whether memory is even possible: `memories.generate_memories` (whether new chats can become memory-generation input) and `memories.use_memories` (whether existing memories are injected into future sessions). Even with both on, generation runs in the background after a chat has been idle, not at the end of every chat.

And none of these stores is a rule store: Claude's own docs say `CLAUDE.md` files and auto memory are context, not enforced configuration, and Codex's memories page says to keep required team guidance in `AGENTS.md` or checked-in documentation and treat memories as a helpful recall layer. If a rule must always apply, write it in the instruction file; if it must be enforced, enforce it with hooks or permissions.

```
# Claude Code — auto memory layout (one topic file per memory)
~/.claude/projects/<project>/memory/
├── MEMORY.md            # index, one line per memory, loaded at session start
├── user_role.md         # type: user
├── feedback_testing.md  # type: feedback
└── project_deadlines.md # type: project

# Codex CLI — ~/.codex/config.toml local memories (off by default)
[features]
memories = true

[memories]
generate_memories = true
use_memories = true
disable_on_external_context = true     # keep MCP / web-search chats out
min_rate_limit_remaining_percent = 20
# extract_model = "..."                # per-chat extraction model
# consolidation_model = "..."          # global consolidation model
```

---

## Five silent traps

Every item below fails without an error you would notice in the transcript: the session silently forks into one file, the rule disappears after a summary, or the undo button turns out not to cover the file you need.

| # | Trap | Why it bites | Fix |
| --- | --- | --- | --- |
| 1 | Claude Code: resuming one session twice at once | Two terminals or two `claude -p` runs resumed on the same session both write one transcript, and messages from one can be missing later | Add `--fork-session` to each command, or use `/branch` inside the session |
| 2 | Claude Code: rewind blind spots | Files only Bash changed are not tracked; most background subagent edits are not restored; exiting before your next prompt can bring rewound messages back | Commit or branch in Git before destructive work, and send one prompt before exiting after a rewind |
| 3 | Codex CLI: `--worktree` limits | `codex fork <ID> --worktree` needs an explicit session ID and local execution; it does not work with `--last` or the picker, and `codex resume` refuses `--worktree` outright | Pass the session ID, or start a fresh session with `--worktree` and point it at the task |
| 4 | Gemini CLI: checkpointing is off and the old flag is gone | `--checkpointing` was removed in v0.11.0, so the flag fails and nothing is snapshotted until you edit `settings.json`; `/resume save <tag>` chat checkpoints are separate from `/restore` file checkpoints | Set `general.checkpointing.enabled = true` (restart required), verify with `/restore`, and use `/resume save` only for conversation branch points |
| 5 | Memories are not a rule store, and the caps are real | Codex local memories are off by default and skip short, active, low-quota or external-context chats; Claude auto memory loads only the first 200 lines or 25KB of `MEMORY.md`, and its transcripts are plaintext on disk | Keep required rules in root `CLAUDE.md` / `AGENTS.md` / `GEMINI.md`, keep `MEMORY.md` as a one-line-per-entry index, and never paste secrets into memory or transcripts |

Trap 2 has a second half worth repeating: a file that Claude edited with its file tools and then changed again through Bash *is* restored to the checkpoint, but a file that only Bash ever touched is not in the snapshot at all. When a long session has run shells that write files behind the agent's back, a Git commit is the only undo that covers them.

---

## 7-step checklist before your next long session

1. **Name the session before you need it.** In Claude Code use `claude -n auth-refactor` or `/rename`; in Codex CLI `/rename`; in Gemini CLI sessions are indexed per project, and a tagged `/resume save <tag>` marks a decision point.
2. **Put durable rules in the root instruction file, not in chat.** Root `CLAUDE.md` or unscoped `.claude/rules/`, `AGENTS.md` for Codex, `GEMINI.md` for Gemini — anything with `paths:` frontmatter or in a subdirectory reloads only on demand after compaction.
3. **Keep `MEMORY.md` small and the memory directory out of reach of the cleanup sweep.** One line per entry in the index and detail in topic files; remember `cleanupPeriodDays` deletes transcripts after 30 days but excludes the memory directory.
4. **Turn on what is off before you rely on it.** Gemini CLI file checkpointing in `settings.json` (`general.checkpointing.enabled = true`, restart), Codex local memories via `[features] memories = true` only if you actually want them — Claude Code auto memory is already on.
5. **Decide the rollback plan up front.** Commit or branch in Git before a multi-file refactor; treat Claude Code's `/rewind` as a per-file safety net that skips Bash-only and most subagent edits; use `codex fork <ID> --worktree` when you want the experiment itself isolated.
6. **Steer compaction instead of letting it guess.** Run `/compact focus on ...` (Claude), set `compact_prompt` (Codex), tune `model.compressionThreshold` or run `/compress` (Gemini), and add a `SessionStart` hook with matcher `compact` (Claude) or a `PreCompress` hook (Gemini) to log or re-inject state.
7. **Resume and fork correctly, then verify.** One writer per Claude session — `--fork-session` for the second; set `tui.resume_cwd` in Codex to stop the directory prompt; after a resume, run `/context` (Claude) and `/status` (Codex) to confirm what actually loaded.

---

## Official sources

- [Claude Code Docs — Manage sessions](https://code.claude.com/docs/en/sessions)
- [Claude Code Docs — Checkpointing](https://code.claude.com/docs/en/checkpointing)
- [Claude Code Docs — Explore the context window](https://code.claude.com/docs/en/context-window)
- [Claude Code Docs — How Claude remembers your project](https://code.claude.com/docs/en/memory)
- [Claude Code Docs — Explore the .claude directory](https://code.claude.com/docs/en/claude-directory)
- [Claude Code Docs — Commands](https://code.claude.com/docs/en/commands)
- [Claude Code Docs — CLI reference](https://code.claude.com/docs/en/cli-reference)
- [OpenAI — Codex developer commands](https://learn.chatgpt.com/docs/developer-commands)
- [OpenAI — Codex command line options](https://learn.chatgpt.com/docs/cli/reference)
- [OpenAI — Codex slash commands](https://learn.chatgpt.com/docs/cli/slash-commands)
- [OpenAI — Codex Memories](https://learn.chatgpt.com/docs/customization/memories)
- [OpenAI — Codex configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference)
- [OpenAI — Codex sample configuration](https://learn.chatgpt.com/docs/config-file/config-sample)
- [Gemini CLI Docs — Session management](https://geminicli.com/docs/cli/session-management/)
- [Gemini CLI Docs — Checkpointing](https://geminicli.com/docs/cli/checkpointing/)
- [Gemini CLI Docs — CLI commands](https://geminicli.com/docs/reference/commands/)
- [Gemini CLI Docs — Configuration](https://geminicli.com/docs/reference/configuration/)
- [Gemini CLI Docs — Settings](https://geminicli.com/docs/cli/settings/)
- [Gemini CLI Docs — Hooks reference](https://geminicli.com/docs/hooks/reference/)

Full write-up with the same tables and the FAQ: [Sessions, Compaction, Checkpoints & Memory Across Claude Code, OpenAI Codex CLI & Gemini CLI (2026–2027)](https://techpulsedaily92.blogspot.com/2027/01/sessions-compaction-checkpoints-memory.html)

## Free tools and the starter kit

- **[AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html)** — what Claude Code, Codex, Gemini CLI, Antigravity CLI, Cursor and GitHub Copilot cost per month.
- **[AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html)** — a starter `CLAUDE.md` / `AGENTS.md` generated in the browser.
- **[2026 AI Coding Rules Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart)** — the three rule templates plus a PDF walkthrough, $0+.
- **[2026 AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30)** — includes a pre-PR review skill, hooks and path-scoped rules. **`LAUNCH30` is applied automatically at checkout — $8.40 instead of $12.**
