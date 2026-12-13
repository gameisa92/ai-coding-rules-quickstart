<!--
  CLAUDE.md — project instructions for Claude Code (TypeScript / Next.js edition)

  Install:  rename to CLAUDE.md in the repo root (or .claude/CLAUDE.md), then edit
            every {{PLACEHOLDER}}. Delete any section that does not apply.
  Budget:   keep it under 200 lines. Longer files cost more context on every
            request and are followed less reliably.
  Note:     HTML comments like this one are stripped before the file enters
            context, so notes to humans are free. Keep them.
  Rule:     add a line only after the agent makes the same mistake twice.
            Prune monthly — a stale instruction is worse than no instruction.
-->

# {{PROJECT_NAME}}

{{ONE_SENTENCE_ABOUT_THE_PRODUCT}}. Next.js {{NEXT_VERSION}} with the App Router,
TypeScript in strict mode, {{DATABASE}}, deployed to {{HOST}}.

## Commands

- Install: `pnpm install` (Node {{NODE_VERSION}}, pnpm {{PNPM_VERSION}})
- Dev server: `pnpm dev` → http://localhost:3000
- Typecheck: `pnpm typecheck`
- Lint: `pnpm lint --max-warnings=0`
- Test all: `pnpm test`
- Test one file: `pnpm test src/foo.test.ts`
- Test one case: `pnpm test src/foo.test.ts -t "returns 404 for missing id"`
- Build: `pnpm build`
- Migrations: `pnpm db:migrate` (never hand-edit files in `db/migrations/`)

Before you say a task is done, run `pnpm typecheck && pnpm lint && pnpm test`.
If a command fails for reasons unrelated to your change, say so instead of
loosening the check.

## Architecture

- `app/` — routes, layouts, server actions. Thin: parse input, call the server
  layer, render.
- `src/server/` — use cases and data access. All database reads and writes live
  here, in `src/server/repositories/`.
- `src/lib/` — pure helpers (dates, money, formatting). No I/O, no React.
- `src/components/` — presentational components. No data fetching.
- `db/` — schema and generated migrations.
- `tests/` — integration tests that hit a real Postgres via testcontainers.

Dependencies point one way: `app → server → lib`. Never import `app/` or
`src/components/` from `src/server/`.

## Conventions

- TypeScript strict. No `any`, no `as` casts to silence errors; use `unknown`
  plus narrowing, or a zod schema.
- Validate every external input at the boundary — route handlers, server actions,
  webhooks, form data — with the zod schema next to the handler.
- Named exports only. No default exports except Next.js `page`/`layout` files.
- Server Components by default. Add `"use client"` only when the file needs
  state, effects, or a browser API.
- Components stay under 200 lines; extract a child before you extract a helper.
- Money is integer minor units (`priceCents`), never floats. Format with
  `src/lib/money.ts`.
- Dates are stored and passed as UTC ISO strings; format only at render, with
  `src/lib/dates.ts`.
- Errors: throw `AppError` from `src/lib/errors.ts`. Route handlers translate it
  to a response in `src/server/http.ts` — do not invent ad-hoc error JSON.
- Tests sit next to the code they cover: `foo.ts` → `foo.test.ts`.

## Boundaries

- Do not edit: `pnpm-lock.yaml`, `db/migrations/**`, `.github/workflows/**`,
  `src/generated/**`. If a change seems to require it, stop and explain.
- Never write secrets or tokens into the repo, logs, or fixtures. Read all config
  through `src/lib/env.ts`, which validates the environment with zod.
- Do not add a dependency without asking first. Prefer what is already installed.
- Do not reformat or rename code outside the task. Keep the diff small enough to
  review in one sitting.
- If a task needs a product decision (copy, pricing, permissions), ask. Do not
  guess and ship it.

## Definition of done

1. `pnpm typecheck && pnpm lint && pnpm test` pass.
2. New behaviour has a test; a bug fix has a test that failed before the fix.
3. The diff touches only files the task needs.
4. The summary states what changed, what you verified, and what you did not.
