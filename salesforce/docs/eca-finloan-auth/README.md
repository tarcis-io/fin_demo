# FinLoan — Fin → Salesforce auth via External Client App (headless, no UI)

**Status: DEPLOYED + VERIFIED in `trailsignup-2bece91ce034db` (2026-12-07).**
Client-credentials token returns scope `api`; a Bearer call to `/services/apexrest/finloan/v1/identify`
returns **HTTP 200**. Pattern adapted from `WhatsappSF/docs/eca-agentforce-auth/`.

Real `consumerKey`/`consumerSecret` live in `fin/.secrets/finloan-eca.txt` (gitignored) + the org — **never committed**.

## Why an ECA (not the classic Connected App)
A classic `ConnectedApp` can't set the client-credentials **Run-As user** or let you **supply the consumer
secret** via CLI (both UI-only). The External Client App framework does both headlessly, so there is **no
Salesforce UI step**.

## Components (redacted — fill key/secret, deploy from a dir OUTSIDE git)
```
externalClientApps/FinLoan_Intercom_ECA.eca-meta.xml          → ExternalClientApplication (label, Local, isProtected=false)
extlClntAppOauthSettings/…ecaOauth-meta.xml                   → scopes: Api, RefreshToken
extlClntAppGlobalOauthSets/…ecaGlblOauth-meta.xml            → isClientCredentialsFlowEnabled=true, isNamedUserJwtEnabled=false,
                                                                consumerKey/consumerSecret (SUPPLIED), shouldRotate*=true
extlClntAppOauthPolicies/…ecaOauthPlcy-meta.xml              → clientCredentialsFlowUser=trailsignup.2bece91ce034db@salesforce.com,
                                                                permittedUsersPolicyType=AdminApprovedPreAuthorized,
                                                                commaSeparatedProfile=System Administrator
```

## Deploy + verify (reproduce / for another bank's org)
```bash
KEY=$(openssl rand -hex 30); SECRET=$(openssl rand -hex 30)   # 60 chars (max is 64!)
# write the 4 files with $KEY/$SECRET into a TEMP sfdx project OUTSIDE git, then:
sf project deploy start --source-dir force-app -o <ORG_ALIAS> --ignore-warnings
curl -s -X POST "https://<my-domain>.my.salesforce.com/services/oauth2/token" \
  -d grant_type=client_credentials -d client_id="$KEY" -d client_secret="$SECRET"   # → access_token, scope api
```

## Gotchas (learned here)
1. **consumerKey/Secret max = 64 chars** — `openssl rand -hex 30` (60) is safe; `hex 40` (80) fails.
2. `permittedUsersPolicyType=AdminApprovedPreAuthorized` needs the Run-As user's **profile** pre-authorized via
   `<commaSeparatedProfile>` (here `System Administrator`) or a permission set — else `invalid_app_access`.
3. Deploy the `ExtlClntAppGlobalOauthSettings` (with secret) **from outside source control**; never commit it.
4. Supersedes the classic `ConnectedApp FinLoan_Intercom` (removed from the repo; the org copy is harmless and can be deleted in Setup).

## Intercom side
Plug `client_id` + `client_secret` (from `fin/.secrets/finloan-eca.txt`) into each connector's auth as
**client-credentials**, token URL `https://trailsignup-2bece91ce034db.my.salesforce.com/services/oauth2/token`.
