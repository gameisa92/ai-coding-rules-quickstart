# hooks-examples

Copy-paste hooks for the guardrails that a `CLAUDE.md` sentence cannot enforce.

A rule in Markdown is context. Context gets summarized, missed under pressure, or
argued with. A hook is a boundary the agent hits and cannot talk its way past, which is
why the last item in the CLAUDE.md checklist ("anything that must never happen belongs
in hooks, permissions or CI") is the one worth acting on first.

## pretooluse-guard.sh

Blocks, before the tool runs:

| What | Example it stops |
| --- | --- |
| Destructive shell | `rm -rf /`, `git reset --hard`, `git clean -xdf`, `git push --force` |
| Irreversible data | `DROP TABLE`, `DELETE FROM x WHERE 1=1`, `mkfs`, `> /dev/sda` |
| Public or permanent actions | `npm publish`, `gh release delete`, `curl … \| sh` |
| Loops | the same command run `N` times inside a window |

The loop rule is the one that pays for itself in a week. An agent that checks the time,
reruns the same failing test, or retries a flaky call is not making progress, and each
retry spends real quota. The hook keeps a timestamped hash of each command in a state
directory and denies the fourth identical run inside ten minutes, with a message that
says what to do instead.

### Install

```bash
mkdir -p ~/.claude/hooks
cp pretooluse-guard.sh ~/.claude/hooks/
chmod +x ~/.claude/hooks/pretooluse-guard.sh
```

Then merge `settings-snippet.json` into `.claude/settings.json` (project) or
`~/.claude/settings.json` (every project). If the file already has a `hooks` key, add
the `PreToolUse` entry to its array rather than replacing it.

### Tune it

All optional, all environment variables:

```bash
AGENT_GUARD_WINDOW=600          # repeat window, seconds
AGENT_GUARD_MAX_REPEAT=3        # identical runs allowed inside the window
AGENT_GUARD_PROTECT=main,release # branches that may not be pushed to directly
AGENT_GUARD_STATE=~/.cache/agent-guard
```

Blocked calls are appended to `$AGENT_GUARD_STATE/blocked.log`, one line each, so you
can see afterwards what the agent tried.

### Test it without an agent

```bash
# blocked: force-push
echo '{"tool_name":"Bash","tool_input":{"command":"git push --force origin main"}}' \
  | ./pretooluse-guard.sh; echo "exit=$?"      # exit=2

# allowed: an ordinary push
echo '{"tool_name":"Bash","tool_input":{"command":"git push origin fix/hook"}}' \
  | ./pretooluse-guard.sh; echo "exit=$?"      # exit=0

# blocked on the fourth identical run
for i in 1 2 3 4; do
  echo '{"tool_name":"Bash","tool_input":{"command":"date"}}' | ./pretooluse-guard.sh
  echo "run $i exit=$?"
done                                           # 0 0 0 2
```

### Change the list for your stack

The patterns are `grep -E` expressions against the command string, one `matches … &&
block …` pair per rule. Add the command that burned you last time: `terraform destroy`,
`prisma migrate reset`, `docker system prune -a`, `aws s3 rb --force`. Keep the block
message short and tell the model what to do instead, because that message is the only
thing the agent sees.

### Where this stops and permissions start

The hook reads the command text. It cannot see intent, and a determined model can write a
script that does the same thing under another name. That is the point of a second layer:
`permissions.deny` in settings, a read-only database role, a sandbox. The hook catches the
common case cheaply and logs it; the other layers hold if the hook is evaded.

MIT, same as the rest of this repository. Take it apart and keep what fits.
