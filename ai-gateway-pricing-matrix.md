# AI Gateway Pricing & Billing Matrix: OpenRouter vs LiteLLM vs Cloudflare AI Gateway (2026)

Three gateways put one endpoint in front of every model — **OpenRouter**, **LiteLLM** and **Cloudflare AI Gateway** — and all three now pass provider token prices through at **0% markup**. So the bill is not in the token rate. It is in the top-up fee, the BYOK allowance, the rate ceiling and the log retention date buried in the docs. This page puts the three on one screen: business model, every fee line, BYOK rules, rate caps, the 5 silent billing traps and a 5-point selection checklist.

Every number below comes from the vendors' own pricing pages and documentation, checked on **December 28, 2026**: [OpenRouter pricing](https://openrouter.ai/pricing), [OpenRouter FAQ](https://openrouter.ai/docs/faq), [OpenRouter BYOK docs](https://openrouter.ai/docs/guides/overview/auth/byok) and [its October 2025 BYOK update (banner dated August 10, 2026)](https://openrouter.ai/blog/announcements/1-million-free-byok-requests-per-month/); [LiteLLM pricing](https://www.litellm.ai/pricing), [LiteLLM Enterprise docs](https://docs.litellm.ai/docs/enterprise), [LiteLLM about](https://www.litellm.ai/about) and [LiteLLM proxy docs](https://docs.litellm.ai/docs/simple_proxy); [Cloudflare AI Gateway pricing](https://developers.cloudflare.com/ai-gateway/reference/pricing/), [limits](https://developers.cloudflare.com/ai-gateway/reference/limits/), [caching](https://developers.cloudflare.com/ai-gateway/features/caching/) and [Unified Billing](https://developers.cloudflare.com/ai-gateway/features/unified-billing/).

**TL;DR:** OpenRouter marks up no tokens but charges **5.5%** on card credit purchases (**$0.80 minimum**, so $5 in credits costs $5.80) and **8%** on Business; its BYOK free allowance is now **$25,000 of list-price inference a month** — the 1M free requests a month from October 2025 ended in **August 2026**, with a 5% fee on the excess. LiteLLM is **MIT-licensed and $0 forever self-hosted**, fronting 140+ providers and 1,892 models, but built-in Admin UI SSO is free only up to **5 users** and seven built-in guardrail callbacks need an Enterprise license. Cloudflare AI Gateway keeps analytics, caching, rate limiting and DLP scanning free on all plans and charges **5%** only on Unified Billing credits — yet Unified Billing is capped at **200 requests per 60 seconds per account** (HTTP 429, code 2018), a cap BYOK requests never touch.

## At a glance: three gateways, three business models

Sort the three by where their revenue comes from before comparing prices. OpenRouter is a hosted model router that makes its money on the top-up fee when you buy credits. LiteLLM is an open-source proxy and SDK (Berrie AI) that gives the gateway away under MIT and sells an Enterprise license around it. Cloudflare AI Gateway is a feature of Cloudflare's edge that is free at the core and takes 5% only when you let Cloudflare pay providers for you through Unified Billing.

| Feature | OpenRouter | LiteLLM | Cloudflare AI Gateway |
| --- | --- | --- | --- |
| Type | Hosted model router | Self-hosted proxy (MIT) | Edge gateway on Cloudflare |
| Token markup | 0% list-price pass-through | 0% (your provider keys) | 0% on Unified Billing |
| Where the fee sits | 5.5% card / 8% Business on credit top-ups | Annual Enterprise license | 5% on Unified Billing credits |
| BYOK free allowance | $25,000 list price / month | Unlimited | Unlimited, no 200 req/60s cap |
| Catalog | 800+ models, 100+ providers | 140+ providers, 1,892 models | Unified Billing catalog or any BYOK provider |
| Data path | OpenRouter infrastructure | Your VPC or air-gapped | Cloudflare edge |
| Rate ceiling | Provider passthrough (paid) | Your own budgets and limits | 200 req/60s per account on Unified Billing |

Read the last two rows together: none of the three marks up tokens, so the real difference is whether you pay a percentage at the top-up window (OpenRouter, Cloudflare) or a flat annual contract for governance (LiteLLM), and where a hard rate ceiling sits.

---

## 1. OpenRouter: zero markup on tokens, 5.5% at the top-up window

OpenRouter bills inference at the provider's list price on every plan. Its FAQ states there is no markup on provider pricing, and the fee is charged when you buy credits — **5.5% on Standard** and **8% on Business** — never on individual requests. Standard Pay-as-you-go charges 5.5% on card credit purchases with a **$0.80 minimum** and **5% on crypto (USDC)** purchases with no minimum fee but a **$5 minimum purchase**. The fee is added on top of the credit amount, so **$5 in credits costs $5.80 by card** (a 16% effective charge on the smallest top-up) or $5.25 by crypto. Business is the same engine with an 8% credit-purchase fee; OpenRouter says neither tier has a minimum spend or lock-in, and you can upgrade from settings without a sales call and downgrade 30 days later.

The **Free plan** is capped at **50 requests a day and 20 per minute** across 25+ free models from 4 free providers; the daily cap rises to **1,000** once an account has bought at least $10 in credits. Failed attempts still count toward that daily cap, and a negative balance blocks free models until you add credits. Paid models carry no OpenRouter plan-level rate limit: limits come from the upstream provider, and fallback routing retries other providers automatically.

| Plan | Platform fee | Models | Rate limits | BYOK allowance |
| --- | --- | --- | --- | --- |
| Free | N/A | 25+ free models, 4 providers | 50 req/day, 20/min | None |
| Standard PayGo | 5.5% card ($0.80 min), 5% crypto | 800+ models, 100+ providers | Provider passthrough | $25K/mo list price, then 5% |
| Business PayGo | 8% on credit purchases | 800+ models, 100+ providers | Provider passthrough | $25K/mo list price, then 5% |
| Enterprise | Fee discounts by contract | 800+ models, 100+ providers | Higher allowances | Custom |

### OpenRouter BYOK: the 1M-request era ended in August 2026

Bring-your-own-key on OpenRouter is now a plan-dependent allowance measured in **list-price inference cost, not request count**. The October 2025 policy — 1,000,000 free BYOK requests a month, then 5% — carries an update banner: in **August 2026** BYOK pricing changed to a plan-dependent allowance. Under the current policy, Standard and Business each include **$25,000 of list-price inference a month** through BYOK with no OpenRouter fee; above that, OpenRouter charges **5% of what the same request would cost at list price**, deducted from your credits. Enterprise allowances are custom. BYOK supports 60+ inference providers.

Two routing details matter once you hold keys. Each key sits in a **Prioritized** section (tried in order before OpenRouter's shared endpoints) or a **Fallback** section (tried only after them), and each prioritized key has a **Shared capacity fallback** setting ranging from the default "use shared capacity" to "never use shared capacity for any model on this provider". With an `order` in the request, a named provider's BYOK key is tried before OpenRouter's shared capacity for that same provider:

```
{
  "provider": {
    "allow_fallbacks": true,
    "order": ["anthropic", "google-vertex", "amazon-bedrock"]
  }
}
```

With Bedrock and Vertex AI BYOK keys and no Anthropic key, that request routes as: Anthropic shared capacity → your Bedrock key → your Vertex key → Bedrock shared and Vertex shared. Your key jumps ahead of shared capacity only inside a provider slot you name. Without an `order`, every provider you hold a prioritized key for is tried on your key before any shared capacity — so if you want requests never to spill into OpenRouter credits, set Shared capacity fallback to the strictest level on those keys.

---

## 2. LiteLLM: MIT at $0 — and the 5-user SSO line

LiteLLM (Berrie AI, Y Combinator W23) is a self-hosted gateway plus a Python SDK released under the **MIT license**. The OSS gateway is free to self-host in production, forever, and ships virtual keys, budgets, rate limits, spend tracking, fallbacks, load balancing, guardrails, an Admin UI, an MCP gateway, Prometheus metrics and logging callbacks — with **no telemetry** sent to LiteLLM. It fronts **140+ providers and 1,892 models** behind one OpenAI-compatible endpoint, and the Rust core (beta) measured **0.66 ms p99 overhead** in LiteLLM's own public bench.

The paid boundary is narrower than the $0 headline suggests, but it is real. **SSO for the Admin UI is free for up to 5 users**; beyond that an Enterprise license is required. Seven built-in guardrail callback integrations also need a license — `llmguard_moderations`, `llamaguard_moderations`, `hide_secrets`, `openai_moderations`, `google_text_moderation`, `lakera_prompt_injection` and `aporia_prompt_injection` — while the OSS guardrail framework still includes custom guardrails and Presidio PII masking.

Enterprise is a license key on the same gateway image: SSO + SCIM, audit logs, org and team admins, secret managers with key rotation, IP allowlists, per-team logging, a multi-region control plane and support SLAs, with SOC 2 Type II and air-gapped deployment. Pricing is never per token — it is an **annual contract** sized to your gateway request capacity, deployment architecture and support level, with a 30-day trial key available by email.

| Capability | LiteLLM OSS (MIT) | LiteLLM Enterprise |
| --- | --- | --- |
| Cost | $0 forever, self-hosted | Annual, sized to request capacity, never per token |
| Providers / models | 140+ / 1,892 | Same gateway image and version |
| Keys, budgets, limits | Virtual keys, budgets, rate limits, spend tracking | Included |
| Admin UI SSO | Free up to 5 users | SSO + SCIM, any OIDC/SAML provider |
| Guardrails | Presidio PII masking, custom guardrails | + 7 built-in callbacks (LlamaGuard, Lakera, Aporia and more) |
| Governance | No audit logs or secret managers | Audit logs, secret managers, IP allowlists, team admins |
| Deploy and compliance | Self-hosted, no telemetry | SOC 2 Type II, air-gapped, multi-region, SLAs |

---

## 3. Cloudflare AI Gateway: free core, 5% Unified Billing, 200 req/60s cap

Cloudflare AI Gateway's core features — dashboard analytics, response caching, rate limiting and DLP scanning — are **free on all plans**, with 10 gateways per account on the free plan and 20 on paid. You start paying only when Cloudflare pays providers for you: **Unified Billing** loads prepaid credits with a **5% fee** ($100 of credits → a $105 charge) and passes provider token prices through with no markup, but accepts only a non-prepaid credit or debit card — **PayPal, Apple Pay and Google Pay are not supported** even when linked to a card. Enterprise can negotiate volume discounts, invoiced billing with no service fee and higher limits.

The limit that bites is in the reference docs: Unified Billing requests are capped at **200 requests per 60 seconds per account**, shared by every gateway in the account, and exceeding it returns **HTTP 429 with error code 2018**. That cap does **not** apply to requests that use your own provider keys through BYOK.

| Cloudflare limit | Value | Notes |
| --- | --- | --- |
| Core features | Free on all plans | Analytics, caching, rate limiting, DLP scanning |
| Gateways per account | 10 free / 20 paid | Account-level setting |
| Unified Billing fee | 5% on credits | $100 → $105; card only, no PayPal/Apple/Google Pay |
| Unified Billing rate | 200 req / 60s per account | All gateways share it; HTTP 429 code 2018; BYOK exempt |
| Cacheable request size | 25 MB per request | Text and image responses, exact match only |
| Cache TTL | 60 seconds to 1 month | SHA-256 cache key over the full request |
| Custom metadata | 10 entries / 12,288 bytes | Per request |
| Logpush | Up to 4 jobs, 1 MB per log | Exports billed by Logpush volume |

### Cloudflare caching: free only when the request is byte-identical

Caching in Cloudflare AI Gateway is **off by default** and, in the docs' words, applies only to **identical requests** for text and image responses. The default cache key is a **SHA-256 hash** of the provider, the endpoint, the model, the provider authentication header and the full request body — change one message, tool definition or model parameter and you get a separate cache entry. It is not semantic caching; Cloudflare says semantic search for caching is a future plan. TTL runs from 60 seconds to one month, set per gateway or per request, and the response header `cf-aig-cache-status` reports HIT or MISS.

| Cache control | What it does | Detail |
| --- | --- | --- |
| `cf-aig-cache-ttl` | Sets TTL in seconds | 60 s min, 1 month max; opts a request in even if caching is off |
| `cf-aig-skip-cache` | Bypasses the cache | Fetches directly from the provider |
| `cf-aig-cache-key` | Overrides the cache key | Does not enable caching by itself |
| `cf-aig-cache-status` | Response header | HIT or MISS for each request |
| Default key | SHA-256 of provider, path, model, auth header, body | Any body change creates a new entry |

### Accounts created after September 24, 2026: logs and guardrails

Three Cloudflare line items changed recently. Accounts that created their first gateway **on or after September 24, 2026** store logs in **Workers Logs** and follow Workers Logs pricing and retention, while older accounts keep **Legacy Logs** (100,000 logs total across all gateways on Workers Free, 10,000,000 logs per gateway on Workers Paid, ingested at 500 logs per second per gateway). **Guardrails** — the built-in check that runs `@cf/meta/llama-guard-3-8b` on Workers AI — is billed as Workers AI token-based inference, so its cost scales with the length of the prompts and responses evaluated. Logpush is available to all customers but exports are billed by Logpush volume. DLP scanning stays free on all plans. And in a rare case where the credit balance goes negative, Cloudflare charges the payment method on file at the start of the next month.

| Item | Legacy accounts (before Sep 24, 2026) | New accounts (on/after Sep 24, 2026) |
| --- | --- | --- |
| Log storage | Legacy Logs: 100K total free, 10M per gateway paid | Workers Logs pricing and retention |
| Log ingest | 500 logs/second per gateway | Workers Logs limits |
| Guardrails | Workers AI token billing (`@cf/meta/llama-guard-3-8b`) | Same token-based billing |
| Logpush export | Billed by volume, 4 jobs, 1 MB per log | Same |
| DLP scanning | Free on all plans | Free on all plans |

---

## BYOK and rate caps side by side

| BYOK item | OpenRouter | LiteLLM | Cloudflare AI Gateway |
| --- | --- | --- | --- |
| Free allowance | $25,000 list-price inference / month | Unlimited (self-hosted) | Unlimited |
| Overage | 5% of list price, from credits | 0% | 0% |
| Measured by | List-price inference cost | Your provider bill | Your provider bill |
| Rate cap on BYOK | Provider passthrough | Your limits | Not subject to the 200 req/60s cap |
| Strict no-fallback | Shared capacity fallback setting | Your config | Require provider credentials (`byok_only: true`) |

---

## 5 silent billing traps hiding in the official docs

Each of these is written in the vendors' own documentation, and each one shows up on an invoice before it shows up in a conversation.

| # | Trap | What actually happens | Fix |
| --- | --- | --- | --- |
| 1 | OpenRouter $5 card floor | 5.5% fee has a $0.80 minimum: $5 by card costs $5.80, a 16% effective fee | Top up $15+ by card, or pay by crypto at 5% ($5 min) |
| 2 | OpenRouter BYOK shift | Oct 2025's 1M free BYOK requests/mo ended Aug 2026; now $25K list price/mo, then 5% from credits | Budget in list-price dollars; above $25K/mo, LiteLLM costs 0% |
| 3 | Cloudflare alias fall-through | On `/ai/v1/chat/completions` only a key stored under the `default` alias blocks fallback; `production` keys are ignored and credits are charged | Turn on Require provider credentials (`byok_only: true`) or send `cf-aig-no-wholesale: true` |
| 4 | Cloudflare 200 req/60s cap | Unified Billing allows 200 req/60s per account, shared by all gateways; over it: HTTP 429 code 2018 | Route through BYOK (not capped) or Enterprise custom limits |
| 5 | LiteLLM OSS gates | Admin UI SSO free only to 5 users; 7 built-in guardrail callbacks need Enterprise | Use OSS Presidio PII and custom guardrails; Enterprise for SSO beyond 5 |

```
# Cloudflare AI Gateway — stop Unified Billing fall-through
# Option A: dashboard > AI Gateway > Settings > Require provider credentials
# API body that mirrors that toggle:
{ "byok_only": true }

# Option B: block Unified Billing fallback for one request
cf-aig-no-wholesale: true

# Remember: on /ai/v1/chat/completions only the BYOK key stored under the
# "default" alias is consulted. "production" / "testing" keys fall through
# to Unified Billing credits without any error.
```

---

## Which gateway should you pick? A 5-point selection checklist

1. **Can prompts and keys leave your VPC?** If no, the answer is LiteLLM self-hosted, on-prem or air-gapped — the MIT OSS build covers virtual keys, budgets, rate limits, guardrails and an MCP gateway at $0, with no telemetry.
2. **Is your BYOK list-price spend under $25,000 a month?** If yes and you want 800+ models without running servers, OpenRouter's BYOK allowance covers it with no fee. Above that, OpenRouter charges 5% of list price and LiteLLM's 0% wins on the math.
3. **Will traffic exceed 200 requests per 60 seconds on Cloudflare Unified Billing?** That cap is per account and shared by every gateway. Route the volume through BYOK keys, which are exempt, or confirm Enterprise custom limits before production.
4. **Are you already on Cloudflare Workers or the edge and want free caching, DLP scanning and analytics?** AI Gateway's core is free on all plans; cache only byte-identical requests, and turn on Require provider credentials whenever you also store BYOK keys.
5. **Who runs the infrastructure?** LiteLLM needs Docker or Helm, Postgres and upgrades; OpenRouter and Cloudflare are hosted, so ops cost is zero but prompts traverse their edge.

They also combine cleanly: put **Cloudflare AI Gateway (BYOK) in front of OpenRouter or LiteLLM** for edge caching, DLP and analytics, and the 200 req/60s Unified Billing cap never applies. One runner-up note: if your team already lives on LiteLLM, the Enterprise license is a key on the same image — no migration — so SSO beyond 5 users is the only step that forces the purchase.

---

## Official sources

- [OpenRouter — Pricing](https://openrouter.ai/pricing)
- [OpenRouter — FAQ](https://openrouter.ai/docs/faq)
- [OpenRouter — BYOK docs](https://openrouter.ai/docs/guides/overview/auth/byok)
- [OpenRouter — 1M free BYOK requests update (banner dated August 10, 2026)](https://openrouter.ai/blog/announcements/1-million-free-byok-requests-per-month/)
- [LiteLLM — Pricing](https://www.litellm.ai/pricing)
- [LiteLLM — Enterprise docs](https://docs.litellm.ai/docs/enterprise)
- [LiteLLM — About](https://www.litellm.ai/about)
- [LiteLLM — Proxy docs](https://docs.litellm.ai/docs/simple_proxy)
- [Cloudflare AI Gateway — Pricing](https://developers.cloudflare.com/ai-gateway/reference/pricing/)
- [Cloudflare AI Gateway — Limits](https://developers.cloudflare.com/ai-gateway/reference/limits/)
- [Cloudflare AI Gateway — Caching](https://developers.cloudflare.com/ai-gateway/features/caching/)
- [Cloudflare AI Gateway — Unified Billing](https://developers.cloudflare.com/ai-gateway/features/unified-billing/)

Full walkthrough with the tables and FAQ: [OpenRouter vs LiteLLM vs Cloudflare AI Gateway (2026): Real Fees, BYOK Limits & 5 Silent Billing Traps](https://techpulsedaily92.blogspot.com/2026/12/openrouter-vs-litellm-vs-cloudflare-ai.html)

## Free tools and templates

- [AI Coding Cost Calculator (2026)](https://techpulsedaily92.blogspot.com/p/ai-coding-cost-calculator-2026.html) — size your token mix and BYOK volume before you pick a gateway.
- [AI Coding Rules Generator](https://techpulsedaily92.blogspot.com/p/ai-coding-rules-generator-claudemd.html) — answer a few questions and get a starting `CLAUDE.md` / `AGENTS.md`. Free, nothing to install.
- [Free 3-template Quickstart](https://jongho15.gumroad.com/l/ai-coding-rules-quickstart) — `CLAUDE.md`, `AGENTS.md`, `copilot-instructions.md` plus a PDF walkthrough, $0+.
- [AI Coding Agent Starter Kit](https://jongho15.gumroad.com/l/ai-coding-starter-kit/LAUNCH30) — hooks, path-scoped rules, a pre-PR review skill and five task prompts. `LAUNCH30` is applied automatically at checkout: **$8.40 instead of $12**.
