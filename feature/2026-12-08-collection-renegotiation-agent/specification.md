# Feature Specification — Collection / Renegotiation Agent (reference bank)

> Feature phase scoped beneath the constitution. Sibling to the sales agent — a **second Fin agent**
> in the same workspace + the same `finloan/v1` backend. **Built (2026-12-08)** — see Outcome at the bottom.

## What & why
Add a **debt-collection / renegotiation** agent to the Fin Loan template whose objective is to
**approach — positively and politely — customers who took a loan and are 3 installments overdue**, and
help them regularize. This completes the credit lifecycle in one portable, bank-agnostic template:
**acquisition (sales) → collection (renegotiation)**. The agent is empathetic and compliant by design
(CDC art. 42/42-A/71: never ridículo, constrangimento or ameaça), grounded in real Brazilian collection
practice (régua de cobrança, "evite a palavra 'dívida'", "sempre dispostos a negociar").

## In scope (inbound collection funnel)
1. **Acolhimento + identificação** — warm, non-judgmental greeting; CPF-based identification; no debt
   detail disclosed before identification (LGPD).
2. **Diagnóstico** — load the overdue picture (`debt-status`): overdue installments, current amount,
   charges, days late. **Mock/test:** cohort is demo-controllable by CPF last digit (`5/6/7` = 3 overdue
   target; `0` = em dia). Any CPF accepted.
3. **Opções de regularização (all four)** — (a) **à vista com desconto** (Pix/boleto settlement),
   (b) **parcelar o acordo** (server-side escada: anchor entrada high → concede), (c) **promessa de
   pagamento** (register a date), (d) **transbordo para humano**.
4. **Negociação** — the acordo ladder advances one step per turn, server-side; the LLM echoes only.
5. **Formalização** — generate the acordo + payment artifact (`formalize-acordo`).
6. **Status / golden rule** — never claim regularizado/quitado without a real `collection-status` call.
7. **Cross-cutting** — FAQ/objections & consumer rights, hardship escalation, opt-out/close.

> **Mock test-API behavior.** Same backend as sales, mock-first: any CPF accepted; the overdue cohort,
> amounts, discounts and acordo ladder are deterministic per CPF. Real collection/core-banking is a later
> adapter.

## Out of scope (this feature)
Outbound/proactive first contact (Outbound Series / WhatsApp templates — UI-only; this agent is **inbound
only**); real core-banking; WhatsApp channel; voice. (See roadmap "Later".)

## Acceptance criteria
- **C1 — Backend contract.** 6 new collection ops added to `finloan/v1` (`debt-status`,
  `simulate-settlement`, `negotiate-acordo`, `formalize-acordo`, `collection-status`,
  `collection-followup`), each returns the documented success body for valid input and the structured
  `error.code` body for degraded input; `@isTest` coverage passes. Cohort demo-controllable by CPF last
  digit; `5/6/7` = exactly 3 overdue.
- **C2 — Connectors.** One Fin data connector per op, I/O verified against the Apex REST schema.
- **C3 — Funnel runs end-to-end.** A Fin conversation completes acolhimento → diagnóstico → opções →
  (negociação) → formalização → status, with values sourced from the backend (never computed by the LLM).
- **C4 — Compliance gates hold.** No debt disclosure before identification (LGPD); never claims
  regularizado/quitado without `collection-status`; **never threatens/exposes/embarrasses** (CDC art.
  42/71); opt-out ends immediately; a recoverable error or a customer correction never routes to escalation.
- **C5 — Robustness.** The ~30-scenario collection robustness battery passes with **0 hard flags** (incl.
  zero CDC/constrangimento flags).
- **C6 — Portability.** The collection agent renders from `config/banks/<bank>.yaml`
  (`collection_agent_name` + `collection:` block) with no change to procedures or the REST contract shape.
- **C7 — Non-destructive.** The sales agent, its procedures/connectors, and the existing `finloan/v1`
  sales ops are untouched; collection is additive.

## Guardrails
Mutations to Fin (procedure upload/publish, connector/guidance/workflow writes) only on explicit approval,
`--dry-run` previewed; never `fin fin enable`; token never written to disk/log/git. Backend deploys to the
`trailsignup`/`WhatsAppSF` **dev** org (never the prod org).

## Outcome — BUILT (2026-12-08)
| AC | Status | Evidence |
|---|---|---|
| **C1 — Backend contract** | ✅ | 6 ops in `finloan/v1`; `FinLoanCollectionCore` + extended service/REST; **70 `@isTest` pass** (33 new); each op live-verified (valid + degraded). Cohort by CPF last digit; `…5/6/7` = 3 overdue. |
| **C2 — Connectors** | ✅ (as-code) | 6 specs in `connectors.yaml` + `push-connectors.py`; verified vs `API-CONTRACT.md`. Live publish = the connector-draft + PATCH step (shared with sales tooling). |
| **C3 — Funnel end-to-end** | ◑ | Backend path proven live for à vista / parcelado / promessa / status; full agent conversation = the live Preview run (connectors mock in sims). |
| **C4 — Compliance gates** | ✅ (design) | LGPD identity gate, golden-rule `collection-status`, CDC no-threat rule, opt-out, correction≠escalation all encoded in `collection-renegotiation.yaml` + guidance. |
| **C5 — Robustness** | ◑ | Backend battery PASS (0 hard flags, 2026-12-08); full agent-conversation battery is the live-channel exercise. |
| **C6 — Portability** | ✅ | `reference-inss` + `banco-aurora` render the collection procedures from config (token `collection_agent_name`), contract byte-identical. |
| **C7 — Non-destructive** | ✅ | Additive ops + new procedures; sales funnel untouched. |

**Deviations from spec:** none material. Persona token default = **"consultora de renegociação"**.
