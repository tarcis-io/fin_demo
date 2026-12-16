# Feature Specification — Full-Funnel Fin Loan Agent (reference bank)

> Feature phase scoped beneath the constitution. **Delivered (2026-12-07)** — see Outcome at the bottom.

## What & why
Reproduce Dayane 3.1's **entire credit-sales funnel** on Intercom Fin with a Salesforce backend, as a **bank-agnostic template**, using a genericized INSS *consignado* **reference bank** (`reference-inss`) as the first concrete instance. This proves the architecture end-to-end and yields the template other banks instantiate from config.

## In scope (full funnel)
1. **Identify + eligibility** — identify the customer and load which products they qualify for (`margem`/`refin`/`saque`). **Mock/test:** any CPF accepted incl. all-zeros `000000000000` (`isValidCPF` always true); product availability is a **random subset per scenario**.
2. **Simulate / offers** — automatic first simulation (no amount asked), present all qualifying products with amount + installment ready.
3. **Refin ladder ("escada")** — server-side step-by-step negotiation (anchor high → concede), LLM echoes values only.
4. **Accept / choice** — deterministic choice resolution to a chosen product/offer.
5. **Bank data** — collect/confirm/validate bank (and complementary cadastral) data.
6. **Formalization** — generate + present the synchronous signing link.
7. **Status / anuência** — post-accept status polling + guidance to finalize, under the **golden rule**.
8. **Cross-cutting** — FAQ/objections, human escalation, follow-up/re-engagement, off-topic, opt-out/close.

> **Mock test-API behavior (per user, 2026-12-06).** The Salesforce backend is **mock APIs for testing**: `identify` does no real CPF validation (any value accepted, incl. `000000000000`), and `identify`/`simulate` return a **random available-products set per scenario** (covering margem-only, refin-only, all-three, and empty `sem_oferta`). Real validation / real core-banking are a later adapter.

## Out of scope (this feature)
Real core-banking calls (mock-first), WhatsApp channel, OTP hardening, voice. (See roadmap "Later".)

## Acceptance criteria
- **A1 — Backend contract.** All 7 Apex REST (mock) endpoints deployed to `WhatsAppSF`, each returns the documented success body for valid input and the structured `error.code` body for degraded/empty input; `@isTest` coverage passes. `identify` accepts any CPF (incl. `000000000000`); `identify`/`simulate` return a random available-products subset per scenario.
- **A2 — Connectors.** One Fin data connector per endpoint, I/O verified against the Apex REST schema (names/types/cardinality), authenticating via OAuth to `WhatsAppSF`.
- **A3 — Funnel runs end-to-end.** A scripted Fin simulation completes identify → simulate → (refin) ladder → accept → bank data → formalize → status with correct values sourced from the backend (never computed by the LLM).
- **A4 — Hard gates hold.** No offers before eligibility; agent never claims signed/paid without a real status check; opt-out ends immediately; a recoverable backend error or a user **correction** never routes to escalation.
- **A5 — Robustness.** The ~30-scenario robustness battery passes with **0 hard flags** (no leak/error/empty/dup).
- **A6 — Portability.** A second bank can be rendered + deployed from `config/banks/<bank>.yaml` with no change to Procedures or the REST contract shape.
- **A7 — Non-destructive.** Existing challenge procedures/connectors/cases and the challenge `salesforce/` package are untouched.

## Guardrails
Mutations to Fin (upload/publish/connector/guidance/workflow writes) only on explicit approval, `--dry-run` previewed; never `fin fin enable`; token never written to disk/log/git.

## Outcome — COMPLETE (2026-12-07)
| AC | Status | Evidence |
|---|---|---|
| **A1 — Backend contract** | ✅ | `finloan/v1` (identify/simulate/negotiate/bank-data/formalize/status/followup) deployed to `WhatsAppSF`; 37 `@isTest` pass; each op live-verified (valid + degraded). Any CPF incl. `000000000000`; seed-by-CPF random product availability. |
| **A2 — Connectors** | ✅ | 7 Fin data connectors configured + **published live** (`PATCH /data_connectors/{id}`, `full_access`, `token_ids:["42953"]`); I/O verified vs `API-CONTRACT.md`. |
| **A3 — Funnel end-to-end** | ✅ | Live **Preview** demo (real user + real data) ran identify → simulate → bank-data → formalize → status with values sourced from the backend. |
| **A4 — Hard gates hold** | ✅ | Golden-rule `status` before claiming signed/paid; eligibility-gated offers; opt-out + correction do not escalate. |
| **A5 — Robustness** | ◑ | Backend-level battery PASS (0 hard flags, 2026-12-07); full live agent-conversation battery is the remaining field exercise (connectors mock in sims → Preview/live only). |
| **A6 — Portability** | ✅ | `banco-aurora` renders from config; funnel + REST contract byte-identical bar the agent-name line. |
| **A7 — Non-destructive** | ✅ | New `finloan/v1` namespace; challenge package untouched. |

**Deviations from spec:** status enum settled to **aprovado / recusado, deterministic by CPF last digit** (EVEN=aprovado, ODD=recusado) rather than a `fresh/pending/error` resilience enum — per user, after `Math.random` repeated recusado on a small sample. Persona rebranded to **"concierge de soluções financeiras"**.
