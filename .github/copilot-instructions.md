<!--
  .github/copilot-instructions.md — repository-wide custom instructions

  Install: copy to .github/copilot-instructions.md and edit {{PLACEHOLDERS}}.
  Read by: Copilot chat in the repo context, Copilot cloud agent, Copilot code
  review, Copilot CLI.
  Path-specific rules go in .github/instructions/*.instructions.md with an
  `applyTo` glob. Task-shaped prompts go in .github/prompts/*.prompt.md.
  Keep this file to the facts that apply everywhere — roughly two pages at most.
-->

# {{PROJECT_NAME}}

{{ONE_SENTENCE_ABOUT_THE_PRODUCT}}. {{LANGUAGE_AND_VERSION}}, {{FRAMEWORK}},
{{DATABASE}}, tests with {{TEST_RUNNER}}. Package manager: {{PACKAGE_MANAGER}}.

## Build and validate

- Install: `{{INSTALL_COMMAND}}`
- Run: `{{DEV_COMMAND}}`
- Typecheck: `{{TYPECHECK_COMMAND}}`
- Lint: `{{LINT_COMMAND}}`
- Test: `{{TEST_COMMAND}}` (single file: `{{TEST_ONE_COMMAND}}`)

Always run typecheck, lint and tests before proposing that a change is complete.
If a check cannot run in this environment, say which one and why.

## Layout

- `{{SRC_DIR}}/` — application code
- `{{API_DIR}}/` — handlers; thin, validate then delegate
- `{{DOMAIN_DIR}}/` — business logic; no framework imports
- `{{DATA_DIR}}/` — the only layer that queries the database
- `{{TEST_DIR}}/` — tests mirroring the source tree
- `{{DOCS_DIR}}/` — architecture and decision notes

## Conventions

- Follow the patterns already in the file you are editing.
- Validate untrusted input at the boundary with {{VALIDATION_LIBRARY}}.
- No {{ANY_TYPE}}; model unknown data instead of casting.
- Errors use `{{ERROR_TYPE}}`, mapped centrally in {{ERROR_HANDLER}}.
- Keep diffs small and reviewable; no drive-by refactors or reformatting.
- Tests: one behaviour per test, name states the behaviour.

## Pull requests

- Title: `{{TYPE}}: {{SHORT_SUMMARY}}` (types: feat, fix, refactor, test, docs, chore).
- Description: what changed, why, how it was verified, risks, rollback.
- Every new behaviour gets a test; every bug fix gets a regression test.
- Never include secrets, tokens, customer data, or `.env` contents.
- Do not touch `{{LOCKFILE}}`, `{{MIGRATIONS_DIR}}/**`, `{{GENERATED_DIR}}/**`,
  or `.github/workflows/**` unless the task is about them.

## When unsure

State the assumption you are making and what would change if it is wrong. Ask
before adding a dependency, changing a public API, or altering data shape.
