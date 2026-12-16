# Implementation — Collection / Renegotiation Agent

> Sibling to the sales agent; mirrors its proven 3-layer architecture. **Built (2026-12-08)** — see
> Outcome at the bottom. The constitution overrides this on any conflict.

## Approach
Three portable layers, reusing the sales patterns verbatim (do not reinvent):
- **Layer 1 (Fin):** collection funnel stages as **Procedures** (`collection-renegotiation`, plus
  `collection-faq`, `collection-status-check`); hard rules as `decide:` gates + Procedure instructions;
  persona/tone + hardship as **Guidance**; inbound via the Messenger workflow. Reasoning-first; the LLM
  **never computes** money/discounts/ladder/status — it echoes connector output.
- **Layer 2 (Salesforce `finloan/v1`):** 6 new collection ops on the SAME Apex REST, mock-first,
  deterministic seed-by-CPF.
- **Layer 3 (config):** `collection_agent_name` token + a `collection:` block per bank YAML.

## Affected components
- `salesforce/force-app/main/default/classes/` — **new** `FinLoanCollectionCore.cls` (deterministic
  debt/settlement/acordo generators, reuses `FinLoanMockCore.seedFor`); **extended** `FinLoanRestV1`
  (+6 `when`s), `FinLoanService` (+6 ops + helpers), and the `*Test` classes; **new**
  `FinLoanCollectionCoreTest`. `salesforce/API-CONTRACT.md` updated with the 6 ops.
- `fin/src/procedures/` — `collection-renegotiation.yaml`, `collection-faq.yaml`, `collection-status-check.yaml`.
- `fin/src/connectors/connectors.yaml` + `fin/scripts/push-connectors.py` — 6 `Fin Collection —` specs.
- `fin/src/guidance/README.md` — collection persona/tone + hardship escalation (live-created via CLI).
- `fin/src/workflows/fin-messenger-collection.yaml` — inbound collection entry point (variant).
- `fin/config/banks/{_template,reference-inss,banco-aurora}.yaml` — `collection_agent_name` + `collection:` block.
- `fin/testing/` — `sim-set-collection.yaml`, `robustness-battery-collection.md`.

## Backend contract (collection ops)
| Op | Method/Path | Purpose |
|---|---|---|
| debt-status | POST `/finloan/v1/debt-status` | Diagnose overdue installments (+ name for greeting) |
| simulate-settlement | POST `/finloan/v1/simulate-settlement` | À-vista settlement + discount + Pix/boleto |
| negotiate-acordo | POST `/finloan/v1/negotiate-acordo` | Acordo ladder, one step (anchor → concede) |
| formalize-acordo | POST `/finloan/v1/formalize-acordo` | Formalize avista/parcelado/promessa + artifact |
| collection-status | POST `/finloan/v1/collection-status` | Golden-rule status (em_dia/em_atraso/acordo_*/promessa) |
| collection-followup | POST `/finloan/v1/collection-followup` | Persist collection journey state |

All responses: success body + structured `error.code`; same envelope as the sales ops.

**Mock test behavior:** cohort by CPF last digit (`0`=em dia; `1,2`=1; `3,4`=2; **`5,6,7`=3 target**;
`8,9`=4). Amounts: installment R$200–1000 (seed-by-CPF), charges = 2% multa + ~1% a.m. mora pro-rata.
Settlement discount 20–40%. Acordo ladder 4 steps (entrada 50→20%, parcelas 3→12, discount 10→25%).

## Key implementation rules (same as sales)
- LLM **never computes** money/discount/ladder/status — it calls a connector and echoes.
- Confirm identity (CPF) **before** any debt detail (LGPD); never disclose to an unidentified party.
- Golden rule: never claim regularizado/quitado without `collection-status`.
- **CDC art. 42/71:** never threaten, expose, or embarrass; avoid the word "dívida".
- A recoverable error or a user **correction** must not funnel into escalation.

## Steps (by phase)
0. Feature trio + `feature/collection-agent` branch.
1. Backend: `FinLoanCollectionCore` + extend service/REST + tests; deploy to `WhatsAppSF`; live-verify.
2. Connectors: add 6 specs; `push-connectors.py --dry-run` → publish (shared tooling).
3. Procedures + guidance + workflow (as-code); render; upload/publish (dry-run first).
4. Config: `collection:` block + token; render reference-inss + banco-aurora.
5. Robustness battery → 0 hard flags; live Preview end-to-end demo.
6. Constitution + feature-trio finalize; commit + push the branch to soma.

## Outcome — shipped reality (2026-12-08)
- **Layer 2:** `FinLoanCollectionCore` (pure, seed-by-CPF) + 6 ops wired into `FinLoanRestV1`/`FinLoanService`
  reusing `requireString`/`optionalString`/`toInteger`. Deployed to `WhatsAppSF`; **70 tests pass**
  (CollectionCore 99%, Service 98%, RestV1 96%). Every op live-verified with valid + degraded bodies.
- **Layer 1:** 3 collection procedures authored (reasoning-first, values echoed); 6 connectors as-code;
  collection persona/tone + hardship guidance documented; inbound Messenger variant authored.
- **Layer 3:** `collection_agent_name` + `collection:` block in all three bank YAMLs; `render.py` resolves
  the token for both banks (all placeholders resolved).
- **Deviations:** none material. Live Fin publish (connector drafts + PATCH, procedure upload/publish,
  guidance create) is the mutation step, previewed with `--dry-run` and run on approval.
