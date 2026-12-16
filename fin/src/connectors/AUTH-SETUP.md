# Fin → trailsignup Salesforce auth — ✅ DONE as-code (External Client App)

**Status: deployed + verified (2026-12-07).** No Salesforce UI needed — the ECA set client-credentials auth
headlessly (classic Connected Apps can't). Pattern + reproduce: `salesforce/docs/eca-finloan-auth/README.md`.

## What exists
- **External Client App `FinLoan_Intercom_ECA`** in trailsignup — client-credentials flow, Run-As the admin,
  scope `api`. Verified: token mint OK, and `finloan/v1/identify` returns **HTTP 200** with a Bearer token.
- Credentials (`client_id` / `client_secret`) in **`fin/.secrets/finloan-eca.txt`** (gitignored — never commit).
- `FinLoan_Api_Access` permission set exists (assign it to a non-admin Run-As user if you switch off admin).

## The only remaining auth step — wire the 7 Intercom connectors
Set each connector's Authentication = **OAuth 2.0 client-credentials**:
- **Token URL:** `https://trailsignup-2bece91ce034db.my.salesforce.com/services/oauth2/token`
- **Grant type:** `client_credentials`
- **client_id / client_secret:** from `fin/.secrets/finloan-eca.txt`
- **Base URL:** `https://trailsignup-2bece91ce034db.my.salesforce.com` + `/services/apexrest/finloan/v1/<op>`

Intercom mints + refreshes the Bearer token automatically. If its UI only accepts a static token, paste a
freshly-minted Bearer (below) — but prefer client-credentials so it auto-refreshes.

## Verify (already passing)
```bash
cd <repo root>
KEY=$(grep '^client_id:' fin/.secrets/finloan-eca.txt | awk '{print $2}')
SECRET=$(grep '^client_secret:' fin/.secrets/finloan-eca.txt | awk '{print $2}')
TOK=$(curl -s -X POST "https://trailsignup-2bece91ce034db.my.salesforce.com/services/oauth2/token" \
  -d grant_type=client_credentials -d client_id="$KEY" -d client_secret="$SECRET" \
  | python3 -c "import sys,json;print(json.load(sys.stdin)['access_token'])")
curl -s --oauth2-bearer "$TOK" -X POST \
  "https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1/identify" \
  -H "Content-Type: application/json" --data '{"cpf":"00000000009"}'   # → 200 + identity JSON
```
