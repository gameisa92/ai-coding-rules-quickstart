#!/usr/bin/env bash
# worktree-init.sh - give a git worktree its own ports, database name and env copies.
#
# Two Claude Code sessions editing the same repo collide on more than files:
# they also share .env, so both bind port 3000 and both talk to the same database.
# This script copies the gitignored env files from the main checkout into the
# worktree and rewrites the values that have to differ.
#
# Usage:
#   worktree-init.sh [WORKTREE_PATH]     copy env files and rewrite the ports
#   worktree-init.sh --check             verify isolation and free ports, change nothing
#   worktree-init.sh --print             print the slot this worktree would get
#
# Exit codes: 0 ok, 1 problem found by --check, 2 usage or setup error.

set -euo pipefail

MODE=init
case "${1:-}" in
  --check) MODE=check; shift ;;
  --print) MODE=print; shift ;;
  -h|--help) sed -n '2,20p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
  "") ;;
  *) ;;
esac

WT="${1:-$(pwd)}"
if [[ ! -d "$WT" ]]; then
  echo "error: no such directory: $WT" >&2; exit 2
fi
cd "$WT"

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "error: $WT is not a git working tree" >&2; exit 2
fi

# ---- who am I -----------------------------------------------------------
git_dir=$(git rev-parse --git-dir)
common_dir=$(git rev-parse --git-common-dir)
is_worktree=1
[[ "$git_dir" == "$common_dir" ]] && is_worktree=0
branch=$(git rev-parse --abbrev-ref HEAD 2>/dev/null || echo "detached")
main_root=$(cd "$common_dir/.." && pwd -P 2>/dev/null || echo "")
slug=$(basename "$WT" | tr '[:upper:]' '[:lower:]' | sed 's/[^a-z0-9]/_/g' | cut -c1-20)

# ---- the slot: a stable offset per worktree name ------------------------
# 40 slots, 10 ports each, so two worktrees can never land on the same port
# unless their names hash to the same slot.
hash=$(printf '%s' "$slug" | cksum | cut -d' ' -f1)
slot=$(( hash % 40 ))
base_port=$(( 3100 + slot * 10 ))
PORT="${base_port}"
DB_SUFFIX="_wt_${slug}"
REDIS_DB=$(( slot + 1 ))
MARKER=".worktree-env"

if [[ "$MODE" == "print" ]]; then
  echo "worktree : $WT"
  echo "branch   : $branch"
  echo "slug     : $slug"
  echo "slot     : $slot"
  echo "PORT     : $PORT"
  echo "db suffix: $DB_SUFFIX"
  echo "redis db : $REDIS_DB"
  exit 0
fi

# ---- env files ---------------------------------------------------------
ENV_FILES=(.env .env.local .env.development.local .env.test)
copied=()
missing=()

copy_env_files() {
  [[ "$is_worktree" == "1" ]] || return 0
  [[ -n "$main_root" ]] || return 0
  for f in "${ENV_FILES[@]}"; do
    if [[ -f "$WT/$f" ]]; then
      continue
    elif [[ -f "$main_root/$f" ]]; then
      cp "$main_root/$f" "$WT/$f"
      copied+=("$f")
    else
      missing+=("$f")
    fi
  done
  # .worktreeinclude lists extra gitignored files a worktree needs; one path per line.
  if [[ -f "$main_root/.worktreeinclude" ]]; then
    while IFS= read -r rel; do
      [[ -z "$rel" || "$rel" == \#* ]] && continue
      if [[ ! -e "$WT/$rel" && -e "$main_root/$rel" ]]; then
        mkdir -p "$WT/$(dirname "$rel")"
        cp -R "$main_root/$rel" "$WT/$rel"
        copied+=("$rel")
      fi
    done < "$main_root/.worktreeinclude"
  fi
}

edit_file() { # edit_file <sed-expr> <file>
  local expr="$1" file="$2"
  sed -E "$expr" "$file" > "$file.wt-tmp" && mv "$file.wt-tmp" "$file"
}

rewrite_env() {
  local f="$1"
  if grep -qE '^PORT=' "$f"; then
    edit_file "s|^PORT=.*|PORT=${PORT}|" "$f"
  else
    printf 'PORT=%s\n' "$PORT" >> "$f"
  fi
  if grep -qE '^DATABASE_URL=' "$f"; then
    # append the worktree suffix to the database name, keep user, host and query string
    edit_file "s|^(DATABASE_URL=[^[:space:]]*/[A-Za-z0-9_]+)(\?[^[:space:]]*)?\$|\1${DB_SUFFIX}\2|" "$f"
  fi
  if grep -qE '^REDIS_URL=' "$f"; then
    edit_file "s|^(REDIS_URL=redis://[^/[:space:]]*/)[0-9]*\$|\1${REDIS_DB}|" "$f"
  fi
}

port_in_use() { # port_in_use <port>
  (exec 3<>"/dev/tcp/127.0.0.1/$1") >/dev/null 2>&1
}

# ---- init mode ---------------------------------------------------------
if [[ "$MODE" == "init" ]]; then
  copy_env_files
  for f in "$WT"/.env "$WT"/.env.local; do
    [[ -f "$f" ]] && rewrite_env "$f"
  done
  {
    echo "WORKTREE="$WT""
    echo "BRANCH="$branch""
    echo "SLOT="$slot""
    echo "PORT="$PORT""
    echo "DB_SUFFIX="$DB_SUFFIX""
    echo "REDIS_DB="$REDIS_DB""
    echo "MARKER_AT="$(date -u +%Y-%m-%dT%H:%M:%SZ)""
  } > "$WT/$MARKER"

  echo "worktree : $WT"
  echo "branch   : $branch ($([[ "$is_worktree" == "1" ]] && echo linked worktree || echo main checkout))"
  echo "slot     : $slot  -> PORT=$PORT, database name + $DB_SUFFIX, redis db $REDIS_DB"
  if ((${#copied[@]})); then printf 'copied   : %s\n' "${copied[*]}"; fi
  if ((${#missing[@]})); then printf 'absent   : %s (nothing to copy)\n' "${missing[*]}"; fi
  echo "wrote    : $MARKER"
  echo
  echo "next: start your dev server and check nothing else answers on $PORT."
fi

# ---- check mode --------------------------------------------------------
if [[ "$MODE" == "check" ]]; then
  problems=0
  say() { printf '%-9s %s\n' "$1" "$2"; }

  if [[ "$is_worktree" == "1" ]]; then
    say ok "linked worktree ($git_dir)"
  else
    say fail "this is the main checkout, not a linked worktree ($git_dir)"
    problems=$((problems + 1))
  fi

  case "$branch" in
    main|master) say fail "branch is $branch - a worktree should be on its own branch"; problems=$((problems + 1)) ;;
    detached)    say warn "detached HEAD - commits here are easy to lose" ;;
    *)           say ok "branch $branch" ;;
  esac

  if [[ -f "$WT/$MARKER" ]]; then
    say ok "marker $MARKER present"
  else
    say fail "no $MARKER - run worktree-init.sh first"; problems=$((problems + 1))
  fi

  if [[ -f "$WT/.env" ]]; then
    env_port=$(grep -E '^PORT=' "$WT/.env" | tail -1 | cut -d= -f2- || true)
    if [[ "$env_port" == "$PORT" ]]; then
      say ok ".env PORT=$PORT matches slot $slot"
    else
      say fail ".env PORT=${env_port:-unset} but slot $slot expects $PORT"; problems=$((problems + 1))
    fi
    if grep -qE "^DATABASE_URL=.*${DB_SUFFIX}" "$WT/.env"; then
      say ok "database name carries $DB_SUFFIX"
    else
      say fail "DATABASE_URL has no ${DB_SUFFIX} suffix - two sessions would share a database"
      problems=$((problems + 1))
    fi
    if grep -qE '^[A-Z_]*(SECRET|TOKEN|KEY)[A-Z_]*=.{0,2}$' "$WT/.env"; then
      say warn "a secret-looking key in .env is empty"
    fi
  else
    say warn "no .env in this worktree - nothing to collide on, and nothing to run either"
  fi

  if port_in_use "$PORT"; then
    say fail "port $PORT is already answering - another session may own this slot"
    problems=$((problems + 1))
  else
    say ok "port $PORT is free"
  fi

  if ((problems)); then
    echo "isolation check: $problems problem(s)" >&2
    exit 1
  fi
  echo "isolation check: clean"
fi
