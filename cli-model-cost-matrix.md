# CLI Model, Effort & Fast Mode Cost Matrix: Claude Code vs OpenAI Codex CLI vs Gemini CLI (2026–2027)

Three dials decide what an AI coding CLI costs you: **which model** it runs, **how much reasoning effort** it spends per step, and **which speed tier** it asks for. A fourth — the **quota window** — decides whether you spend more money next or simply wait for the reset. Claude Code, OpenAI Codex CLI and Google Gemini CLI all expose these dials, but with different names, different defaults, and a handful of config rules that quietly ignore the value you wrote.

This page lines up **Claude Code**, **OpenAI Codex CLI** and **Google Gemini CLI** on one screen: model-selection precedence, effort levels and defaults, Fast and Ultrafast multipliers with their pricing and cache traps, five-hour and daily quotas, where to see what you actually spent, the 5 hidden traps and a 7-step checklist. Everything comes from the first-party documentation, checked on **January 2, 2027**: Claude Code's [fast mode](https://code.claude.com/docs/en/fast-mode), [model configuration](https://code.claude.com/docs/en/model-config), [costs](https://code.claude.com/docs/en/costs), [prompt caching](https://code.claude.com/docs/en/prompt-caching), [settings reference](https://code.claude.com/docs/en/settings-reference) and [feature availability](https://code.claude.com/docs/en/feature-availability) pages; OpenAI's Codex [Fast and Ultrafast modes](https://learn.chatgpt.com/docs/agent-configuration/speed), [developer commands](https://learn.chatgpt.com/docs/developer-commands), [pricing](https://learn.chatgpt.com/docs/pricing), [configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference) and [config basics](https://learn.chatgpt.com/docs/config-file/config-basic) pages; and Gemini CLI's [Quotas and pricing](https://geminicli.com/docs/resources/quota-and-pricing/), [Model routing](https://geminicli.com/docs/cli/model-routing/), [Model selection](https://geminicli.com/docs/cli/model/), [CLI commands](https://geminicli.com/docs/reference/commands/), [Telemetry](https://geminicli.com/docs/cli/telemetry/) and [Gemini 3](https://geminicli.com/docs/get-started/gemini-3/) pages.

**TL;DR — Claude Code:** effort runs `low` → `medium` → `high` → `xhigh` → `max` on Fable models, Opus 4.7+, Sonnet 5+ and Haiku 5.5, and `low` → `medium` → `high` → `max` on Opus 4.6 and Sonnet 4.6 (where `xhigh` falls back to `high`). A top-level `effortLevel` in `~/.claude/settings.json` is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2 and newer models — `/effort` now saves per model under `modelSettings`. `/fast` is up to 2.5x faster at flat pricing across the full 1M-token context window, keeps a separate cache, and on Pro, Max, Ultra, Team and Enterprise plans draws directly from usage credits even when plan allowance remains.

**TL;DR — Codex CLI & Gemini CLI:** Codex takes `model_reasoning_effort` from `low` up to `ultra`, `/fast` adds 1.5x speed at 2x–2.5x included usage, and Ultrafast reaches up to 4.5x on GPT-6.2 and 8x on GPT-6 Astra at 6x–8x multipliers; Pro tiers have no five-hour cap. Gemini CLI meters requests per user per day — 1,000 on a Google account, 1,500 on AI Pro, 2,000 on AI Ultra, 250 on the unpaid API key tier (Flash model only) — routes with Auto (Gemini 3) by default, and `/model` or `--model` does not override the model sub-agents use. Five hidden traps close the guide.

## At a glance: the four cost dials across three CLIs

| Dial | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Pick a model | `/model <alias / name>` or picker; `Enter` saves as default, `s` = this session only | `/model [model] [--reasoning=<level>] [--speed=<tier>]` | `/model` → Auto (Gemini 3), Auto (Gemini 2.5), or Manual |
| Reasoning effort | `/effort` · `--effort` · `CLAUDE_CODE_EFFORT_LEVEL` · `modelSettings.<model>.effortLevel` | `model_reasoning_effort` · `plan_mode_reasoning_effort` · `/model --reasoning=` | No effort ladder; model choice is the lever |
| Speed tier | `/fast` — up to 2.5x, separate cache, usage credits on subscription plans | `/fast`, `/ultrafast` (and `--speed=`) — 1.5x to 8x | None documented |
| Quota window | Plan usage bars in `/usage`; fast mode spend lands in usage credits | Local messages per 5 hours (Plus & Standard Business); Pro has no five-hour cap | Requests per user per day (1,000 / 1,500 / 2,000) |

The one-line version: Claude Code is the only one whose speed tier has its own per-token price table and its own prompt cache; Codex CLI prices speed as a multiplier on included usage and credits and promotes a temporary 3x Ultrafast overage rate; Gemini CLI has no speed tier at all and caps requests per day instead.

---

## 1. Model selection: which model runs, and in what order the settings win

All three CLIs resolve the model from a stack of sources and take the first one that is set. The differences sit in the depth of that stack and in where an in-session pick is saved. Claude Code's `/model` writes your choice to the `model` field in user settings, so `Enter` in the picker changes the default for new sessions while `s` (v2.1.257+) switches for this session only. Codex CLI's `/model` is a session switch that can set model, reasoning effort and speed in one line. Gemini CLI's `/model` offers two Auto modes — Auto (Gemini 3) and Auto (Gemini 2.5) — plus Manual for a specific model, and the default when nothing else is set is `auto`.

| Setting | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| In session | `/model <alias / name>` or the picker; `Enter` saves as default, `s` = this session only | `/model [model] [--reasoning=<level>] [--speed=<tier>]`, e.g. `/model --reasoning=high` | `/model` → Auto (Gemini 3), Auto (Gemini 2.5), or Manual |
| At launch / env | `--model <alias / name>` or `ANTHROPIC_MODEL`; `ANTHROPIC_DEFAULT_MODEL` only when nothing else picks | `codex --model <name>` (`-m`) or `-c key=value` overrides | `--model` flag first, then the `GEMINI_MODEL` environment variable |
| Config file | `model` in settings — the key `/model` saves for you | `model` in `~/.codex/config.toml`; `[models.new_thread]` sets new-thread defaults | `model.name` in `settings.json` |
| Final fallback | Account-type default — the `opus` alias is Opus 5.6 on the Anthropic API | Built-in defaults, after project `.codex/config.toml` and `--profile` files | Experimental local Gemma router (`gemini gemma setup`), then `auto` |

Claude Code has one more routing habit worth knowing: `opusplan` plans with `opus` in plan mode and switches to `sonnet` for execution, and a `/model` switch also reaches subagents that inherit the main conversation's model — so switch to Opus before Claude delegates research or test runs. Gemini CLI recommends an Auto option for most work: Auto (Gemini 3) lets the system pick the best Gemini 3 model for each task, and Manual is for pinning a specific model.

```
# Claude Code
/model opus                       # Enter in the picker saves it as default
/effort high                      # low | medium | high | xhigh | max
claude --model claude-opus-5-5 --effort high
CLAUDE_CODE_EFFORT_LEVEL=xhigh claude -p "fix the failing test"

# Codex CLI
/model --reasoning=high
/model gpt-6.2-sol --reasoning=xhigh --speed=fast
/fast                             # also /ultrafast; repeat to return to Standard
/statusline                       # show Fast mode in the TUI footer

# Gemini CLI
gemini --model gemini-3-pro-preview
/model                            # Auto (Gemini 3) · Auto (Gemini 2.5) · Manual
```

---

## 2. Reasoning effort: five levels, six names, one config trap

Effort levels control adaptive reasoning — how much the model thinks before it answers. Claude Code publishes the clearest table, and the level names do not carry the same weight across models: the effort scale is calibrated per model. Opus 4.6 and Sonnet 4.6 top out at `max` with no `xhigh` step, and if you set a level the active model does not support, Claude Code falls back to the highest supported level at or below it — `xhigh` runs as `high` on Opus 4.6.

| Model | Effort levels | Default |
| --- | --- | --- |
| Fable models (Fable 5.2) | `low`, `medium`, `high`, `xhigh`, `max` | `medium` |
| Opus 4.7 and later | `low`, `medium`, `high`, `xhigh`, `max` | `xhigh` on Opus 4.7 |
| Sonnet 5 and later, Haiku 5.5 | `low`, `medium`, `high`, `xhigh`, `max` | `medium` on Sonnet 5.5+ and Haiku 5.5 |
| Opus 4.6 and Sonnet 4.6 | `low`, `medium`, `high`, `max` — no `xhigh`; it runs as `high` | `high` |

Claude Code resolves the session's effort in a fixed order and takes the first source that applies:

1. The `CLAUDE_CODE_EFFORT_LEVEL` environment variable.
2. A level picked in the session — `/effort`, the `/model` picker, or `applyFlagSettings()`.
3. The `--effort` launch flag.
4. Settings: the level saved for the model under `modelSettings`, or the top-level `effortLevel` key.
5. The model's default effort: `medium` on Fable 5.2, Opus 5.5+, Sonnet 5.5+ and Haiku 5.5; `xhigh` on Opus 4.7; `high` on the other models in the table.

The trap lives in `~/.claude/settings.json`. A top-level `effortLevel` key is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2 and newer models, so a global `"effortLevel": "high"` can silently do nothing on the model you actually run. Since v2.1.251, `/effort` and the `/model` picker save the level per model under `modelSettings` — `Enter` saves it as your default, `s` applies it to the session only on v2.1.257+ — and a model's entry there takes precedence over the top-level key in the same file. `max` is always session-only unless you set it through `CLAUDE_CODE_EFFORT_LEVEL`, and it is not accepted as a value in either settings key.

Extended thinking is the older knob. `MAX_THINKING_TOKENS` (for example `8000`) works only on fixed-budget models; adaptive-reasoning models ignore nonzero budgets, so the docs point you to effort levels instead. Typing `ultrathink` in a prompt raises that one turn without changing the session's saved level, and `/effort auto` clears your saved level for the active model.

| Effort knob | Claude Code | Codex CLI | Gemini CLI |
| --- | --- | --- | --- |
| Effort strings | `low` `medium` `high` `xhigh` `max` (per-model support) | `low` `medium` `high` `xhigh` `max` `ultra` (depends on model and client) | — (no effort ladder documented) |
| Extra mode override | — | `plan_mode_reasoning_effort` in Plan mode; unset uses the Plan preset default | — |
| Per-session change | `/effort <level>`, `/model` picker | `/model --reasoning=high` | Model choice: Auto (Gemini 3), Auto (Gemini 2.5), Manual |
| Failure fallback | Highest supported level at or below the one set | — | `ModelAvailabilityService` prompt to a fallback model (prompts by default); internal utility calls fall back silently `gemini-2.5-flash-lite` → `gemini-2.5-flash` → `gemini-2.5-pro` |

```
# ~/.claude/settings.json
{
  "modelSettings": { "claude-opus-5-5": { "effortLevel": "high" } },
  "fastMode": true
}
# top-level "effortLevel" is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2+

# ~/.codex/config.toml
model = "gpt-6.2-sol"
model_reasoning_effort = "high"        # low | medium | high | xhigh | max | ultra
plan_mode_reasoning_effort = "medium"
service_tier = "fast"                  # maps to the request value "priority"

[features]
fast_mode = true
ultrafast_mode = true

[models.new_thread]
model = "gpt-6.2-sol"
model_reasoning_effort = "medium"
service_tier = "fast"

# ~/.gemini/settings.json
{ "model": { "name": "auto" } }
```

---

## 3. Fast mode and Ultrafast: what the speed multipliers actually cost

Speed tiers are the most expensive dial because they multiply the same tokens. Claude Code's `/fast` makes supported models up to 2.5x faster at a higher per-token rate, flat across the full 1M-token context window. Codex CLI's Fast adds 1.5x speed at 2x to 2.5x included usage, and Ultrafast goes much further — up to 4.5x on GPT-6.2 and up to 8x on GPT-6 Astra. Gemini CLI has no Fast or Ultrafast multiplier tier in its docs; its cost control is model choice and the daily request quota.

| Claude Code /fast model | Input / MTok | Output / MTok | Status |
| --- | --- | --- | --- |
| Fable 5.2 | $16 | $80 | GA |
| Opus 5.5 | $8 | $40 | GA |
| Opus 5.6 on Claude Models on Google Cloud (Anthropic managed) | $8 | $40 | Not GA for Opus 5.6 on the general Anthropic API |
| Opus 5 | $10 | $50 | Research preview |

| Codex CLI Fast (1.5x speed) | Included usage | Credits / PAYG |
| --- | --- | --- |
| GPT-6.3 Astra, GPT-6.2 Astra, GPT-6.2 Sol | 2x | 2x |
| GPT-6.1 Sol, GPT-6.1 Terra, GPT-6 Astra, GPT-6 Sol, GPT-6 Luna | 2.5x | 2x |

| Codex CLI Ultrafast | Speed | Included usage | Credits / PAYG |
| --- | --- | --- | --- |
| GPT-6.2 Astra, GPT-6.2 Sol | up to 4.5x | 6x | 3x through Feb 28, 2027, then 6x from Mar 1, 2027 |
| GPT-6 Astra, GPT-6.1 Sol | up to 8x | 8x | 6x |

Two Claude Code rules matter more than the price table:

1. **Fast mode and standard speed keep separate caches.** The first time you enable `/fast` in a conversation, the whole conversation so far is billed as a cache write at fast mode pricing, and part or all of it is billed again on each later switch. Enable `/fast` at the start of a session, not halfway through an expensive one.
2. **On Pro, Max, Ultra, Team and Enterprise plans, `/fast` draws directly from usage credits** even if your included plan allowance remains — and usage credits must be turned on first or `/fast` replies "Fast mode requires usage credits". Team and Enterprise organizations have fast mode disabled by default until an Owner enables it. Fast mode is not available on Amazon Bedrock, Microsoft Foundry or Claude Platform on AWS, and on the Anthropic API it is not generally available for Opus 5.6: with fast mode on, new sessions start on Opus 5.5 at fast mode pricing until you select Opus 5.6, which then runs at standard speed.

On the Codex side, the bill comes from multipliers rather than a flat rate. The multipliers are relative to Standard mode on the same model, with included usage and credits/PAYG listed separately. The 3x overage rate for GPT-6.2 Ultrafast is a promotion: purchased credits and eligible Enterprise pay-as-you-go cost 3x through February 28, 2027 and 6x from March 1, 2027 (Pacific time), while included usage stays at 6x throughout.

| Codex standard token rates (per 1M tokens) | Input | Cached | Output | Credits (in / cached / out) |
| --- | --- | --- | --- | --- |
| GPT-6.3 Astra, GPT-6.2 Astra | $8 | $0.40 | $40 | 200 / 10 / 1,000 |
| GPT-6.2 Sol | $2 | $0.10 | $10 | — |
| GPT-6 Astra | — | — | — | 250 / 25 / 1,250 |

Codex credit billing has no separate cache-write charge. API-key sessions are separate: they pay API token rates, and ChatGPT credit multipliers apply only when you sign in with ChatGPT.

| Codex Ultrafast tier | What you get |
| --- | --- |
| Pro $200/mo | Ultrafast with GPT-6.2 Sol only |
| Pro $500/mo | Both GPT-6.2 and GPT-6 Astra (and GPT-6.1 Sol) Ultrafast |
| Residency | GPT-6.2 Astra, GPT-6.2 Sol and GPT-6 Astra: US only. GPT-6.1 Sol: also Europe (EEA and Switzerland) |

---

## 4. Five-hour windows and daily quotas: what runs out when

Claude Code's subscription plans meter through usage windows shown in `/usage` (plan usage bars and reset times) and on claude.ai Settings > Usage; the dollar figure in the Session block of `/usage` is computed locally at list price and is not your bill on Pro, Max or Ultra. Fast mode spend lands in usage credits there. Codex CLI meters local messages per five-hour window on Plus and Standard Business, while Pro tiers have no five-hour cap and weekly limits may apply. Gemini CLI is simpler to reason about: requests are capped per user per day.

| Codex model | Local messages per 5-hour window (Plus & Standard Business) |
| --- | --- |
| GPT-6.3 Astra | 18–150 |
| GPT-6.2 Astra | 6–50 |
| GPT-6.2 Sol | 17–180 |
| GPT-6 Astra | 5–45 |
| GPT-6.1 Sol | 15–160 |
| GPT-6.1 Terra | 35–285 |
| GPT-6 Sol | 15–150 |
| GPT-6 Luna | 350–3,000 |

| Gemini CLI authentication | Max requests per user per day |
| --- | --- |
| Google account — Gemini Code Assist (Individual) | 1,000 |
| Google AI Pro | 1,500 |
| Google AI Ultra | 2,000 |
| Workspace Code Assist Standard | 1,500 |
| Code Assist Enterprise / Workspace AI Ultra | 2,000 |
| Gemini API key — free tier (unpaid) | 250, Flash model only |
| Vertex AI Express Mode | Varies; 90-day trial before billing is required |
| Paid Gemini API or Vertex AI | Varies by tier and token usage |

Codex's numbers are estimates, not fixed limits: OpenAI says usage depends on the model, task size and complexity, and local messages and cloud chats share the plan's allowance. Text replies on Instant do not count toward a shared ChatGPT and Codex allowance, but a switch to higher reasoning or an image generation does. The plan ladder in USD is Go $8/mo (GPT-6 Luna at Standard speed in the desktop app), Plus $20/mo, Pro at $100, $200 or $500 per month, and Business $20 per user per month billed annually (2+ users; $25 when billed monthly). On the Gemini side, tiers not listed — including Google AI Plus and Workspace AI Standard/Plus — are not supported for Gemini CLI's daily quota, and requests are also limited per user per minute.

Gemini CLI's model routing is where quota surprises come from. Model selection follows `--model` > `GEMINI_MODEL` > `model.name` in `settings.json` > the experimental local Gemma router (`gemini gemma setup`) > the default `auto`. Model routing is enabled by default: when the selected model fails — quota or server errors included — `ModelAvailabilityService` may prompt you to switch to an available fallback model for the rest of the turn or session, while internal utility calls fall back silently from `gemini-2.5-flash-lite` to `gemini-2.5-flash` to `gemini-2.5-pro`. And remember that `/model` and `--model` do not override the model sub-agents use, so other models can appear in usage reports and consume quota.

---

## 5. Where to see what you actually spent

Each CLI has its own meter, and the command names rarely match across the three. The table below maps the commands that answer "what am I on, and how much is left".

| CLI | Command | What it shows |
| --- | --- | --- |
| Claude Code | `/status` | Login method row (a Claude subscription vs an API key) — this decides who pays for fast mode |
| Claude Code | `/usage` | Session token usage, plan usage bars, activity stats; subscribers also see the usage-credits row |
| Claude Code | `/usage-credits` | Opens Settings > Usage (or organization usage settings) to turn usage credits on or off |
| Codex CLI | `/status` | Chat ID, context usage and rate limits |
| Codex CLI | `/usage` | Opens usage and billing settings, when available with ChatGPT sign-in |
| Codex CLI | `/statusline` | Adds footer items — model, context, limits, tokens, or the Fast mode indicator |
| Gemini CLI | `/stats session` · `/stats tools` | Default session view (duration, tool calls, performance) and tool-specific usage |
| Gemini CLI | `/stats model` | Model-specific token counts and quota information for the session |
| Gemini CLI | `/stats heatmap today` | Calendar heatmap of daily token usage across local chat sessions; accepts `today`, `yesterday` or `YYYY-MM-DD` |

If you signed in with an API key you are in a different billing world. Claude Console users select `Speed` in the `Group by` menu on the Usage and Cost pages to separate fast-mode spend from standard-speed usage (the option appears only when the selected date range includes fast-mode usage). Codex API-key sessions pay API token rates instead of drawing on ChatGPT credits. Gemini CLI prints a summary of model usage on exit, and can export token counts through OpenTelemetry.

```
# Gemini CLI — usage inside a session
/stats session
/stats model
/stats tools
/stats heatmap today        # today | yesterday | YYYY-MM-DD

# OpenTelemetry metric: gemini_cli.token.usage
# attributes: model, type = input | output | thought | cache | tool
```

---

## Five hidden traps

Every item below is documented in first-party docs and still bites without an error you would notice in the transcript: the cache is re-written at fast mode pricing, the effort you set is ignored, or a model you never picked shows up in the usage report.

| # | Trap | Why it bites | Fix |
| --- | --- | --- | --- |
| 1 | Claude Code: turning /fast on mid-conversation | Fast mode and standard speed keep separate caches, so the first time you enable `/fast` in a conversation the whole conversation so far is billed as a cache write at fast mode pricing | Turn `/fast` on at the start of the session, or finish the task at standard speed |
| 2 | Claude Code: top-level effortLevel silently ignored | In `~/.claude/settings.json` the top-level `effortLevel` is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2 and newer models | Save per model under `modelSettings` (`Enter` in `/effort` saves it; `s` = session only on v2.1.257+), or set `CLAUDE_CODE_EFFORT_LEVEL` |
| 3 | Claude Code: /fast bills usage credits first | On Pro, Max, Ultra, Team and Enterprise, `/fast` draws directly from usage credits even when included plan allowance remains, and it refuses to start until usage credits are on | Check `/status` (Login method vs API key) and `/usage`; manage credits at claude.ai Settings > Usage |
| 4 | Codex CLI: the 3x Ultrafast window closes | GPT-6.2 Astra/Sol Ultrafast overages cost 3x in credits or PAYG only through February 28, 2027, and 6x from March 1, 2027; included usage is 6x throughout | Schedule long GPT-6.2 Ultrafast runs before March, or drop to Fast (2x) for budget work |
| 5 | Gemini CLI: /model does not touch sub-agents | `/model` and `--model` do not override the model sub-agents use, so other models can appear in usage reports and consume quota; the free API key tier is Flash only | Check `/stats model` and `/stats heatmap`, and set sub-agent models in their own definitions |

---

## 7-step cost-control checklist

1. **Pick the default model on purpose.** Claude Code: save `/model opus` with Enter, or use `opusplan` to plan on Opus and execute on Sonnet. Codex CLI: set `model` in `config.toml` or run `/model --reasoning=medium`. Gemini CLI: leave `/model` on Auto (Gemini 3) unless a task needs Manual.
2. **Right-size effort before reaching for fast mode.** Start at the model default — `medium` on Fable 5.2, Opus 5.5+, Sonnet 5.5+ and Haiku 5.5; `xhigh` on Opus 4.7; `high` on older models. Drop to `low` for renames and sketches, raise to `high` or `xhigh` for bug hunts, and keep `max` for hard one-off problems.
3. **Save effort per model, not globally.** In Claude Code write `modelSettings.<model>.effortLevel`; a top-level `effortLevel` is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2 and newer. Use `CLAUDE_CODE_EFFORT_LEVEL` only when it should override everything for a run. In Codex set `model_reasoning_effort` and `plan_mode_reasoning_effort` separately.
4. **Treat Fast and Ultrafast as budget items.** Turn Claude's `/fast` on at session start to avoid the mid-session cache re-write, run `/status` to see whether it bills usage credits or API, and on Codex compare Fast (1.5x, 2x–2.5x) with Ultrafast (4.5x–8x, 6x–8x included).
5. **Watch the window you actually live in.** Codex Plus and Standard Business meter per five-hour window (GPT-6.3 Astra 18–150 messages, GPT-6 Luna 350–3,000); Pro has no five-hour cap but weekly limits may apply. Gemini CLI resets daily — 1,000 requests on a Google account, 1,500 on AI Pro, 2,000 on AI Ultra, 250 on the free API key (Flash only).
6. **Read the meters weekly.** Claude Code `/status` and `/usage`; Codex `/status`, `/usage` and `/statusline`; Gemini `/stats model`, `/stats heatmap` and the summary printed on exit; Console API users pick `Group by → Speed`.
7. **Audit what actually ran.** In Gemini CLI check `/stats model` for models you never picked (sub-agents ignore `/model`); in Claude Code remember automatic model fallback and fast-mode model swapping (Opus 5.6 runs at standard speed, sessions can start on Opus 5.5); in Codex remember an explicit `--model` or `--config` override makes Codex ignore the `[models.new_thread]` model and effort defaults.

---

## Official sources

- [Claude Code Docs — Speed up responses with fast mode](https://code.claude.com/docs/en/fast-mode)
- [Claude Code Docs — Model configuration](https://code.claude.com/docs/en/model-config)
- [Claude Code Docs — Track your costs](https://code.claude.com/docs/en/costs)
- [Claude Code Docs — How Claude Code uses prompt caching](https://code.claude.com/docs/en/prompt-caching)
- [Claude Code Docs — Settings reference](https://code.claude.com/docs/en/settings-reference)
- [Claude Code Docs — Feature availability](https://code.claude.com/docs/en/feature-availability)
- [OpenAI — Fast and Ultrafast modes](https://learn.chatgpt.com/docs/agent-configuration/speed)
- [OpenAI — Codex developer commands](https://learn.chatgpt.com/docs/developer-commands)
- [OpenAI — Codex pricing](https://learn.chatgpt.com/docs/pricing)
- [OpenAI — Codex configuration reference](https://learn.chatgpt.com/docs/config-file/config-reference)
- [OpenAI — Codex config basics](https://learn.chatgpt.com/docs/config-file/config-basic)
- [Gemini CLI Docs — Quotas and pricing](https://geminicli.com/docs/resources/quota-and-pricing/)
- [Gemini CLI Docs — Model routing](https://geminicli.com/docs/cli/model-routing/)
- [Gemini CLI Docs — Model selection (/model command)](https://geminicli.com/docs/cli/model/)
- [Gemini CLI Docs — CLI commands](https://geminicli.com/docs/reference/commands/)
- [Gemini CLI Docs — Telemetry](https://geminicli.com/docs/cli/telemetry/)
- [Gemini CLI Docs — Gemini 3](https://geminicli.com/docs/get-started/gemini-3/)

Full write-up with the same tables and the FAQ: [Model Selection, Reasoning Effort, Fast Mode & Quota Controls Across Claude Code, OpenAI Codex CLI & Gemini CLI (2026–2027)](https://techpulsedaily92.blogspot.com/2027/01/model-selection-reasoning-effort-fast.html)

## Free tools and the starter kit

- **[AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html)** — what Claude Code, Codex, Gemini CLI, Antigravity CLI, Cursor and GitHub Copilot cost per month.
- **[AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html)** — a starter `CLAUDE.md` / `AGENTS.md` generated in the browser.
- **[2026 AI Coding Rules Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart)** — the three rule templates plus a PDF walkthrough, $0+.
- **[2026 AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30)** — includes a pre-PR review skill, hooks and path-scoped rules. **`LAUNCH30` is applied automatically at checkout — $8.40 instead of $12.**
