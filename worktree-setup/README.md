# Worktree setup: give every parallel session its own ports and database

Two Claude Code sessions on one repository fight over two things: files and `.env`. Claude Code's worktrees solve the files. This folder solves the second one, which is the part that makes people give up on parallel sessions after a day.

Without it, both sessions load the same `.env`, both bind `localhost:3000`, and both run migrations against `myapp`, so session B's migration half-applies while session A's tests run. The symptom looks like flaky tests, not like a configuration problem.

## What `worktree-init.sh` does

```
bash worktree-init.sh          # run inside the worktree
bash worktree-init.sh --check  # verify isolation, change nothing
bash worktree-init.sh --print  # show the slot without touching files
```

1. Copies gitignored env files (`.env`, `.env.local`, `.env.development.local`, `.env.test`) from the main checkout into the worktree, plus every path listed in `.worktreeinclude`.
2. Rewrites the values that must differ: `PORT`, the database name inside `DATABASE_URL`, and the database index in `REDIS_URL`.
3. Writes `.worktree-env` recording the slot, so `--check` can tell a configured worktree from a fresh one.
4. `--check` fails when the directory is the main checkout, the branch is `main`/`master`, the marker is missing, the port in `.env` does not match the slot, the database name has no worktree suffix, or something else already answers on the port.

## How slots are chosen

The worktree's directory name is hashed into one of 40 slots. A slot gives `PORT = 3100 + slot * 10`, a database suffix `_wt_<name>`, and Redis database `slot + 1`. `wt-alpha` lands on 3280, `wt-beta` on 3420. The mapping is stable: rerun the script and the same worktree gets the same numbers.

40 slots with 10 ports each means two worktrees only collide if their names hash to the same slot. `--check` catches that case anyway, because the second one finds its port already answering.

## Before you run it

- The worktree must be a real git worktree (`git worktree add ../wt-alpha -b feature/alpha`), not a second clone. The script copies from the main checkout it finds through `.git`.
- Keep `.env` gitignored in the main checkout. The script reads it from there; it never prints its values, only the keys it changed.
- If your stack reads env from somewhere else (`docker-compose.yml`, `vite.config.ts`, `application.yml`), add that key to the `rewrite_env` function. The three rewrites in this script are the ones that break first.

## Pair it with `.worktreeinclude`

Claude Code copies gitignored files listed in `.worktreeinclude` when it creates a worktree for you. Put the files that matter there once:

```
.env
.env.local
```

`worktree-init.sh` honours the same file, so a worktree created by hand and one created by Claude Code end up with the same set of files.

## Example session

```
cd ../wt-alpha
bash worktree-init.sh
# worktree : /repo/wt-alpha
# branch   : feature/alpha (linked worktree)
# slot     : 18  -> PORT=3280, database name + _wt_wt_alpha, redis db 19
# copied   : .env

bash worktree-init.sh --check
# ok        linked worktree (/repo/.git/worktrees/wt-alpha)
# ok        branch feature/alpha
# ok        marker .worktree-env present
# ok        .env PORT=3280 matches slot 18
# ok        database name carries _wt_wt_alpha
# ok        port 3280 is free
# isolation check: clean
```

Exit codes: `0` clean, `1` problem found, `2` usage or setup error. That makes it usable as a `SessionStart` hook or the first line of a task prompt.

The full write-up, including the three traps in Claude Code's own worktree support (no cleanup with `claude -p --worktree`, `baseRef` defaulting to the remote default branch, and isolation checks that miss `cp`), is in [Claude Code Subagents & Git Worktrees](https://techpulsedaily92.blogspot.com/2026/12/claude-code-subagents-and-git-worktrees.html).
