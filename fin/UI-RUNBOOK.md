# Fin Loan — Go-Live UI Runbook (workspace zwj8r20o)

## STATUS (2026-12-07) — most of this is already DONE via CLI/API
- **A auth** ✅ (ECA + the `Salesforce - Production` token `42953`)
- **B connectors** ✅ all 7 configured + **published live** via `fin/scripts/push-connectors.py`
- **C procedures** ✅ all 4 **published** (`fin fin procedures publish`)
- **D guidance** ✅ persona/tone (`490633`) + **E escalation** (`490634`) created **live** (`fin fin guidance create`)
- **F follow-up Series** ⚠️ **UI-only — no API** (`/series`, `/outbound` 404). The one remaining manual step (section F).
- Optional, not required: a Fin **Identity** (header avatar/name — cosmetic, UI-only) and an escalation **routing Workflow** to a specific team (needs your team ids; default handover already works).

**The agent is live-testable now.** The sections below are the original walkthrough / reference.

Order matters: **A (Salesforce auth) → B (connectors) → C (publish procedures) → D (Identity/Guidance) → E (escalation) → F (Series) → G (go-live check)**. Specs referenced: `fin/src/connectors/connectors.yaml`, `fin/src/connectors/AUTH-SETUP.md`, `fin/src/engagement/*`, `fin/testing/robustness-battery.md`.

---
## A. Salesforce auth — ✅ DONE as-code (nothing to do here)
Already deployed + verified (2026-12-07): the **External Client App `FinLoan_Intercom_ECA`** gives Intercom
headless **client-credentials** auth to trailsignup (token scope `api`; `finloan/v1/identify` returns 200).
**No Salesforce UI step.** Credentials are in **`fin/.secrets/finloan-eca.txt`** (gitignored). Full detail:
`salesforce/docs/eca-finloan-auth/README.md` and `fin/src/connectors/AUTH-SETUP.md`.

You'll use its `client_id` / `client_secret` in Part B (connector auth).

---
## B. Intercom — finish the 7 data connectors
Open each by URL (or **Settings → Integrations → Custom actions**):

| Connector | Open at |
|---|---|
| Identify customer | …/custom-actions/714977 |
| Simulate offers | …/custom-actions/714979 |
| Negotiate refin ladder | …/custom-actions/714981 |
| Save bank data | …/custom-actions/714983 |
| Arm formalization | …/custom-actions/714985 |
| Proposal status | …/custom-actions/714987 |
| Save follow-up | …/custom-actions/714989 |

(Base: `https://app.intercom.com/a/apps/zwj8r20o/settings/app-settings/custom-actions/<id>`)

For **each** connector, fill from `connectors.yaml` (example = identify):
1. **Request** → Method **POST**, URL `https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1/identify`.
2. **Headers** → `Content-Type: application/json`.
3. **Authentication** → add auth to trailsignup. Recommended: an **OAuth2 / client-credentials** connection using **Token URL** `https://trailsignup-2bece91ce034db.my.salesforce.com/services/oauth2/token` + the **Consumer Key/Secret** from step A. If the UI only lets you add a header, add `Authorization: Bearer <access_token>` from step A5 (note: a pasted token expires — use the OAuth option for durability). Reuse the same auth/connection on all 7.
4. **Data inputs** → add each `inputs:` entry (name, type, required, description).
5. **Body** → the JSON from the spec, e.g. `{ "cpf": "{{cpf}}" }`.
6. **Response fields** → add each `outputs:` path (e.g. `isValidCPF`, `availableProducts`, `eligibility.margem`).
7. **Save**, then **Publish/Enable** the action.
8. Repeat for the other 6 (URL suffix + body + inputs/outputs per `connectors.yaml`).
9. **Smoke test:** use the action's **Test/Run** with `cpf = 00000000009` (that CPF has refin in the mock) → expect a 200 with `availableProducts`.

> Tip: add a **Condition** step after each connector call in the procedure to handle `error.code` (we'll see this in Fin's procedure editor).

---
## C. Publish the 4 procedures
Fastest from your terminal:
```bash
fin fin procedures publish 2255798   # Credit Sales
fin fin procedures publish 2255799   # FAQ
fin fin procedures publish 2255800   # Status e acompanhamento
fin fin procedures publish 2255801   # Fora de escopo e encerramento
fin fin procedures versions 2255798  # confirm which version is live
```
Or in Intercom: **Fin → Procedures**, open each, click **Publish**. (If a procedure flags an unknown action, the matching connector in B isn't published yet.)

---
## D. Fin Identity & Guidance (from `config/banks/reference-inss.yaml`)
1. **Identity:** Intercom **Settings → AI Agent / Fin → Fin Identities** (or Personas) → create/edit → name **Dayane**, set avatar, attach to your audience/brand.
2. **Tone & length:** **Train → Guidance → Basics** → Tone **Friendly**, answer length **Concise/Standard**, language **Portuguese (pt-BR)**.
3. (Optional) add any product/policy **Guidance** snippets under Train → Guidance.

---
## E. Escalation (Phase 5 — `fin/src/engagement/escalation.yaml`)
1. **Escalation guidance/rules:** Intercom **Fin → Escalation** (or Settings → Fin → Handover) → add the natural-language guidance and the hard-trigger rules (atendente, reclamação, portabilidade, jurídico/regulatório, fraude, risco de vida).
2. **Routing workflow:** **Automation → Workflows → New** → trigger on handover / "Let Fin handle" → **branch** on issue type → route regulatório/jurídico/fraude/risco to a **priority queue**, else to your default human team.
3. **De-fuse (important):** make sure a recoverable error or a customer *correction* does **not** trigger escalation.

---
## F. Follow-up Series (Phase 5 — `fin/src/engagement/followup-series.yaml`)
1. **Outbound → Series → New Series.**
2. Audience: customers with an open journey (not opted out). Add the per-stage steps/waits/messages from the spec (entrada/CPF → simulação → dados → formalização → anuência).
3. **Stop rules:** exit the Series when `status = optout` or `status = convertido` (the *Save follow-up* connector writes these).

---
## G. Go-live check → then call me for Phase 6
- Connectors published + test-返回 200; procedures live (`versions` shows the published one); Identity/Guidance set; escalation + Series on.
- Open **Fin Messenger** (preview/test) and send "Quero simular um empréstimo" with CPF `00000000009`.
- Then ping me and we run the **30-scenario robustness battery** (`fin/testing/robustness-battery.md`) together to the 0-hard-flags gate.
