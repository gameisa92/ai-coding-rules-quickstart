# AI Coding Rules Quickstart (2026)

Free starter templates for the instruction files that AI coding agents read before they write a line: **CLAUDE.md**, **AGENTS.md**, and **`copilot-instructions.md`**. Copy one into a repository, replace the `{{PLACEHOLDER}}` values, and delete what does not apply.

Written and maintained by [TechPulse Daily](https://techpulsedaily92.blogspot.com) — daily coverage of coding agents, their pricing and the workflows around them.

## What is inside

| File | Read by | Use it when |
| --- | --- | --- |
| [`CLAUDE.md`](CLAUDE.md) | Claude Code (also `./.claude/CLAUDE.md`) | You want build commands, architecture and boundaries loaded into every Claude Code session |
| [`AGENTS.md`](AGENTS.md) | Codex, Cursor, Gemini CLI, Copilot coding agent, Amp, Windsurf, Aider, opencode, Zed | One file for a team that runs several agents |
| [`.github/copilot-instructions.md`](.github/copilot-instructions.md) | GitHub Copilot chat, coding agent, code review, CLI | You work mostly in GitHub Copilot |

Claude Code reads `AGENTS.md` in place of `CLAUDE.md` when a repository has no `CLAUDE.md`, so a team can keep one `AGENTS.md` at the root and add a thin `CLAUDE.md` only for Claude-specific hooks and subagent notes.

## Three rules that matter more than the template

1. **Stay under 200 lines.** Longer files cost context on every request and are followed less reliably. Move path-specific rules into `.claude/rules/` or a nested `AGENTS.md`.
2. **Write only what the agent cannot read from the code.** A build command, a path, a limit, or a named invariant — not an architecture essay.
3. **Make every line checkable.** "Never rename this event" is a warning; "keep the existing name or add a backward-compatible alias" is something an agent can act on.

## Free tools that go with these templates

- **[AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html)** — answer a few questions in the browser and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- **[AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html)** — what Claude Code, Codex, Antigravity CLI, Cursor and GitHub Copilot actually cost per month.
- **[Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart)** — the same three templates plus a PDF walkthrough, $0+.

## Going further

The **[Full 15-Template AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30)** adds the pieces these three files deliberately leave out: hooks, path-scoped rules, a pre-PR review skill, five task prompts (bug triage, code review, PR description, refactor plan, test writer), Cursor rules, path-specific Copilot instructions and a hardened `settings.json`. $12 list, **30% off with `LAUNCH30`** at checkout.

## Guides on the blog

- [How to Write Effective CLAUDE.md and AGENTS.md Files for AI Coding Agents (2026 Guide)](https://techpulsedaily92.blogspot.com/2026/12/how-to-write-effective-claudemd-and.html)
- [Claude Code vs OpenAI Codex CLI vs Google Antigravity CLI (2026)](https://techpulsedaily92.blogspot.com/2026/12/claude-code-vs-openai-codex-cli-vs.html)
- [Claude Code vs Cursor vs GitHub Copilot: what the plans actually cost](https://techpulsedaily92.blogspot.com/2026/12/claude-code-vs-cursor-vs-github-copilot.html)

## License

MIT. Copy, edit, ship.
