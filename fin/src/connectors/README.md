# Fin Loan — Data Connectors

Maps each backend operation (`salesforce/API-CONTRACT.md`) to a Fin **data connector**. Specs live in [`connectors.yaml`](./connectors.yaml).

## Important: connectors are NOT fully CLI-as-code
`fin fin data-connectors create --name "<name>"` creates only a **named draft** and returns a
`web_url`. The **request (URL/method/body), inputs, outputs, and auth are finished in the Intercom UI**.
So `connectors.yaml` is the **blueprint** for that UI step and the portable record — not a CLI upload.

## Auth & target org (resolved 2026-12-06)
- **Backend org = `trailsignup-2bece91ce034db`** (kept; the local CLI alias "WhatsAppSF" is only a label, not a WhatsApp dependency). **Channel = Fin Messenger.**
- Fin's existing Salesforce connection (the one the **case** connectors use via `{{salesforce.base_url}}` + `token_ids`) most likely targets the **challenge org** (orgfarm `sfh`), **not** trailsignup. So the Fin Loan connectors need their own **Fin→trailsignup Salesforce auth**.

Set this up in the Intercom UI (per the user):
- **Preferred:** add a Salesforce OAuth connection pointing at **trailsignup** and attach its token (same mechanism as the case connectors), so `{{salesforce.base_url}}` resolves to trailsignup.
- **Alternative:** set each connector's URL to the **absolute** trailsignup URL (`https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1/<op>`) and attach a Salesforce credential for trailsignup.
- A **durable** token needs OAuth (e.g. a **Connected App in trailsignup** with client-credentials). Ask me to build that Connected App as-code if you want it.
- **Do NOT re-point the existing connection** — it would break the case connectors.

## Finish procedure (per connector)
1. `fin fin data-connectors create --name "Fin Loan — <Operation>"` → open the returned `web_url`.
2. In the UI, set **Method/URL/Body**, **Data inputs**, and **Response fields** from `connectors.yaml`.
3. Attach the **Salesforce OAuth connection/token** (same one the case connectors use, if it targets WhatsAppSF).
4. Save, then **publish/activate**.
5. Record the live definition back into the repo: `fin fin data-connectors get <id> --json` → commit.

## Verify
Run the connector from a test Procedure or a simulation; confirm it returns the mapped fields (e.g. `identify`
→ `isValidCPF`, `availableProducts`). Then add a **Condition step on `error.code`** after each connector call
(Fin best practice) in the Phase-3 Procedures.

## Draft IDs (created 2026-12-06, in workspace `zwj8r20o`)
Finish each at `https://app.intercom.com/a/apps/zwj8r20o/settings/app-settings/custom-actions/<id>`.

| Operation | Draft id |
|---|---|
| identify | 714977 |
| simulate | 714979 |
| negotiate | 714981 |
| bank-data | 714983 |
| formalize | 714985 |
| status | 714987 |
| followup | 714989 |

