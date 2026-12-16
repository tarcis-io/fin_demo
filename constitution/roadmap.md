# Roadmap — Fin Loan Agent

> Status legend: ✅ done · 🔨 in progress · ⬜ planned. **Project status: COMPLETE & LIVE (2026-12-07)** — the
> reference **sales** agent runs end-to-end on Intercom Fin + the Salesforce (trailsignup) backend.
> **Extended 2026-12-08** with a sibling **collection / renegotiation agent** (same workspace + backend) — see the
> Collection Agent phase below.

## Phase 0 — Constitution + scaffold ✅
Repo, constitution, feature trio, git.

## Phase 1 — Salesforce backend contract (mock test APIs) ✅
Apex REST `finloan/v1` (identify/simulate/negotiate/bank-data/formalize/status/followup) + mock core adapter, deployed to **trailsignup** (`WhatsAppSF`). 37 `@isTest` pass; every endpoint live-verified. Any CPF accepted; random product availability per CPF; **status by CPF last digit (even=aprovado, odd=recusado)**.

## Phase 2 — Fin data connectors ✅
7 connectors configured + **published live** via the Intercom API (`fin/scripts/push-connectors.py`; auth token `42953`; `full_access`).

## Phase 3 — Fin procedures (full funnel), as-code ✅
4 procedures (credit-sales, faq, status-check, off-topic-close) authored, uploaded, **published**. Reasoning-first; values echoed from connectors.

## Phase 4 — Bank-agnostic config layer + render tooling ✅
`config/banks/*.yaml` + `fin/scripts/render.py`. Agent name/branding/products/compliance externalized.

## Phase 5 — Escalation + follow-up ✅
Escalation guidance live. **Inactivity follow-up** live (5-min nudge "me avise assim que assinar", + a second nudge) via the handoff-free Fin Messenger workflow (`fin/src/workflows/fin-messenger.yaml`).

## Phase 6 — Test & validate ✅
Apex tests (37 pass); 7-scenario Fin simulation suite with extracted per-turn reasoning (`fin/testing/results/`); **live end-to-end demo in the Fin Preview passed** (full funnel, real backend data, aprovado + recusado both reachable).

## Phase 7 — Portability proof ✅
2nd bank (`banco-aurora`) renders from config with the funnel/contract byte-identical.

## Auth ✅
External Client App (ECA) client-credentials to trailsignup + the Salesforce-Production OAuth token for the connectors. Verified end-to-end.

## Collection / Renegotiation Agent (2026-12-08) ✅ (backend + live Preview à-vista path) / ◑ (full agent battery)
A second agent on the SAME Fin workspace + the SAME `finloan/v1` backend — approaches customers with
overdue installments (target: 3 parcelas) **positively and politely** (CDC art. 42/71), inbound-only.
Grounded in real collection practice (deskmanager/vindi/modelodecartas + CDC/Planalto).
- **Backend ✅** — 6 ops added to `finloan/v1` (`debt-status`, `simulate-settlement`, `negotiate-acordo`,
  `formalize-acordo`, `collection-status`, `collection-followup`) + `FinLoanCollectionCore` (seed-by-CPF;
  cohort by CPF last digit: `5/6/7` = 3 overdue). Deployed to trailsignup; **70 `@isTest` pass**; every op
  live-verified.
- **Fin (as-code) ✅** — 3 procedures (`collection-renegotiation`, `collection-faq`, `collection-status-check`),
  6 `Fin Collection —` connectors (`connectors.yaml` + `push-connectors.py`), collection persona/tone +
  hardship guidance, inbound Messenger variant. Live publish = the connector-draft + PATCH + procedure
  upload/publish + guidance-create step (dry-run previewed, run on approval).
- **Config ✅** — `collection_agent_name` token + `collection:` block in all three bank YAMLs; renders for
  reference-inss + banco-aurora.
- **Resolution paths:** à vista com desconto · parcelar o acordo (escada) · promessa de pagamento · transbordo.
- **Robustness:** backend battery PASS (0 hard flags); **live Preview à-vista→quitado path PASS with real backend
  data (2026-12-08, conv `215477213834632`, all connectors 200)**; the rest of the ~31-scenario agent battery
  (`robustness-battery-collection.md`) is the remaining live-channel run. Feature trio: `feature/2026-12-08-collection-renegotiation-agent/`.
- **Auth note:** the live demo authenticated via an injected ECA session token (non-permanent). A fully headless
  permanent auth isn't possible (OAuth needs a one-time interactive authorize; the Intercom API can't manage
  credentials; SF client-credentials tokens expire) — the durable fix is a one-time Intercom UI Salesforce OAuth re-auth.

## Delivered extras / decisions
- Agent persona: **"concierge de soluções financeiras"** (rebranded from the Dayane reference).
- Source repo mirrored to **git.soma.salesforce.com/marcos-marchetti/FinLoanAgent**.

## Known boundaries (documented)
- Fin **simulations mock connectors** → real-data validation is the **Preview** (Testing-as a real user + "access and update real data") or live Messenger; traces extractable via `conversations` + `data_connectors/<id>/execution_results`.
- Some Fin config is **UI-only** (no API): Fin Identity avatar, Outbound Series, guidance delete/update, workflow steps like `handoff_to_salesforce_case`.

## Later / out of scope
Real core-banking adapters · WhatsApp channel · Fin email-OTP identity hardening · FAQ RAG via Knowledge sources · voice.
