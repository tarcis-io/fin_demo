# Implementation — Full-Funnel Fin Loan Agent

> **Delivered (2026-12-07)** — see Outcome at the bottom. The constitution overrides this on any conflict.

## Approach
Three portable layers (see `constitution/diagram.md`):
- **Layer 1 (Fin):** funnel stages as Procedures (sub-procedures for coupled steps); orchestrator/classifier → Fin intent routing + Attributes (`funnel_stage`, `funnel_path`, product/offer state); hard gates as **code conditions**; persona/tone as **Guidance**; mandatory compliance wording inside **Procedure instructions**.
- **Layer 2 (Salesforce `WhatsAppSF`):** bank-agnostic Apex REST contract, **mock test** core adapter (any CPF incl. `000000000000`; random product availability per scenario).
- **Layer 3 (config):** per-bank YAML + render/push tooling.

## Affected components
- `salesforce/force-app/main/default/classes/` — `FinLoanRest*` Apex REST resources (7 ops) + `MockCoreBankingAdapter` + DTOs + `*Test`.
- `salesforce/sfdx-project.json`, `salesforce/scripts/finloan` — project + deploy/seed helper.
- `fin/src/procedures/*.yaml` — one per funnel stage (+ faq/escalation/followup/off-topic/close).
- `fin/src/guidance/*.yaml`, `fin/src/connectors/*.yaml`, `fin/src/identities/*.yaml`.
- `fin/config/banks/_template.yaml`, `fin/config/banks/reference-inss.yaml`; `fin/scripts/` render+push.

## Backend contract (REST ops → Dayane tool parity)
| Op | Method/Path | Mirrors Dayane |
|---|---|---|
| identify | POST `/finloan/v1/identify` | `identificar_cliente` / eligibility (`isValidCPF`, `indMargem`, `indRefin`) |
| simulate | POST `/finloan/v1/simulate` | `DCY31_SimularResiliente` (auto first sim, ordered offers) |
| negotiate | POST `/finloan/v1/negotiate` | `DCY31_NegociarProximoDegrau` (one ladder step) |
| bank-data | POST `/finloan/v1/bank-data` | `DCY31_ArmarDadosBancarios` / dados bancários flow |
| formalize | POST `/finloan/v1/formalize` | `DCY31_ArmarFormalizacao` (signing link + outcome) |
| status | POST `/finloan/v1/status` | `DCY31_StatusResiliente` (golden rule) |
| followup | POST `/finloan/v1/followup` | `DCY31_SalvarFollowup` (etapa/status) |

All responses: success body + structured `error.code`; resilience `status` enum (`fresh`/`sem_oferta`/`pending`/`error`) where applicable.

**Mock test behavior:** `identify` accepts any CPF (no validation; incl. `000000000000`, `isValidCPF`=true). `identify`/`simulate` compute eligibility from a **randomly chosen product subset** (of margem/refin/saque) per scenario — able to produce each combination and the empty `sem_oferta` case. (Build decision: seed the random by CPF for reproducibility vs. pure-random.) Amounts/rates/links/status are mock values in the real response shapes.

## Steps (by phase)
0. **Scaffold + constitution** (this phase) — repo, docs, git. ← **review checkpoint**
1. **Backend**: author Apex REST + mock adapter + tests; `sf project deploy start -o WhatsAppSF`; curl/`sf apex` verify each op (valid + degraded input).
2. **Connectors**: define + create Fin data connectors (`--dry-run` first); verify I/O vs REST schema both sides.
3. **Procedures**: author funnel Procedures as YAML; wire connectors via `@`; add code conditions for gates; set Attributes; `fin simulations run` per stage.
4. **Config layer**: externalize bank params; render `reference-inss`; push.
5. **Follow-up + escalation**: Outbound/Series + escalation rules + triage Workflow.
6. **Robustness**: full battery → 0 hard flags.
7. **Portability**: second bank from config.

## Key implementation rules
- LLM **never computes** money/ladder/link/status — it calls a connector and echoes.
- A **Condition step after every data connector call** (handle empty/error) — Fin best practice.
- No determinism-on-determinism; least-gate-that-works; `!= ""` style gates must also screen null/`"None"`/garbage.
- A recoverable error or a user **correction** must not funnel into escalation.

## Outcome — shipped reality (2026-12-07)
Built, deployed, and demoed live. What shipped vs. the plan:
- **Layer 2 (Salesforce):** `FinLoanRestV1` (`@RestResource /finloan/v1/*`, `@HttpPost` dispatch) → `FinLoanService` (7 ops) → `FinLoanMockCore` (deterministic seed-by-CPF generators) + `FinLoanApiException`. Named `MockCoreBankingAdapter` in the plan; implemented as **`FinLoanMockCore`** (pure computation, no SObject/SOQL/DML). `requireString` screens blank/`null`/`"None"` → `missing_param`. `mockStatus(cpf)` = **CPF-last-digit** mapping (even→aprovado, odd→recusado). Deployed to `WhatsAppSF`; 37 tests pass.
- **Layer 1 (Fin):** 4 procedures (credit-sales, faq, status-check, off-topic-close) — reasoning-first, values echoed from connectors — **published**. 7 data connectors configured **as-code via the Intercom API** (`fin/scripts/push-connectors.py`: `PATCH /data_connectors/{id}`, `full_access` so response_fields aren't needed, `token_ids:["42953"]` = built-in Salesforce OAuth token to trailsignup) and **published live**. Guidance = persona/tone ("concierge"). Inactivity follow-up lives in the handoff-free Fin Messenger workflow.
- **Layer 3 (config):** `config/banks/{_template,reference-inss,banco-aurora}.yaml` + `fin/scripts/render.py` (`{{agent_name}}` token → `fin/.rendered/<bank>/`).
- **Auth:** shipped BOTH a built-in **Salesforce OAuth token** (id 42953, used by the live connectors) and a headless **External Client App** client-credentials app (`FinLoan_Intercom_ECA`, verified token-mint + 200) — secret only in gitignored `fin/.secrets/`.
- **Testing reality:** Fin **simulations mock connectors**; real-data validation is the **Preview** panel (must set a real user + "access and update real data" or connectors never fire) or live Messenger; per-turn trace via `simulations result .events` (sim) / `conversations get` + `data_connectors/<id>/execution_results` (live).
- **Deviations:** status enum → aprovado/recusado by CPF; persona → "concierge de soluções financeiras"; some config is **UI-only** (Fin Identity avatar, Outbound Series, guidance delete, `handoff_to_salesforce_case` step). Reusable playbook promoted to global memory `reference_fin-as-code-and-salesforce-auth`.
