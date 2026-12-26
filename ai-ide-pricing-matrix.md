# 3-Way AI IDE Pricing & Billing Matrix (2026)

A one-page reference for what **Grok Build (formerly Cursor)**, **GitHub Copilot** and **Devin Desktop (formerly Windsurf)** cost in late 2026 — every tier, the credit or quota you actually get, and the five billing traps that only show up on the first surprise invoice.

Prices are taken from the vendors' own documentation, all checked on December 26, 2026. Plans and discounts move fast; re-check the linked source before you copy a number into a budget.

## At a glance: one rebrand and two billing resets

| IDE (2026 name) | What changed in 2026 | How you are metered | Entry paid tier | When you hit the limit |
| --- | --- | --- | --- | --- |
| Grok Build (ex-Cursor) | Renamed Nov 30, 2026 after the SpaceX acquisition; new customers join The X Subscription | Weekly pool, first-party models only | Plus $8/mo | Third-party models draw from prepaid credit at API list price |
| GitHub Copilot | Premium requests retired Jun 1, 2026; token billing in AI Credits | AI Credits (1 credit = $0.01), Base + Flex, resets monthly | Pro $10/mo (1,500 credits) | No cheap-model fallback: upgrade, set a USD budget, or wait for the 1st |
| Devin Desktop (ex-Windsurf) | Rebranded Jun 2, 2026 under Cognition; credits abolished | Quotas refreshing daily and weekly (Pro) or weekly (Max) | Pro $20/mo | Keep working on on-demand credits billed at API pricing |

The headline price hides three different metering rules. Grok Build and Devin Desktop bill overage at the provider's API list price; Copilot asks you to set a dollar budget and stops once it is spent. Only one of the three still sells a plan with other vendors' models inside the base price — the legacy Cursor tier you can no longer sign up for.

---

## 1. Cursor → Grok Build: The X Subscription tiers

Grok Build is no longer a standalone product. Per the SpaceXSI docs it is part of **The X Subscription**: Free, Plus $8, Premium $30, Super $100, Ultra $200 per month, or Teams at $30 / $100 / $200 per seat. Annual options: $80/yr Plus, $300/yr Premium, $1,000/yr Super, $2,000/yr Ultra. Prices exclude tax.

| Plan | Monthly (annual) | Included usage | Notes |
| --- | --- | --- | --- |
| Free | $0 | Limited | Limited Agent, Chat and Tab on first-party models |
| Plus | $8 ($80/yr) | Base weekly pool | First-party only (Grok 4.7/4.6/4.5, Composer 2.5); Fast off, medium effort fixed; no Auto, Cloud Agents, Automations, Bugbot, Origin or third-party models |
| Premium | $30 ($300/yr) | 4x Plus | Adds Cloud Agents, Automations, Origin, Bugbot and third-party models (Claude/Gemini/GPT at API list price from prepaid credit) |
| Super | $100 ($1,000/yr) | 15x Plus | Priority access at peak times |
| Ultra | $200 ($2,000/yr) | 50x Plus | Earliest access to new products and models |
| Teams | $30 / $100 / $200 per seat | Matches the seat's tier | Third-party API list + Grok Build Token Rate (Balance/Intelligence routes with cache-read under $0.10/M exempt) |
| Enterprise | Custom quote | Pooled usage | SCIM, audit logs, advanced admin controls, invoice billing |

- **The weekly pool** covers Grok 4.7, 4.6, 4.5 and Composer 2.5 across the Grok Build editor, TUI, Cloud Agents, Grok Bot and the Grok app — one shared allowance.
- **Plus is the tier to read carefully**: first-party models only, Fast off, medium effort, and Auto, Cloud Agents, Automations, Bugbot, Origin and third-party models locked out. Claude, Gemini or GPT needs Premium or higher, billed at API list price from prepaid credit on top of the subscription.
- On Teams and Enterprise, Grok Build Router ships with Balance and Intelligence modes; a third-party route bills the model's list price plus the Grok Build Token Rate, unless the route's cache-read price is strictly below $0.10 per million tokens.

### Legacy Cursor plans: the $20 Pro that still exists

Existing subscribers are not forced onto The X Subscription. Legacy plans stay until you switch or cancel, and still include **two monthly pools** — first-party models and Other Models — plus on-demand usage for extra requests.

| Legacy Cursor plan | Price | Comparable X Subscription plan | What you keep |
| --- | --- | --- | --- |
| Hobby | Free | Free | Limited Agent, Chat and Tab |
| Start (India only) | ₹649/mo, tax included | Plus | Regional entry plan |
| Pro | $20/mo | Premium ($30) | Two monthly pools: first-party + Other Models |
| Pro+ | $60/mo | Super ($100) | Same two-pool structure, higher limits |
| Ultra | $200/mo | Ultra | Top legacy tier |
| Teams Standard | $40/user/mo | Teams, Premium seat | Per-seat legacy pool |
| Teams Premium | $120/user/mo | Teams, Super seat | Per-seat legacy pool |

Switching is a one-way door: the Grok Build subscription is cancelled with a prorated refund and the change is permanent — no path back to a legacy plan.

---

## 2. GitHub Copilot: Base, Flex and AI Credits

Since June 1, 2026, premium requests are gone. Each interaction consumes input, output and cached tokens, priced by model and converted into **GitHub AI Credits** at **1 credit = $0.01 USD**. Every paid plan splits its allowance into:

- **Base credits** — match your subscription price and never change.
- **Flex allotment** — a variable buffer on top that GitHub can adjust as model pricing and efficiency change.

Base is used first, then Flex is applied automatically at the same rates across the IDE, GitHub.com and Copilot CLI.

| Plan | Price per month | Base | Flex | Total AI credits (value) |
| --- | --- | --- | --- | --- |
| Free / Student | $0 | Allowance | — | Allowance; auto model selection only (Free 2,000 completions/mo, Student unlimited) |
| Pro | $10 | 1,000 | 500 | 1,500 ($15) |
| Pro+ | $39 | 3,900 | 3,100 | 7,000 ($70) |
| Max | $100 | 10,000 | 10,000 | 20,000 ($200) |
| Business | $19 per seat | 1,900 | — | 1,900 per seat in a shared org pool |
| Enterprise | $39 per seat | 3,900 | — | 3,900 per seat; priority access to premium models |
| Copilot access | $0 GHE Cloud / $10 standalone | None | None | No included allowance; metered from first use |

- **No rollover.** Unused credits are forfeited; the allowance resets at 00:00:00 UTC on the first day of each calendar month, regardless of your billing date.
- **Completions stay unlimited.** Code completions and next edit suggestions are not billed in AI credits on any paid plan. Copilot Chat, the CLI, the cloud agent, Spaces, Spark and third-party coding agents draw down the allowance.
- **When credits run out** there is no automatic fallback to a cheaper model. Upgrade and pay only the price difference, set a usage budget in USD (a $10 budget covers 1,000 credits), or wait for the reset.
- **Discounts end December 31, 2026**: 30% off model costs with Copilot Fusion on paid plans, and 10% off with auto model selection in Copilot Chat or the cloud agent.
- Copilot code review draws on AI credits and also consumes GitHub Actions minutes.

---

## 3. Windsurf → Devin Desktop: quotas instead of credits

Cognition rebranded Windsurf as **Devin Desktop** on June 2, 2026 and scrapped credits for self-refreshing quotas: **daily and weekly on Pro, weekly on Max**. Past the allowance you keep working on on-demand credits at API pricing.

| Plan | Price | Quota refresh | What's included / overage |
| --- | --- | --- | --- |
| Free | $0 | Light agent quota | Limited model availability; unlimited inline edits and Tab completions |
| Pro | $20/mo | Daily + weekly | Full model availability (OpenAI, Claude, Gemini, SpaceXAI), free SWE model, Devin Cloud, up to 150 concurrent sessions, 2 Free-mode sessions, Use your ChatGPT plan; extra usage at API pricing |
| Max | $200/mo | Weekly | Everything in Pro plus Devin Bots, much higher quotas, 4 Free-mode sessions, 150 concurrent sessions; extra usage at API pricing |
| Teams | $80/mo flat, up to 100 members | No per-member allowance | Shared on-demand credits, Devin Bots, multiplayer, SAML/OIDC SSO, 3 usage tiers, 2 Free-mode sessions per user; admins top up or enable auto-reload at API pricing |
| Enterprise | Custom | — | SCIM, RBAC, VPC deployment, teamspace isolation, unlimited members; custom pricing |
| ChatGPT free offers | $0 with ChatGPT Free | — | Devin Bots, standard Linux machine, connected GitHub required; also $200 cloud credit for 30 days on the Devin powered by ChatGPT plan |

- **Teams is a floor, not a cap.** $80 flat covers up to 100 members with no per-seat fee and includes SSO, multiplayer sessions and three usage tiers — but there is no per-member allowance. Every member draws from the team's shared on-demand credits, and the $80 is added to that pool each month.
- Devin's own tip for stretching a quota: keep prompts precise, drop unnecessary context, and route routine work to mini models such as Haiku, GPT 5.2 Mini or Kimi K2.5.

---

## The 5 hidden billing traps in late 2026

| # | Trap | What happens | What to do |
| --- | --- | --- | --- |
| 1 | New Grok Build tiers drop Claude and GPT | Only first-party Grok models are in the weekly pool; on Premium+ Claude, Gemini or GPT draws from prepaid credit at API list price | Budget third-party API spend separately, or stay legacy |
| 2 | Legacy Cursor switch is permanent | Legacy Pro ($20) and Pro+ ($60) keep two monthly pools incl. Other Models; switching gives a prorated refund you can never undo | Stay legacy if you use Claude or GPT in the editor daily |
| 3 | Copilot Flex allotment isn't guaranteed | Only Base credits match your monthly fee ($10 / $39 / $100); Flex (+500 / +3,100 / +10,000) can change as model costs shift | Budget on Base credits, not the headline total |
| 4 | Copilot credits stop with no fallback | When credits run out there is no downgrade to a cheaper model; Fusion's 30% discount also ends December 31, 2026 | Set a USD usage budget; use the discount before it expires |
| 5 | Devin Teams $80/mo is a floor, not a cap | No per-member allowance: all members draw from one shared on-demand pool, and heavy teams top up at API pricing | Set 3 usage tiers per member and pre-budget top-ups |

---

## Which one should you actually pick?

- **You want several vendors' models for $10–$39:** GitHub Copilot Pro or Pro+ gives you 1,500 ($15) or 7,000 ($70) AI credits a month across Claude, Gemini, GPT and Grok, plus unlimited inline completions and a native PR and CLI workflow.
- **You already live on X and Grok:** Grok Build Plus ($8) or Premium ($30) shares one weekly pool across Grok 4.7/4.6/4.5, Composer 2.5, the Grok apps and X Premium benefits. Go Premium for Cloud Agents, Bugbot and Origin.
- **You depend on Claude or GPT inside the editor every day:** keep Cursor Legacy Pro ($20). It is the one plan still bundling an Other Models pool at that price, and switching is permanent.
- **You are rolling an IDE out to a team:** Devin Desktop Teams at $80 flat covers up to 100 members with SSO, multiplayer sessions and three usage tiers — budget extra on-demand credits for heavy sprints.
- **You are a solo developer who already pays for ChatGPT:** Devin Desktop Pro ($20/mo) has full model availability, Devin Cloud, a free SWE model and "Use your ChatGPT plan", with daily-and-weekly quota refreshes.

### Three habits that keep the bill from jumping

1. **Route routine work to a small model.** Haiku, GPT 5.2 Mini and Kimi K2.5 for everyday tasks; the same logic works in Copilot, where every model is priced per token.
2. **Set a hard dollar budget, not a hope.** Copilot's additional-usage budget in USD is capped once spent (1 credit = $0.01). On Grok Build, keep third-party models on prepaid credit so they cannot touch your base subscription.
3. **Watch the reset date and the discount dates.** Copilot credits reset on the 1st at 00:00 UTC, not on your billing date; the Fusion 30% and auto-selection 10% discounts both end December 31, 2026.

---

## Official sources

- [SpaceXSI Docs — Grok Build pricing and plans (last updated November 23, 2026)](https://cursor.com/help/account-and-billing/pricing)
- [GitHub Docs — Plans for GitHub Copilot](https://docs.github.com/en/copilot/get-started/plans)
- [GitHub Docs — Usage-based billing for individuals](https://docs.github.com/en/copilot/concepts/billing-and-usage/individuals/billing)
- [Devin — Plans and pricing](https://devin.ai/pricing)

Full walkthrough with the tables and FAQ: [Cursor (Grok Build) vs GitHub Copilot vs Windsurf (Devin Desktop) (2026): Real Pricing, AI Credits & 5 Billing Traps](https://techpulsedaily92.blogspot.com/2026/12/cursor-grok-build-vs-github-copilot-vs.html)

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — size your seat count and token mix before you pick a tier.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
