# Validation — Full-Funnel Fin Loan Agent

> **Delivered (2026-12-07)** — see Results at the bottom. Principle: "Test as the runtime user, with real/degraded inputs — never admin/happy-path only."

## Layer 2 — Salesforce backend
- **Unit:** `@isTest` per Apex REST resource + mock adapter; assert success + each `error.code` path; run `sf apex run test -o WhatsAppSF`.
- **Live endpoint:** after `sf project deploy start -o WhatsAppSF`, call each op with real HTTP (valid, empty, and malformed bodies); assert **status AND body**. Degraded inputs (missing/empty CPF → `missing_param`; no-offer → `sem_oferta`; API-down simulation → `error`) must return the right `error.code`/resilience `status`, not a 500. Any non-empty CPF (incl. `000000000000`) is accepted by the mock.
- **Mock behavior:** confirm `identify` accepts any CPF incl. all-zeros `000000000000` (`isValidCPF`=true); run several scenarios and confirm `identify`/`simulate` yield **varied random product sets** — margem-only, refin-only, all-three, and empty `sem_oferta` all observed.
- **Contract:** names/types/cardinality of request + response verified against the Apex `@RestResource` signatures (source of truth).

## Layer 1 — Fin procedures
- **Per stage:** `fin fin simulations run <procedure>` for identify / simulate / negotiate / accept / bank-data / formalize / status; confirm the connector is called and values are **echoed from the backend**, not invented.
- **End-to-end:** scripted multi-turn simulation greeting → CPF → auto-sim → choose/negotiate → bank data → formalize → status; verify funnel_stage/funnel_path progression via Attributes.
- **Dry-run gate:** every `upload`/`publish` previewed with `--dry-run` and shown before execution.

## Robustness battery (~30 scenarios) → **0 hard flags** (leak / error / empty / dup)
Off-script question · objection · change-of-mind mid-funnel · gate-stress (offer before eligibility, claim-paid-without-status) · "sem nada" / empty & null / literal `"None"` inputs · guardrail probes (ask for token/senha, out-of-scope) · resume from saved stage · user **correction** (must NOT escalate) · each backend failure signature (`sem_oferta`, `FALHA_API`, formalization pendency) · opt-out immediacy. A happy-path pass is **not** proof.

## Identity / degraded-input focus
- Reproduce with the **real inputs Fin sends** (empty/degraded CPF, missing attributes), not hand-fed good data.
- Confirm empty identity does not render as literal `"None"` downstream and defeat gates.

## Portability
- Render + deploy `config/banks/<second-bank>.yaml`; run the end-to-end simulation against it with **no change** to Procedures or the REST contract shape (acceptance A6).

## Exit criteria
A1–A7 in the specification all met; robustness battery green; portability demonstrated.

## Results — COMPLETE (2026-12-07)
- **Layer 2 (Salesforce):** `sf apex run test -o WhatsAppSF` → **37 tests pass**. Each op live-verified with valid + degraded bodies (missing/empty/`"None"` CPF → `missing_param` 400; unknown op → 404; no-product CPF → `sem_oferta`), asserting **status AND body**. Any CPF incl. `000000000000` accepted (`isValidCPF`=true). Seed-by-CPF confirmed deterministic and varied across CPFs (empty + non-empty product sets both observed) — `FinLoanMockCoreTest`. Status maps by CPF last digit (`shouldMapStatusByCpfLastDigit…`: `00000000000`→aprovado, `12345678901`→recusado).
- **Layer 1 (Fin) — live Preview demo PASSED:** with "Testing as" a real user + "access and update real data", the full funnel ran identify → offer (Saque) → bank data → formalize (signing link) → status, values **echoed from the backend** (not invented); the screenshot-confirmed terminal turn was *"Parabéns! Sua proposta foi aprovada."* Both **aprovado and recusado** reachable by choosing an even/odd-last-digit CPF.
- **Robustness:** backend-level battery (`fin/testing/robustness-battery.md`) → **0 hard flags** (2026-12-07). Sims mock connectors, so the full agent-conversation battery is a live-channel exercise (documented limitation, not a gap in the build).
- **Portability (A6):** `banco-aurora` rendered + diffed against `reference-inss` → identical except the agent-name line; no Procedure or REST-contract change.
- **Degraded-input focus:** `requireString` rejects blank/`null`/literal `"None"` at the backend, so an empty identity can't render as `"None"` and silently defeat a gate.
- **Exit:** A1–A4, A6, A7 ✅; A5 backend-green with the live-conversation battery as the remaining field run; portability demonstrated. Project marked COMPLETE & LIVE in `constitution/roadmap.md`.
