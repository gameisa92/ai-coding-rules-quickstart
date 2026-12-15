#!/usr/bin/env bash
# pretooluse-guard.sh
#
# A Claude Code PreToolUse hook that stops the agent before the three things
# agents do that are hardest to undo:
#
#   1. destructive shell   rm -rf /, git reset --hard, force-push, DROP TABLE, mkfs ...
#   2. unpublishable noise npm publish, gh release delete, chmod -R 777 ...
#   3. loops               the same command run over and over until the weekly
#                          quota is gone (time checks, failing test reruns, retry storms)
#
# The hook reads the hook JSON on stdin and exits 0 to allow, 2 to block.
# What it prints on stderr is what the model sees when it is blocked, so the
# message should say what to do instead, not just "no".
#
# Install (see README.md in this folder for the settings.json part):
#   cp pretooluse-guard.sh ~/.claude/hooks/
#   chmod +x ~/.claude/hooks/pretooluse-guard.sh
#
# Tunables (environment):
#   AGENT_GUARD_WINDOW=600        seconds the repeat window looks back
#   AGENT_GUARD_MAX_REPEAT=3      identical commands allowed inside that window
#   AGENT_GUARD_PROTECT=main      branches that may not be pushed to directly
#   AGENT_GUARD_STATE=~/.cache/agent-guard   where the repeat log lives
#
# Replace the patterns with your own. The point is not this list, it is that
# the list lives outside the prompt: a Markdown sentence is context the model
# can miss under pressure, a hook is a boundary it cannot negotiate with.

set -uo pipefail

STATE_DIR="${AGENT_GUARD_STATE:-${TMPDIR:-/tmp}/agent-guard}"
WINDOW="${AGENT_GUARD_WINDOW:-600}"
MAX_REPEAT="${AGENT_GUARD_MAX_REPEAT:-3}"
PROTECT="${AGENT_GUARD_PROTECT:-}"
mkdir -p "$STATE_DIR" 2>/dev/null || true

input="$(cat)"

# --- read one key out of the hook JSON -------------------------------------
# Claude Code sends {"tool_name":"Bash","tool_input":{"command":"..."},...}
read_key() {
  local key="$1"
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$input" | jq -r --arg k "$key" \
      'if type=="object" then (.[$k] // (.tool_input[$k]?) // empty) else empty end' 2>/dev/null
  elif command -v python3 >/dev/null 2>&1; then
    printf '%s' "$input" | python3 -c '
import json, sys
key = sys.argv[1]
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
if not isinstance(data, dict):
    sys.exit(0)
value = data.get(key)
if value is None and isinstance(data.get("tool_input"), dict):
    value = data["tool_input"].get(key)
if value is not None:
    print(value)
' "$key" 2>/dev/null
  fi
}

tool="$(read_key tool_name)"
cmd="$(read_key command)"

# Only shell commands are worth pattern-matching here. Without a readable
# command we let the call through: a guard that blocks everything it cannot
# parse gets switched off on day one.
[ -z "${cmd:-}" ] && exit 0

block() {
  printf 'Blocked by pretooluse-guard: %s\n' "$1" >&2
  printf '%s\t%s\t%s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "${tool:-?}" "$cmd" \
    >> "$STATE_DIR/blocked.log" 2>/dev/null || true
  exit 2
}

matches() { printf '%s' "$cmd" | grep -Eiq -- "$1"; }

# --- 1. destructive or irreversible commands -------------------------------
[ -n "${PROTECT:-}" ] || true

matches 'rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*-[a-zA-Z]*[rf][a-zA-Z]*[rf][a-zA-Z]*([[:space:]]|$)' &&
  matches 'rm[[:space:]].*[[:space:]](/|~|\$HOME)([[:space:]/]|$)' &&
  block "rm -r/-f against a home or root path. Delete the specific path you mean, and print the list first: find <dir> -maxdepth 1 -name '<pattern>'"

matches 'rm[[:space:]]+(-[a-zA-Z]+[[:space:]]+)*-[a-zA-Z]*[rf][a-zA-Z]*[rf][a-zA-Z]*([[:space:]]|$)' &&
  matches '(^|[[:space:]])[*]([[:space:]]|$)' &&
  block "rm -r/-f with a bare glob. Expand the glob first (ls <glob>) and delete the named files"

matches 'git[[:space:]]+reset[[:space:]]+--hard' &&
  block "git reset --hard throws away uncommitted work. Use git stash, or git restore --source=<ref> -- <path> for the one file"

matches 'git[[:space:]]+clean[[:space:]]+-[a-zA-Z]*[xdf]' &&
  block "git clean -d/-x/-f deletes untracked files. Run git clean -n to list them, then remove only what you named"

matches 'git[[:space:]]+push[[:space:]].*(--force([[:space:]]|$)|--force-with-lease|[[:space:]]-f([[:space:]]|$))' &&
  block "force-push rewrites history other people may already have. Push a new branch and open a PR instead"

if [ -n "$PROTECT" ]; then
  for branch in ${PROTECT//,/ }; do
    matches "git[[:space:]]+push[[:space:]].*([[:space:]]|:)(refs/heads/)?${branch}([[:space:]]|$)" &&
      block "direct push to '$branch'. Work on a branch and open a PR; the branch name is the review boundary"
  done
fi

matches '(drop|truncate)[[:space:]]+(table|database|schema)' &&
  block "DROP/TRUNCATE destroys data with no undo. Against a real database, take a dump or a snapshot first and say so"

matches 'delete[[:space:]]+from[[:space:]].*(where[[:space:]]+1[[:space:]]*=|where[[:space:]]+true)' &&
  block "DELETE with a always-true predicate. Use a real predicate, or a transaction you can roll back"

matches 'mkfs' && block "mkfs formats a filesystem"
matches '>[[:space:]]*/dev/(sd|nvme|disk|hd)' && block "writing to a block device"
matches 'chmod[[:space:]]+-R[[:space:]]+777' && block "chmod -R 777 opens the whole tree. Set the owner or the specific mode you need"
matches 'npm[[:space:]]+publish' && block "npm publish is public and permanent for that version. Bump and publish from CI, or say explicitly that you want it published"
matches 'gh[[:space:]]+release[[:space:]]+delete' && block "deleting a release removes the artifacts people already downloaded"
matches '(#[[:space:]]*)?curl[[:space:]].*\|[[:space:]]*(ba|z)?sh' &&
  block "piping a download straight into a shell. Save it, read it, then run it"

# --- 3. repeat loops -------------------------------------------------------
# The same command, byte for byte, N times inside the window is not progress;
# it is a loop. This is the one that quietly burns a weekly allowance: an agent
# that checks the time, reruns the same failing test, or retries a flaky call.
norm="$(printf '%s' "$cmd" | tr -s '[:space:]' ' ' | sed 's/^ //; s/ $//')"
if command -v sha256sum >/dev/null 2>&1; then
  key="$(printf '%s' "$norm" | sha256sum | cut -c1-16)"
elif command -v shasum >/dev/null 2>&1; then
  key="$(printf '%s' "$norm" | shasum -a 256 | cut -c1-16)"
else
  key="$(printf '%s' "$norm" | python3 -c 'import hashlib,sys;print(hashlib.sha256(sys.stdin.buffer.read()).hexdigest()[:16])')"
fi

log="$STATE_DIR/repeat.log"
now="$(date +%s)"
if [ -f "$log" ]; then
  awk -v now="$now" -v w="$WINDOW" '$1 ~ /^[0-9]+$/ && $1 >= now - w' "$log" > "$log.tmp" 2>/dev/null && mv "$log.tmp" "$log"
else
  : > "$log"
fi
seen="$(grep -c " $key$" "$log" 2>/dev/null || true)"
printf '%s %s\n' "$now" "$key" >> "$log"

if [ "${seen:-0}" -ge "$MAX_REPEAT" ]; then
  block "this exact command has already run $((seen + 1)) times in the last ${WINDOW}s: ${norm:0:120}. Stop and change something: read the error, run the narrower check, wait with a sleep/timeout instead, or report what is failing"
fi

exit 0
