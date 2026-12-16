# Tech Stack — Fin Loan Agent

> Status: **built & live (2026-12-07)** — sales stack below is what shipped. **Collection / renegotiation agent added 2026-12-08** (same Fin workspace + same `finloan/v1` backend): +6 Apex ops, +3 procedures, +6 connectors, +config `collection:` block.

## Conversational layer — Intercom Fin
- **Platform:** Intercom **Fin AI Agent** (single-agent model). Building blocks: **Procedures** (funnel engine), **sub-procedures** (parent-local helpers), **Guidance** (soft tone/policy), **Data connectors** (OAuth HTTP read/write), **Condition steps** (NL + Python **code conditions**), **Workflows** (deterministic triage/routing), **Audiences**, **Identities** (branded persona).
- **Workspace:** `zwj8r20o` ("Marchetti Builders Challenge", US region).
- **Tooling:** **`@intercom/cli`** v0.18+ (`fin` / `intercom` binaries); auth token in macOS keychain (service `intercom-cli`); runbook `~/.claude/FIN-CONNECT.md`. Region US (`mcp.intercom.com`).
- **As-code:** Procedures round-trip as **YAML** (`fin procedures get → upload → publish`); **Data connectors configure fully as-code** via the Intercom API (`PATCH /data_connectors/{id}`, pushed by `fin/scripts/push-connectors.py`); Guidance creates via CLI; Workflows round-trip (minus UI-only steps). **UI-only** (no API): Fin Identity avatar, Outbound Series, guidance delete/update, `handoff_to_salesforce_case` workflow step.

## Backend — Salesforce
- **Org:** `WhatsAppSF` = `trailsignup-2bece91ce034db.my.salesforce.com` (Org Id `00DgK00000ilhHvUAI`, Dev org). API 68.0. *(Changed 2026-12-06 from `sfh`/orgfarm per user.)*
- **Contract:** custom **Apex REST** at `/services/apexrest/finloan/v1/*` (new namespace; never touches existing `sfh/v1` challenge APIs). JSON bodies, structured `{ "error": { "code", "message", "details" } }` error shape (mirrors the challenge convention). **Sales ops:** identify/simulate/negotiate/bank-data/formalize/status/followup. **Collection ops (2026-12-08):** debt-status/simulate-settlement/negotiate-acordo/formalize-acordo/collection-status/collection-followup (`FinLoanCollectionCore` mock, seed-by-CPF; overdue cohort controllable by CPF last digit).
- **Mode:** **mock test APIs** — the mock core-banking adapter returns mock data and never mutates real records; `identify` accepts **any CPF** (incl. all-zeros `000000000000`), and returns a **random available-products set per scenario**; swappable per bank for real APIs later.
- **Tooling:** Salesforce CLI (`sf`), SFDX project under `salesforce/`, a `finloan` deploy+seed helper script (modeled on the challenge `sfh` installer).

## Config & portability
- Per-bank **YAML** under `fin/config/banks/<bank>.yaml` (`_template.yaml` + `reference-inss.yaml`).
- Dimensions: products & convênios, rate/ladder tables, branding/Identity, mandatory compliance text, backend endpoints, locale/language, channel.
- Render/push scripts under `fin/scripts/` (always `--dry-run` previewed before any `upload`/`publish`).

## Repo & conventions
- Git-versioned. Language of the reference agent content: **pt-BR**; code/comments/docs: English.
- Reference patterns adopted from `fin-bootcamp` skills (`procedure-lab`) and the challenge `salesforce/` DX layout — **read-only reference**, not edited or executed.
- Determinism principle: **LLM for language judgment only; money/ladder/link/status always server-side.**

## Source of reference (read-only)
- Agentforce **Dayane 3.1 Reloaded** (`daycoval-sandbox`, `Dayane_3_1_Reloaded_v70`) — architecture/funnel reference only; not a dependency.
