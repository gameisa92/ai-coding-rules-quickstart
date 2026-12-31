# Skills & Custom Subagents Matrix: Claude Code vs OpenAI Codex CLI vs Gemini CLI (2026)

A **skill** is a folder with a `SKILL.md` that the model loads on demand into the main conversation; a **subagent** is a separate agent with its own context window, tools and model that takes a task and returns a summary. **Claude Code**, **OpenAI Codex CLI** and **Google Gemini CLI** all ship both in 2026 and all three build on the same open Agent Skills standard — but the folders, file formats, frontmatter keys and the ways a skill silently fails to load differ enough that a skill copied from one repository often does nothing in another. This page lines the three up on one screen: where skills and custom subagents live, the frontmatter each CLI reads, how invocation is triggered, custom slash commands, the 5 silent traps and a 7-step checklist.

Everything below comes from the first-party documentation, checked on **December 30, 2026**: Claude Code's [Extend Claude with skills](https://code.claude.com/docs/en/skills) and [Subagents](https://code.claude.com/docs/en/sub-agents) pages, OpenAI's Codex [Build skills](https://learn.chatgpt.com/docs/build-skills) and [Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents) pages, and Gemini CLI's [Agent Skills](https://geminicli.com/docs/cli/skills.md), [Get started with Agent Skills](https://geminicli.com/docs/cli/tutorials/skills-getting-started/), [Subagents](https://geminicli.com/docs/core/subagents/) and [Custom commands](https://geminicli.com/docs/cli/custom-commands/) pages. Every path, field name and default below comes from those pages.

**TL;DR:** keep shared skills in `.agents/skills/<name>/SKILL.md` — Codex CLI and Gemini CLI both read it natively (Gemini gives `.agents/skills/` precedence over `.gemini/skills/` within a tier) and Claude Code reads a symlinked `<name>` folder under `.claude/skills/`. Custom subagents are the layer you cannot share: Claude Code uses Markdown in `.claude/agents/*.md`, Codex CLI uses TOML in `.codex/agents/*.toml` and Gemini CLI uses Markdown in `.gemini/agents/*.md`. Codex 0.176.0+ hides skill descriptions from the model's initial list, Gemini silently skips a `SKILL.md` that does not start with `---` on line 1, and Claude's `context: fork` is not a fork of your conversation. Five silent traps close out the guide.

## At a glance: skills vs subagents, and where each CLI keeps them

All three CLIs describe both features as ways to protect the main context, but they move in opposite directions: a skill is a procedure the main agent **pulls** into its own context when the task matches the description; a subagent is a separate context window the main agent **pushes** work into — it starts fresh, works with its own system prompt, tools and model, and returns only a summary. The docs of all three say the same thing in different words: a subagent does not see the conversation that spawned it.

| Question | Skill | Subagent |
| --- | --- | --- |
| Where it runs | Main conversation context: the CLI loads the `SKILL.md` body into the session when the skill is used | Separate context window with its own system prompt and tool set |
| What triggers it | Name and description in the startup list, or an explicit `/skill-name` or `$skill-name` | A task the main agent delegates, a typed tool call, an @-mention, or `@name` in Gemini CLI |
| Token cost | Only metadata at startup; the body loads when used | Each child runs its own model and tool calls |
| Claude's cross-over | `context: fork` runs the skill inside a subagent | `skills:` frontmatter preloads skill content, up to 32 names |

Claude Code is the only one of the three that documents both directions explicitly: a skill can set `context: fork` to run inside a subagent, and a subagent can list `skills` to preload skill content at startup. The docs call the two inverses — with `context: fork` you write the task in the skill and pick the agent type; with `skills` the subagent keeps its own system prompt and the skill is reference material. In both cases the subagent starts without your conversation history.

| Scope | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Project skill | `.claude/skills/<n>/SKILL.md`, also nested `<subdir>/.claude/skills/` | `.agents/skills/<n>/SKILL.md` | `.agents/skills/` or `.gemini/skills/` (`.agents/` wins in a tier) |
| User skill | `~/.claude/skills/<n>/SKILL.md` | `$HOME/.agents/skills/<n>/SKILL.md` | `~/.agents/skills/` or `~/.gemini/skills/` |
| System / org | Managed settings dir, plugins, claude.ai sync | `/etc/codex/skills`, bundled skills | Built-in skills, installed extensions |
| Extras | `--add-dir` directories, plugin `skills/` | Plugins, `$skill-installer` | `/skills link`, `gemini skills install` |
| Discovery depth | Parent dirs up to repo root; nested skills load when Claude first touches a file there | Every dir from CWD up to the repo root | Skills dir root or one folder deep; deeper is not discovered |

| Rule | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Same name | Enterprise over personal over project; a skill beats a `.claude/commands/` file | Not merged; both can appear in the picker | Higher tier wins; `.agents/` beats `.gemini/` in a tier |
| Symlinks | A skill folder may be a symlink to a directory elsewhere | Symlinked skill folders are followed to the target | `/skills link` or `gemini skills link <path>` |
| Trust gate | No per-skill gate; workspace trust only for a skill folder loaded as a plugin | None documented for skills | Workspace skills load only after `/trust`; user skills unaffected |
| Turn off | `disable-model-invocation: true`, `disableBundledSkills`, `skillOverrides` | `[[skills.config]] enabled=false`, `[skills.bundled] enabled=false` | `/skills disable <name>` (default user scope) |
| Live reload | Picked up in-session; otherwise `/reload-skills` | Detected automatically; restart if not | `/skills reload` (or `/skills refresh`) |

The frontmatter each CLI reads is the shortest version of the whole comparison:

| Frontmatter | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| `name` | Optional, defaults to the folder; sets the `/command` | Required | Required; the folder name is not the identity |
| `description` | Recommended; with `when_to_use` cut at 1,536 chars | Required; hidden from the initial list in v0.176.0+ | Required; injected into the system prompt at start |
| `allowed-tools` | Pre-approves tools while the skill runs | Not a skill field; use `agents/openai.yaml` | Not documented; UI consent prompt plus folder access |
| Invocation switch | `disable-model-invocation: true`, `user-invocable: false` | `allow_implicit_invocation: false` in `agents/openai.yaml` | `/skills disable <name>` |
| Bad keys | Unknown field ignored; invalid YAML loads with no fields | Only `name` and `description` required | Missing `name:` or `description:` skips the file silently |

---

## One shared folder: `.agents/skills/` plus a Claude Code symlink

Codex CLI and Gemini CLI both treat `.agents/skills/<name>/SKILL.md` as a first-class location, which makes it the one folder to keep in a repository and share with a team. Gemini CLI keeps `.gemini/skills/` and `~/.gemini/skills/` as aliases and gives the `.agents/` alias higher precedence within the same tier; Codex CLI scans `.agents/skills` in the current directory and every parent up to the repository root, plus `$HOME/.agents/skills`. Claude Code's documented locations are its own `.claude/skills/` folders, so the shared folder needs a symlink there — Claude Code allows a `<skill-name>` entry to be a symlink to a directory elsewhere and loads the skill once.

```
# .agents/skills/release-notes/SKILL.md — one source for Codex CLI + Gemini CLI
---
name: write-release-notes
description: Draft release notes from git history. Use when the user asks for a changelog or release notes; skip for unreleased branches.
---
1. Run `git log $(git describe --tags --abbrev=0)..HEAD --oneline`.
2. Group commits into Features, Fixes and Internal changes.
3. Write one line per user-visible change and drop merge commits.
```

```
# Share the same folder with Claude Code through a directory symlink
mkdir -p .claude/skills
ln -s ../../.agents/skills/release-notes .claude/skills/release-notes
```

---

## 1. Claude Code skills: `!` injection, `context: fork` and `skills:` preload

Claude Code merged custom commands into skills: a `.claude/commands/*.md` file still works with the same frontmatter except `name` and `paths`, but the skill folder is the recommended format because it can hold supporting files and scripts. Only `description` is recommended — every frontmatter field is optional. `SKILL.md` is read as frontmatter only when the opening `---` is the file's first line; otherwise Claude Code treats the whole file, markers included, as instructions. A skill whose folder name clashes gets a directory-qualified command such as `/apps/web:deploy`, and a project-root skill and a nested one both stay available.

Two frontmatter features matter for portability:

- **`!` backtick syntax** runs a shell command before the skill content reaches the model and replaces the line with the output — the inline form only when `!` starts a line or follows whitespace, or a fenced block opened with three backticks and `!` for several commands. Output is inserted as plain text and not rescanned; a failed command aborts the whole skill invocation (exit 1 from search and comparison commands is tolerated), and a command your permission rules deny aborts it too. `disableSkillShellExecution: true` replaces every command with a placeholder. `PreToolUse` hooks do not fire for these commands; `PreSkillShellCommand` does.
- **`context: fork`** starts a fresh subagent of the type named in `agent` (Explore, Plan, general-purpose or any custom `.claude/agents/` agent; default general-purpose) and hands it the skill content as its prompt. Despite the name, it is not a fork of the current conversation: the subagent never sees what you have discussed, and Explore and Plan also start without CLAUDE.md and the git status snapshot. It runs in the background by default (`background: false` waits), and a skill made of guidelines with no task returns nothing useful. When a task depends on the conversation, use a real fork (`/subtask`) instead.

The reverse direction is the subagent's `skills` field, which injects full skill content at startup for up to the first 32 distinct names and cannot preload a skill marked `disable-model-invocation: true`. Skills synced from a claude.ai account and skills served by MCP servers have stricter rules and ignore some frontmatter fields.

---

## 2. Codex CLI skills: `/skills`, `$skill-name` and the 0.176 description change

Codex CLI reads skills from `$CWD/.agents/skills`, `$CWD/../.agents/skills` inside a Git repository, `$REPO_ROOT/.agents/skills`, `$HOME/.agents/skills`, `/etc/codex/skills` and the bundled system skills `skill-creator` and `skill-installer`. In a repository it scans `.agents/skills` in every directory from the current working directory up to the repository root, follows symlinked skill folders, and if two skills share a `name` it does not merge them — both can appear in the selector. Invoke a skill explicitly with `/skills` or by typing `$` in the CLI and IDE extension (`@` in the ChatGPT app); implicit invocation works by default when the skill's `name` matches the task.

Version 0.176.0 changed that trigger surface: the initial skill list now carries only each skill's name and location, not its description, to keep the initial prompt short and stop unrelated descriptions from triggering a skill. The docs' advice is to name a skill after the task (`write-release-notes`, not `release`) or to mention it explicitly. To bring descriptions back, set `omit_skill_descriptions = false` under `[features]` in `~/.codex/config.toml` and restart Codex.

The same list shares a context budget: up to 2% of the model's context window for all names and locations combined (8,000 characters when the window size is unknown), raised with `skills.max_context_tokens` up to 10,000 tokens. Past the limit Codex shortens descriptions first, then omits skills and warns; the `SKILL.md` body read after selection is not counted.

Disable a skill without deleting it through `[[skills.config]]` in `~/.codex/config.toml`, with either a `path` to one `SKILL.md` or a `name`, plus `enabled = false` — when several entries match, the last one wins. `[skills.bundled] enabled = false` turns off the bundled system skills for a project. Optional `agents/openai.yaml` adds UI metadata and a `policy.allow_implicit_invocation: false` switch that keeps the skill available to `$skill-name` while stopping automatic selection.

---

## 3. Gemini CLI skills: tiers, `activate_skill` consent and the trust gate

Gemini CLI discovers skills in four tiers, lowest to highest precedence: built-in skills, skills from installed extensions, user skills (`~/.gemini/skills/` or the `~/.agents/skills/` alias) and workspace skills (`.gemini/skills/` or the `.agents/skills/` alias). Within a tier the `.agents/skills/` alias takes precedence. At session start the name and description of every enabled skill go into the system prompt; when the model matches a task it calls the `activate_skill` tool, and you see a consent prompt naming the skill, its purpose and the directory it will gain access to. After approval the `SKILL.md` body and folder structure enter the conversation and the skill's directory is added to the agent's allowed file paths.

Manage skills with `/skills list [all] [nodesc]`, `/skills link [--scope user|workspace]`, `/skills disable <name>` or `/skills enable <name>` (default user scope; add `--scope workspace`) and `/skills reload` or `/skills refresh` — or from the terminal with `gemini skills list --all`, `gemini skills install <url> --consent` and `gemini skills uninstall <name> --scope workspace`.

The tutorial's checklist for a skill that does not show up is the strictest of the three CLIs. `SKILL.md` must sit at the root of the skills directory or exactly one folder deep — anything deeper is not discovered. The filename is exactly `SKILL.md` on a case-sensitive filesystem. The frontmatter must include both `name:` and `description:` and must be the first thing in the file, because a single blank line, comment or H1 title before the opening `---` gets the file silently skipped. The skill name comes from `name:`, not the folder, and the characters `: \ / < > * ? " |` in it are replaced with `-`. Workspace skills load only when the folder is trusted — run `/trust` and restart — while user skills are unaffected.

A 2026 note: the Gemini CLI documentation carries a banner saying that for unpaid-tier and Google One users Gemini CLI was replaced by Antigravity CLI on June 18, 2026, and that Gemini CLI has not been optimized for Gemini 4 Neon. The skills and subagents pages are still published (last updated April 30 and June 8, 2026), and the mechanics above are what those pages specify.

---

## Custom slash commands: three ways to save a prompt

Before skills, each CLI saved a reusable prompt as a command file. Claude Code merged that format into skills, Codex CLI routes reusable prompts through skills, and Gemini CLI still keeps a separate TOML command format with namespacing, argument injection and shell or file injection.

| Feature | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| File format | `.claude/commands/*.md`, legacy but still loaded; same frontmatter as skills minus `name`, `paths` | No separate command file in the docs; the skill is the reusable prompt | `.gemini/commands/**/*.toml`: required `prompt`, optional `description` |
| Locations | Project `.claude/commands/` (plugin and added dirs too) | `/skills` picker, or `$skill-name` in your message | User `~/.gemini/commands/`, project `.gemini/commands/`; project wins |
| Name and namespacing | File name; subfolders become `:`, e.g. `/frontend:component` | Skill name, e.g. `$write-release-notes` | Path relative to commands dir; subfolders become `:`, e.g. `/git:commit` |
| Arguments | `$ARGUMENTS`, `$ARGUMENTS[0]`, `$0`, or named `$name` | Written in the message that mentions the skill | `{{args}}` raw; shell-escaped inside `!{...}`; with no placeholder the typed command is appended |

| Injection | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Shell | `` !`cmd` `` and fenced `!` blocks, run before the skill loads | Not documented for skills | `!{cmd}` runs after a confirmation prompt; errors are injected with a status line |
| Files | `@` file references are read by Claude as normal | Not documented for skills | `@{path}` inlines a file, a recursive folder listing, or a multimodal file |
| Order | Substitution runs once over the original file; output is not rescanned | — | `@{...}` first, then `!{...}`, then `{{args}}` |
| Reload | Live change detection; `/reload-skills` | Automatic; restart if the change is not picked up | `/commands reload`, `/commands list` |

A one-file Gemini command is a TOML `prompt` that mixes all three:

```toml
prompt = """Review {{args}}. Diff: !{git diff --staged}. Rules: @{docs/review.md}"""
```

Saved as `.gemini/commands/review.toml` and invoked as `/review src/api.py`. The CLI shows the resolved shell command for confirmation before it runs, so a command file cannot silently execute anything.

---

## Custom subagents: `.claude/agents/*.md`, `.codex/agents/*.toml`, `.gemini/agents/*.md`

This is the layer that does not port. All three CLIs take a file per agent, but the formats, required fields and what an agent file may change all differ: Claude Code uses YAML frontmatter plus a Markdown system prompt, Codex CLI uses a TOML file, and Gemini CLI uses YAML frontmatter plus Markdown.

| Item | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Project file | `.claude/agents/*.md`, scanned recursively up to the repo root | `.codex/agents/*.toml`, one agent per file | `.gemini/agents/*.md` |
| User file | `~/.claude/agents/*.md` | `~/.codex/agents/*.toml` | `~/.gemini/agents/*.md` |
| Precedence | Managed settings, then `--agents` flag, then project, then user, then plugin | Project and user files; `[agents]` in `config.toml` sets defaults | Project and user files; `agents.overrides` in `settings.json` |

| Format | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| File body | YAML frontmatter; Markdown body is the system prompt | TOML keys; `developer_instructions` is the instructions | YAML frontmatter; Markdown body is the system prompt |
| Required | `name`, `description` | `name`, `description`, `developer_instructions` | `name`, `description` |
| Identity | `name`, up to 256 chars, no `:`; filename does not matter | `name` field is the source of truth; a built-in name like `explorer` is overridden | `name` slug: lowercase letters, digits, `-`, `_` |

| Capability | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Tools | `tools` allowlist and `disallowedTools` (applied first); `mcp__server__*` entries | `features.shell_tool`, `apps`, `plugins`, `memories`, `request_permissions_tool` = false to reduce | `tools` list with wildcards `*`, `mcp_*`, `mcp_server_*`; omitted inherits all parent tools |
| Model | `model` alias, ID or `inherit`; per-call, then file, then `CLAUDE_CODE_SUBAGENT_MODEL`, then parent | `model`, `model_reasoning_effort`, `model_reasoning_summary`, `model_verbosity` | `model` (default inherit), `temperature` (default 1) |
| Limits | `maxTurns`, `autoCompactWindow`, `effort`, `permissionMode`, `memory`, `isolation: worktree` | Parent turn's sandbox and approvals; `[agents] max_concurrent_threads_per_session` | `max_turns` (default 30), `timeout_mins` (default 10) |

| Capability | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Skills | `skills` preloads full content, up to 32 names; other skills via the Skill tool | Inherited from the parent; disable with `skills.config` or `skills.bundled.enabled = false` | No preload field documented; tool wildcards rule |
| Recursion | On by default up to 3 layers below main; `CLAUDE_CODE_MAX_SUBAGENT_SPAWN_DEPTH` | Orchestrated by Codex; `/subagents` inspects threads | Blocked: a subagent can never call another subagent, even with `tools: ["*"]` |
| MCP | `mcpServers` adds inline servers or names existing ones; inline servers in a project agent need folder trust | `mcp_servers` in an agent file is ignored; configure it in the parent session | Inline `mcpServers` in the frontmatter, isolated to that agent |

Two of those cells are the ones people trip over. A Codex custom agent file looks like it should carry its own sandbox and MCP servers, but the docs say `sandbox_mode`, `approval_policy`, `model_provider` and `mcp_servers` in a custom agent file do not override the parent configuration — put them in the parent session and let the file change the model, the instructions and which capabilities stay enabled. And in Gemini CLI a subagent is a tool with the same name as the agent that runs in its own context loop; the docs are explicit that subagents cannot call other subagents, and a `*` tool wildcard does not change that.

Three copy-ready agent files, one per CLI, doing the same read-only reviewer job:

```markdown
# .claude/agents/code-reviewer.md  (Claude Code: YAML frontmatter + Markdown)
---
name: code-reviewer
description: Reviews the current diff for correctness, security and missing tests. Use proactively after edits.
tools: Read, Grep, Glob, Bash
disallowedTools: Write, Edit
model: sonnet
skills:
  - api-conventions
maxTurns: 20
---
You review code like an owner. Lead with concrete findings and file:line references,
do not edit files, and finish with a 5-bullet summary for the main agent.
```

```toml
# .codex/agents/reviewer.toml  (Codex CLI: TOML, one agent per file)
name = "reviewer"
description = "PR reviewer focused on correctness, security and missing tests."
model = "gpt-6.2-sol"
model_reasoning_effort = "medium"
features.shell_tool = false
developer_instructions = """
Review code like an owner. Do not edit files.
Prioritize correctness, security, behavior regressions and missing test coverage.
Lead with concrete findings and include reproduction steps when possible.
"""
```

```markdown
# .gemini/agents/security-auditor.md  (Gemini CLI: YAML frontmatter + Markdown)
---
name: security-auditor
description: Finds security vulnerabilities in code and reports fixes without editing.
kind: local
tools:
  - read_file
  - grep_search
  - mcp_*
model: gemini-3-flash-preview
temperature: 0.2
max_turns: 10
timeout_mins: 5
mcpServers:
  my-custom-server:
    command: 'node'
    args: ['tools/mcp-server.js']
---
You are a ruthless security auditor. Report SQL injection, XSS and hardcoded
secrets with file and line, propose a fix, and leave the edit to the main agent.
```

Claude Code adds a few details worth knowing before writing one: unknown frontmatter keys are ignored without an error (from v2.1.296 `claude --debug` logs `does not recognize or apply`), a file with no `name` or with an opening `---` that is not the first line is treated as documentation and skipped, and a `name` longer than 256 characters or containing `:` skips the file. Codex subagents inherit the parent's permissions, provider and MCP servers, and in a non-interactive run an approval request that cannot be surfaced fails the action and returns the error to the parent. Gemini CLI subagents can be disabled altogether with `"experimental": {"enableAgents": false}`, and every subagent can be restricted by name in the policy engine with `subagent = "pr-creator"` on a rule.

---

## Five silent traps

Every item below fails without an error you would notice in the transcript: the skill simply does not load, stops triggering, or the setting you wrote is ignored.

| # | Trap | Why it is silent | Fix |
| --- | --- | --- | --- |
| 1 | Codex 0.176.0+ hides descriptions | The initial list sends only name and location, so a skill named for its output (`release`) never matches a task described in its description | Verb-noun name (`write-release-notes`), explicit `$skill-name`, or `omit_skill_descriptions = false` under `[features]` |
| 2 | Gemini skips SKILL.md on a line-1 error | A blank line, comment or title before `---`, a missing `name:` or `description:`, a lowercase `skill.md`, a folder two levels deep or an untrusted workspace: the file is silently skipped | Line 1 is `---`, exact filename `SKILL.md`, one folder deep, `/trust` and restart |
| 3 | Claude `context: fork` is not a chat fork | The forked skill gets a fresh subagent with zero conversation history; Explore and Plan also skip CLAUDE.md and git status | Put every fact inside `SKILL.md`, or fork the conversation with `/subtask` instead |
| 4 | Codex agent TOML ignores sandbox and MCP keys | `sandbox_mode`, `approval_policy`, `model_provider`, `mcp_servers` do not override the parent session | Set them in the parent session; restrict the agent with `features.* = false` |
| 5 | Gemini blocks recursion, Codex duplicates stay unmerged | Gemini subagents never see other agents even with `tools: ["*"]`; two Codex skills with the same `name` both appear in the picker | Keep Gemini delegation flat (one level); give repo and user Codex skills distinct names |

Trap 1 has a second half that is easy to miss: the same initial list is capped at 2% of the model's context window (8,000 characters when the window is unknown, `skills.max_context_tokens` up to 10,000 tokens). When the list overflows, Codex shortens descriptions first and only then drops skills with a warning, so a large skill library can make your own skill disappear without any change to the skill itself.

Trap 3 is the difference between two features with confusingly similar names: `context: fork` in a skill and a conversation fork (`/subtask`) that inherits the whole history. A forked skill is a fresh subagent that receives the skill text as its prompt; a fork of the conversation keeps the system prompt, tools and every message. The docs note one more consequence: a backgrounded forked skill edits files outside your session's checkpoints.

---

## 7-step checklist for shared skills and subagents

1. **Keep one skill folder in `.agents/skills/<name>/SKILL.md`** — Codex CLI and Gemini CLI read it natively; symlink it into `.claude/skills/<name>` for Claude Code.
2. **Line 1 is `---`, filename `SKILL.md`, and `name:` plus `description:` present** — Gemini CLI skips the file silently otherwise.
3. **Name the skill after the task** (`write-release-notes`): Codex CLI 0.176.0+ no longer shows descriptions in its initial list.
4. **Decide invocation** — `/skill-name` or `$skill-name` for manual use; `disable-model-invocation: true` (Claude) or `allow_implicit_invocation: false` (Codex) to stop auto-triggering.
5. **Put tasks in the skill, reference material in a subagent's `skills:` list** — use `context: fork` only when the skill text stands alone.
6. **Set sandbox, approvals and MCP in the parent session for Codex CLI** — restrict agents with `features.* = false`, not permission keys.
7. **Verify with each loader** — `/skills` in Claude Code and Codex CLI, `/skills list` in Gemini CLI, then the debug log for ignored keys.

---

## Official sources

- [Claude Code Docs — Extend Claude with skills](https://code.claude.com/docs/en/skills)
- [Claude Code Docs — Subagents](https://code.claude.com/docs/en/sub-agents)
- [OpenAI — Codex Build skills](https://learn.chatgpt.com/docs/build-skills)
- [OpenAI — Codex Subagents](https://learn.chatgpt.com/docs/agent-configuration/subagents)
- [Gemini CLI Docs — Agent Skills](https://geminicli.com/docs/cli/skills.md)
- [Gemini CLI Docs — Get started with Agent Skills](https://geminicli.com/docs/cli/tutorials/skills-getting-started/)
- [Gemini CLI Docs — Subagents](https://geminicli.com/docs/core/subagents/)
- [Gemini CLI Docs — Custom commands](https://geminicli.com/docs/cli/custom-commands/)

Full write-up with the same tables and the FAQ: [Skills & Custom Subagents Across Claude Code, OpenAI Codex CLI & Gemini CLI (2026): Paths, Frontmatter, Triggers & 5 Silent Traps](https://techpulsedaily92.blogspot.com/2026/12/skills-custom-subagents-across-claude.html)

## Free tools and the starter kit

- **[AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html)** — what Claude Code, Codex, Gemini CLI, Antigravity CLI, Cursor and GitHub Copilot cost per month.
- **[AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html)** — a starter `CLAUDE.md` / `AGENTS.md` generated in the browser.
- **[2026 AI Coding Rules Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart)** — the three rule templates plus a PDF walkthrough, $0+.
- **[2026 AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30)** — includes a pre-PR review skill, hooks and path-scoped rules. **`LAUNCH30` is applied automatically at checkout — $8.40 instead of $12.**
