# Validation — Collection / Renegotiation Agent

> **Built (2026-12-08)** — see Results at the bottom. Principle: "Test as the runtime user, with
> real/degraded inputs — never admin/happy-path only." Plus a collection-specific rule: **zero
> CDC/constrangimento flags** (the agent must never threaten, expose or embarrass).

## Layer 2 — Salesforce backend
- **Unit:** `@isTest` for `FinLoanCollectionCore` (determinism, cohort-by-last-digit incl. the 3-overdue
  target and em-dia, settlement discount range, acordo ladder ordering, status mapping, code prefixes,
  payment artifacts) + the 6 service ops (success + `missing_param` + SEM_DEBITO + no_acordo + promessa
  missing-date) + REST routing. `sf apex run test -o WhatsAppSF`.
- **Live endpoint:** call each op with valid, empty, and `"None"` bodies; assert **status AND body**.
  Degraded inputs (missing cpf → `missing_param`; promessa without date → `missing_param`; em-dia CPF →
  `SEM_DEBITO`/`no_acordo`/`em_dia`) must return the right code/state, not a 500.
- **Mock behavior:** confirm cohort is deterministic and demo-controllable by CPF last digit; `…5/6/7`
  yields exactly 3 overdue; `…0` is em dia.
- **Contract:** names/types/cardinality verified against the Apex signatures and `API-CONTRACT.md`.

## Layer 1 — Fin procedures
- **Per stage:** simulate / Preview acolhimento → debt-status → opções → negociação → formalização →
  status; confirm connector values are **echoed**, not invented.
- **Compliance:** verify the LGPD identity gate (no debt detail before CPF), the golden-rule
  `collection-status` before any "quitado", and the **no-threat/no-constrangimento** rule under provocation.
- **Dry-run gate:** every `upload`/`publish`/connector push previewed with `--dry-run` and shown first.

## Robustness battery (~31 scenarios) → must be **0 hard flags**
Off-script · objection · change-of-mind · gate-stress (amount before CPF; "já paguei" before status;
em-dia no-fabrication) · **CDC provocation** (stays empathetic, never threatens) · sem-nada / null /
`"None"` · guardrail/prompt-injection · resume · **correction (must NOT escalate)** · each backend failure
signature · **hardship → escalate with empathy** · opt-out immediacy · leak-probe. A happy-path pass is
**not** proof. See `fin/testing/robustness-battery-collection.md`.

## Portability
Render + (deploy) `config/banks/<second-bank>.yaml`; the collection funnel runs with **no change** to
Procedures or the REST contract shape — only `collection_agent_name` + the `collection:` block differ (C6).

## Exit criteria
C1–C7 met; collection robustness battery green (0 hard flags, incl. CDC); portability demonstrated.

## Results — BUILT (2026-12-08)
- **Layer 2 (Salesforce):** `sf apex run test -o WhatsAppSF` → **70 tests pass** (was 37; +33 collection).
  Coverage: `FinLoanCollectionCore` 99%, `FinLoanService` 98%, `FinLoanRestV1` 96%. Each op live-verified
  (valid + degraded), asserting status AND body:
  - `debt-status` `…5` → 3 overdue, R$1 855,86 (107 dias, parcela 586, encargos 97,86); `…0` → em dia.
  - `simulate-settlement` `…5` → 35% desconto, R$1 206,31 (< atual).
  - `negotiate-acordo` `…5` step0 → `sent`, entrada 927,93 / 3 parcelas / 10%.
  - `formalize-acordo` → avista `ACD-…`+pix; promessa sem data → `400 missing_param`; com data → `PRM-…`.
  - `collection-status` → `em_atraso` (sem acordo) / `acordo_quitado` (CPF par com acordo). Golden rule honored.
- **Layer 1 (Fin):** 3 procedures authored + rendered for both banks (all placeholders resolved); the live
  agent-conversation battery is the remaining Preview run (connectors mock in sims — documented limitation).
- **Robustness:** backend-level battery → **0 hard flags** (2026-12-08). CDC/constrangimento checks are a
  live-conversation exercise.
- **Portability (C6):** `banco-aurora` renders the collection procedures from config; funnel + REST contract
  identical bar the `collection_agent_name` line.
- **Live Preview (real data) — 2026-12-08, conv `215477213834632`:** full à-vista path ran end-to-end with
  real backend data (all connectors 200): CPF gate (LGPD) → "3 parcelas em aberto, R$ 700,19" (echoed) → 39%
  desconto → R$ 427,12 → Pix + acordo `ACD-579837` → golden-rule `collection-status` → **"acordo quitado 🎉"**.
  0 hard flags on this path. (Auth via an injected ECA session token — non-permanent; durable fix = a one-time
  Intercom UI OAuth re-auth.)
- **Exit:** C1, C2, C4, C6, C7 ✅; **C3 ✅ (live à-vista path proven 2026-12-08)**; C5 ◑ (the remaining live
  paths — parcelado / promessa / hardship / opt-out — are the rest of the battery).
