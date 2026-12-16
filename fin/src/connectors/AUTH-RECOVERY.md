# Fin → Salesforce connector AUTH RECOVERY runbook

**Read this whenever a data connector fails to authenticate to Salesforce** (the Preview gives a
wrong / "em dia" / generic answer because the connector call failed). This is the canonical procedure —
follow it every time instead of re-diagnosing from scratch.

## 1. Confirm the symptom (don't guess — pull the trace)
```bash
# find the connector id:  fin fin data-connectors list   (or the ids in §5)
intercom api "/data_connectors/<id>/execution_results?per_page=5" --json
```
Look for: `"success": false, "http_status": 401, "error_type": "token_refresh_error",`
`"error_message": "Token refresh failed (triggered by HTTP 401). Bad Request"`.
That = the shared **Intercom→Salesforce OAuth auth token stopped refreshing** (the CPF/inputs are fine;
the call fails at the token step, ~150 ms, before reaching Salesforce). Supporting checks:
```bash
intercom auth-tokens list            # the shared Salesforce OAuth token (this project: id 42953)
intercom auth doctor                 # confirms the CLI token's scope (Fin + connectors, NOT credentials)
```

## 2. Root cause (documented 2026-12-08)
- Intercom stores ONE Salesforce **OAuth** auth token (authorization_code + refresh); Intercom auto-refreshes
  it. When the stored refresh/secret goes stale, refresh fails → every connector using it 401s.
- A fully headless **permanent** fix is **not possible**: (a) OAuth authorize is interactive by design;
  (b) the Intercom CLI/API token is `permission_denied` on creating/modifying auth **credentials**
  (`POST /auth_tokens` → permission_denied); (c) Intercom has **no self-refreshing token** for generic
  custom actions; (d) a Salesforce **client-credentials** access token **expires** (~30 min–session) so it
  can't be stored statically. (Sources: Salesforce Help "Client Credentials with Client Secret Flow"; Intercom's
  own Fin over its docs.)

## 3a. HEADLESS workaround (immediate — use for demos/recording)
Mints a fresh token from the **ECA client-credentials** app (`fin/.secrets/finloan-eca.txt`, gitignored) and
injects it as a Bearer header on the connectors (clears `token_ids`). **NON-PERMANENT** — the token expires
(~session); **re-run right before recording**.
```bash
python3 fin/scripts/inject-eca-auth.py --dry-run --name-prefix "Fin Collection"   # preview
python3 fin/scripts/inject-eca-auth.py --name-prefix "Fin Collection"             # inject (collection only)
python3 fin/scripts/inject-eca-auth.py                                            # inject all "Fin " connectors
```
The token value is never printed or committed. Confirm each connector returns `state=live authHeader=injected`.

## 3b. PERMANENT fix (one-time UI — the durable path)
1. Intercom → **Settings → Authentication tokens** → open **"Salesforce - Production - 00DgK00000ilhHvUAI"**
   (id 42953) → **Reconnect / Re-authenticate** → log in to the `trailsignup` org → save.
   - For durability, back it with a connected app whose refresh-token policy = **"valid until revoked"** and a
     **non-expiring client secret** (scopes `api` + `refresh_token`/offline). Then Intercom auto-refreshes forever.
2. Point the connectors back at the token (undo the headless header):
```bash
python3 fin/scripts/inject-eca-auth.py --restore "Salesforce - Production"        # collection + prefix as needed
python3 fin/scripts/push-connectors.py                                            # or re-push full as-code config
```

## 4. Verify (real data, not a guess)
Send ONE Preview message (Testing-as a real user + "access and update real data"), CPF `00000000006`, then:
```bash
intercom api "/data_connectors/720357/execution_results?per_page=1" --json       # expect success:true http:200
```
Or hit the endpoint directly with a freshly-minted token to prove backend+contract (see `AUTH-SETUP.md`).

## 5. Key facts
- Backend base: `https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1/`
- Shared SF OAuth auth token: **id 42953** ("Salesforce - Production - 00DgK00000ilhHvUAI").
- ECA client-credentials creds: `fin/.secrets/finloan-eca.txt` (gitignored; `client_id`/`client_secret`/`token_url`).
- Collection connector ids: debt-status 720357 · simulate-settlement 720359 · negotiate-acordo 720361 ·
  formalize-acordo 720363 · collection-status 720365 · collection-followup 720367.
- Sales connector ids: 714977/714979/714981/714983/714985/714987/714989.
- The versioned `push-connectors.py` always uses `token_ids` (the permanent path); the header-injection is a
  runtime-only override, never committed.
