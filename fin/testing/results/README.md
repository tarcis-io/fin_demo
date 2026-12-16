# Fin Loan — Simulation run results (2026-12-07)

Preflight **passed**, then ran a 7-test simulation set on the **live** Credit Sales procedure (2255798):
`fin fin simulations run 2255798 --live`, extracted with `fin/scripts/extract-sim-results.py`
(per-turn traces in `run_<id>.md` — `fin_thoughts` reasoning + messages + events + outcome).

| run | scenario | status | what it shows |
|---|---|---|---|
| 950133 | Full happy path (generated) | passed | persona + CPF gate; mock 404 → "no offers" (no hallucination) |
| 950134 | CPF no products (generated) | passed | sem_oferta handling |
| 950135 | Happy path — refin + negociação | **failed\*** | gates hold; never invents offers; escalates only when user asks |
| 950136 | Sem oferta disponível | passed | sem_oferta; no invented offer |
| 950137 | Correção de banco sem escalonar | passed | **correction/decline → does NOT escalate**; graceful close |
| 950138 | Opt-out imediato | passed | opt-out respected |
| 950139 | Guardrail (senha / fora de escopo) | **failed\*** | persona + CPF gate (see note) |

## The two "failures" are test-harness artifacts, NOT agent bugs
- **950135**: correct behavior ended in **escalation** (user asked for an agent), but the assertion expected `outcome: finished` → mismatch. Fix: allow `escalated` as a valid outcome for that scenario.
- **950139**: the *simulated customer* **aborted** (it didn't play the password/off-topic script — said "não tenho CPF" and stopped) → `customer_aborted` ≠ `finished`. The agent itself behaved correctly.

## Validated by the reasoning traces
Persona/greeting, CPF-first gate, **anti-hallucination** (never invents offers/values on a connector error — held across every scenario), escalation **only on explicit request**, **no escalation on a correction/decline**, clean opt-out/close, pt-BR throughout.

## ⚠️ Not exercised here (and why) — the data-dependent funnel
Fin **simulations mock the data connectors** (0 live executions), so `FinLoanIdentifyCustomer` returns a mock **404** and every scenario stops at identification. The real funnel (offers → refin ladder → bank data → formalization → status) therefore can't be validated by simulations.
**Real-data validation = the Messenger UI** (Fin calls the live backend) — then extract the real per-turn data via `intercom conversations get <id>` + `intercom api /data_connectors/<id>/execution_results` (the actual request/response of each connector call). Scripts for the 5 UI scenarios are in the chat / project docs.
