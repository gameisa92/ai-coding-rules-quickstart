<!--
  AGENTS.md — one instruction file, read by several agents

  Who reads it:
    - GitHub Copilot: the nearest AGENTS.md in the directory tree wins. A single
      CLAUDE.md or GEMINI.md at the repo root also works.
    - Grok Build (formerly Cursor): picked up from the project root.
    - Claude Code: used in place of CLAUDE.md when the repo has no CLAUDE.md.

  Strategy: put everything portable here — commands, architecture, conventions,
  boundaries. Put tool-specific extras (hooks, path-scoped rules, skills) in
  each tool's own folder, and keep them thin. One source of truth beats three
  files that disagree.
-->

# {{PROJECT_NAME}} — agent instructions

{{ONE_SENTENCE_ABOUT_THE_PRODUCT}}.

Stack: {{LANGUAGE_AND_VERSION}}, {{FRAMEWORK}}, {{DATABASE}}, tests with {{TEST_RUNNER}}.
Package manager: {{PACKAGE_MANAGER}}. CI: {{CI_SYSTEM}}.

## Setup

```bash
{{INSTALL_COMMAND}}      # install dependencies
{{ENV_COMMAND}}          # copy .env.example → .env, then fill in local values
{{MIGRATE_COMMAND}}      # apply database migrations
{{DEV_COMMAND}}          # run the app locally
```

## Checks (run before finishing any task)

```bash
{{TYPECHECK_COMMAND}}
{{LINT_COMMAND}}
{{TEST_COMMAND}}
```

A task is not done until all three pass. If something fails for reasons
unrelated to the change, report it — do not weaken the check.

## Where things live

| Path | What it holds |
| --- | --- |
| `{{SRC_DIR}}/` | application code |
| `{{API_DIR}}/` | request handlers — thin, validate then delegate |
| `{{DOMAIN_DIR}}/` | business logic — no framework imports |
| `{{DATA_DIR}}/` | database access — the only layer that queries |
| `{{TEST_DIR}}/` | tests, mirroring the source tree |
| `{{DOCS_DIR}}/` | architecture notes and decisions |

## Conventions

- Match the style of the file you are editing; do not introduce a second pattern
  for the same problem.
- Validate untrusted input at the boundary. One schema per endpoint or form.
- Errors: use `{{ERROR_TYPE}}` and let the {{ERROR_HANDLER}} map it to a response.
- Keep functions under ~40 lines and files under ~300. Extract, don't nest.
- Comments explain why, not what. No commented-out code.
- New dependency? Ask first, and say what it replaces.

## Do not

- Touch `{{LOCKFILE}}`, `{{MIGRATIONS_DIR}}/**`, `{{GENERATED_DIR}}/**`, or CI
  config unless the task is explicitly about them.
- Commit secrets, tokens, customer data, or `.env` files.
- Refactor unrelated code, rename public APIs, or reformat whole files.
- Invent requirements. If the task is ambiguous, state the ambiguity and ask.

## Reporting

End every task with: what changed (files), how it was verified (commands and
results), what remains unverified, and anything you deliberately did not do.
