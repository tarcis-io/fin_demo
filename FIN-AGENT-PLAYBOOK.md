# Fin AI Agent + Salesforce — Build Playbook (for any Claude Code session)

> **Purpose.** A self-contained, battle-tested guide for building an **Intercom Fin AI Agent as-code**, wired to a
> **Salesforce** backend, driven entirely from the terminal with `@intercom/cli`. Everything here was **proven
> live** while building FinLoanAgent (sales agent + collection/renegotiation agent, 2026-12). Where something is
> **not possible headlessly**, it says so and gives the workaround.
>
> **Audience.** Any Claude Code instance starting a new Fin project. Read top to bottom once, then use §13
> (troubleshooting) and §14 (checklists) as lookup tables.
>
> **Verified against:** `@intercom/cli` 0.18.x, Node 22, Intercom workspace in US region, Salesforce Developer
> Edition org (API 68.0), `sf` CLI. Re-verify anything version-sensitive before relying on it (§15).

---

## 0. TL;DR — what is and isn't possible from the CLI

| Capability | Headless/CLI? | How |
|---|---|---|
| Connect CLI to workspace | ✅ | Developer Hub token via **stdin** |
| Procedures (create/update/publish) | ✅ full YAML as-code | `fin fin procedures get/upload/publish/versions` |
| Data connectors (config + publish) | ✅ via REST | `fin fin data-connectors create` (name-only draft) + `PATCH /data_connectors/{id}` |
| Connector auth (Salesforce) | ⚠️ partial | Attach an **existing** auth token by id; *creating/refreshing* tokens is UI-only. Headless workaround = inject a Bearer header (non-permanent) |
| Guidance | ⚠️ create only | `fin fin guidance create`; edit/delete = UI |
| Workflows | ⚠️ round-trip, minus some steps | `fin fin workflows get/upload`; steps like `handoff_to_salesforce_case` are UI-only |
| Inactivity follow-up | ✅ (uniform timer only) | workflow `fin` step settings |
| Outbound Series, Fin Identity avatar | ❌ UI-only | no API (`/series`, `/identities`, `/personas` all 404) |
| Real-data test | ✅ via **Preview** (UI) + extract via API | Preview + `conversations get` + `execution_results` |
| Mocked test | ✅ | `fin fin simulations …` (**mocks connectors**) |
| Turn Fin on workspace-wide | ⛔ **NEVER** | `fin fin enable` / `intercom deploy --enable` are forbidden |

---

## 1. Mental model: Fin is NOT Agentforce

Fin is a **single agent**. There is no SOMA/orchestrator, no topics-with-planners, no Agent Script.
Map a multi-stage funnel like this:

| Concept (source design) | Fin building block |
|---|---|
| Funnel stage / topic | **Procedure** (YAML) — one per stage; sub-procedures are parent-local helpers |
| Intent routing | Procedure `positive_triggers` / `negative_triggers` / `trigger_description` |
| Soft tone / policy | **Guidance** (categories: `tone`, `clarification`, `content`, `spam_detection`, `other`, …) |
| Mandatory / compliance wording | **Procedure instructions**, *not* Guidance (guidance is advisory) |
| Hard gate (eligibility, "never claim paid without a check") | **Code condition** step or a backend-enforced rule; plus an explicit instruction |
| Backend call | **Data connector** (custom action, HTTP) |
| Deterministic triage/routing | **Workflow** |
| Branding / persona | **Fin Identity** (UI) + `agent_name` token in procedures |

**Design principle that worked:** *LLM for language judgment only; money, rates, dates, links, status and any
correctness-critical value come from the backend, and the agent merely echoes them.* Never let the LLM compute
amounts or invent ids.

**Reasoning-first, escalate to determinism only on a tested failure.** Write the procedure in natural language,
test it, and add hard gates only where a test shows the model drifting. Don't stack gates on gates (the agent
becomes robotic and non-happy paths break).

---

## 2. Prerequisites & connecting the CLI

1. `node --version` ≥ **20.6**. `npm install -g @intercom/cli` → installs two identical binaries: `intercom` and `fin`.
2. The **user** creates an access token in **Developer Hub**
   (`https://app.intercom.com/a/apps/<APP_ID>/developer-hub`). Claude cannot create it.
3. Authenticate with the token on **stdin** (never as an argument, never written to a file/log/memory/git):
   ```bash
   printf '%s\n' "$TOKEN" | intercom auth login --with-token
   # or have the user type:  ! intercom auth login --with-token   (and paste)
   ```
   Stored in the macOS keychain (service `intercom-cli`). Alternative: `export INTERCOM_TOKEN=…`.
4. Verify: `intercom auth status` → JSON with `app_id` + `workspace_name`. **Confirm the `app_id` is the workspace
   the user named** before touching anything.
5. `intercom auth doctor` shows token **scopes**. Expect Fin + data-connector scopes but **NOT** credential
   management (see §6).
6. Optional MCP: `claude mcp add --transport http intercom https://mcp.intercom.com/mcp` (US; EU =
   `mcp.eu.intercom.com`; AU unsupported). The user completes OAuth via `/mcp` and picks the workspace.
   The CLI is enough for everything in this playbook.

**If a token is ever pasted in chat → tell the user to rotate it afterwards.**

### Safe-by-default ladder
1. Read-only first: `fin fin procedures list`, `guidance list`, `workflows list`, `attributes list`,
   `audiences list`, `simulations list <procedure_id>`, `fin fin manifest`, `fin fin data-connectors list`.
2. Any write (`upload`, `publish`, `create`, PATCH, `simulations run`) **only on explicit approval**, previewed with
   `--dry-run` first.
3. Add `--dry-run` / `--verbose` to any `fin fin …` command to see the exact HTTP endpoint it calls.

---

## 3. `intercom api` — the generic REST passthrough

Works like `gh api`. Base host `https://api.intercom.io`.

```bash
intercom api /data_connectors?per_page=50                    # GET
intercom api /data_connectors/123 -X PATCH --input body.json # JSON body from file
cat body.json | intercom api /data_connectors/123 -X PATCH --input -
intercom api /auth_tokens                                    # list auth tokens {id,name}
intercom api "/data_connectors/123/execution_results?per_page=5" --json
intercom api /x --dry-run                                    # print request, don't send
```
Flags: `-X METHOD`, `-f k=v` (string; implies POST), `-F k=v` (typed/JSON), `--input <file|->`, `-H`, `--dry-run`,
`--verbose`, `--json`.

> **Probing tip:** to discover whether an endpoint exists, `--dry-run` doesn't help (it never hits the server).
> Issue a real **GET**; a 404 means "no such API" (that is how we established Outbound Series, Identities,
> Personas and global inactivity settings have no API).

---

## 4. Repository layout that scaled (copy it)

```
constitution/            mission / tech-stack / roadmap / diagram  (user-owned spec — Claude reads, doesn't edit)
feature/<date>-<slug>/   specification.md / implementation.md / validation.md per feature
fin/
  src/procedures/*.yaml  procedures (templated with {{tokens}})
  src/connectors/        connectors.yaml (blueprint) + AUTH-SETUP.md + AUTH-RECOVERY.md
  src/workflows/*.yaml   round-trippable workflows (minus UI-only steps)
  src/engagement/        escalation + follow-up specs
  config/banks/          _template.yaml + one YAML per tenant/bank  (per-tenant tokens)
  scripts/               render.py, push-connectors.py, inject-eca-auth.py, extract-sim-results.py
  testing/               sim sets, robustness battery, preview runbook, results/
  .secrets/              GITIGNORED (client id/secret)
  .rendered/             GITIGNORED (render output)
salesforce/              SFDX project: Apex REST backend + tests + permission set
```
`.gitignore` must cover: `*.env`, `*token*`, `*secret*`, `**/credentials*.json`, `fin/.secrets/`, `fin/.rendered/`,
`salesforce/.sf*`, `node_modules/`.

**Portability pattern:** procedures contain `{{agent_name}}`-style tokens; `render.py <bank>` substitutes values
from `config/banks/<bank>.yaml` into `fin/.rendered/<bank>/…`, **exits non-zero if any placeholder is
unresolved** (doubles as a pre-upload gate). Proof of portability = render two banks and `diff` → only the
tokenised lines differ. Stdlib-only (pyyaml is often absent; validate YAML locally with `ruby -ryaml -e 'YAML.load_file(ARGV[0])' file`).

---

## 5. Procedures (the funnel engine)

### Commands
```bash
fin fin procedures list
fin fin procedures get <id> [out.yaml]
fin fin procedures upload <file.yaml> [--note "…"] [--verify]   # creates/updates a DRAFT; no dry-run; --verify checks round-trip
fin fin procedures publish <id>
fin fin procedures versions <id>
```

### YAML schema (proven)
```yaml
name: "My — Procedure name"
state: draft            # DROP this line when updating a LIVE procedure (see gotchas)
positive_triggers: ["Qual o status da minha proposta?", "..."]
negative_triggers: ["Quero simular um novo empréstimo"]
trigger_description: >-
  When this procedure should fire, in natural language.
targeting:
  channels: [all_channels]          # only all_channels + existing audiences are valid
agentic_switch: false
temporary_attributes: {}
categories: [routing]
procedure:
  main:
    - >-
      Instruction text. Call a connector with <use action="Connector Name" />.
      Read an attribute with <read attr="funnel_stage" type="attribute" />.
    - decide:
        - if: >-
            natural-language condition
          then: >-
            what to do. <escalate />
```
Inline tags: `<use action="NAME"/>`, `<read attr="…" type="attribute"/>`, `<escalate/>`.
Action names in `<use>` must match the **connector name exactly**.

### Rules that held up
- **New file: omit `id`.** The first upload creates it and returns the id. **To update an existing procedure,
  include its `id`.**
- **Updating a LIVE procedure: delete the `state:` line.** Uploading `state: draft` over a live procedure errors
  `cannot transition to draft`.
- Upload creates a **draft**; nothing changes for customers until `publish`.
- Publish **after** the connectors it references are live.
- Write procedure prose in the customer's language (here pt-BR); keep code/comments/docs in English.
- Put values the agent must echo ("valor da parcela", link, status) behind a connector call and say *"use exactly
  what the connector returned; never compute or invent"*.
- Encode **golden rules** explicitly (e.g. "never say signed/paid/regularized without calling the status
  connector in this turn").
- **De-fuse escalation:** a *recoverable* error or a *user correction* must **never** route to `<escalate/>`
  (a prior Agentforce incident: an error → escalate → bot left → dead session). Escalate only for explicit
  human request, complaint, or legal/regulatory/risk topics.

---

## 6. Data connectors (custom actions) — fully as-code via REST

### Lifecycle
1. **Create (name-only draft):** `fin fin data-connectors create --name "My — Op"` → `POST /fin-sdk/data-connectors {name}`
   (returns an id + `web_url`). *Nothing else can be set on create.*
2. **Configure + publish:** `PATCH /data_connectors/{id}` — only provided fields change.
3. List/get/versions: `GET /data_connectors?per_page=50`, `GET /data_connectors/{id}`, `GET /data_connectors/{id}/versions`.
4. Delete: drafts only.

### PATCH body (proven shape)
```json
{
  "http_method": "post",
  "url": "https://<org>.my.salesforce.com/services/apexrest/<ns>/v1/identify",
  "body": "{ \"cpf\": \"{{cpf}}\" }",
  "headers": [{"name": "Content-Type", "value": "application/json"}],
  "data_inputs": [{"name": "cpf", "type": "string", "required": true, "description": "…"}],
  "token_ids": ["<auth token id>"],
  "bypass_authentication": true,
  "direct_fin_usage": true,
  "data_transformation_type": "full_access",
  "state": "live"
}
```
- `body` is a **JSON string**, not an object.
- Use an **absolute** Salesforce URL + `token_ids`. Avoid `{{salesforce.base_url}}` — it resolves to whichever org
  the workspace's built-in Salesforce connection points at (cross-org ambiguity).
- `data_transformation_type: "full_access"` ⇒ Fin receives the **whole** response, so you do **not** need
  `response_fields`. (`response_fields` do **not** persist via plain PATCH anyway — they are captured from a UI
  test-run. `redacted_access` is the mode that requires them.)
- **Optional numeric input:** put it in the body as a **quoted string** (`"stepIndex":"{{stepIndex}}"`) so a blank
  value still yields valid JSON; parse server-side.
- There is **no connector test/execute endpoint** (all variants 404). You prove a connector by running a real
  Preview and reading `execution_results` (§9).
- Naming: connector name = what `<use action="…">` references. Prefix per agent (`Fin Loan —`, `Fin Collection —`)
  so scripts can target a family (`--name-prefix`).

### As-code pusher
`fin/scripts/push-connectors.py` reads `connectors.yaml`, matches Fin connectors **by name**, PATCHes the config,
and publishes. Always run with a dry-run first; always uses `token_ids` (the permanent auth path).

> **Original misconception to avoid:** early docs in this repo claimed connectors were "UI-only". That was wrong —
> only *creation of the name* is a separate step; everything else is PATCH-able.

---

## 7. Authentication Fin → Salesforce (the part that breaks)

### 7.1 Two auth mechanisms
| Mechanism | Use | Durable? |
|---|---|---|
| **Intercom Auth Token (OAuth, Salesforce)** — Settings → Authentication tokens → Add token → **Salesforce** | The path for connectors (`token_ids:["<id>"]`) | ✅ if the refresh policy is right |
| **External Client App (ECA), client-credentials** | Headless token minting for tests/CI and as an injectable Bearer workaround | ❌ access token expires (~30 min–session) |

- Pick **"Salesforce"** (not "Salesforce Sandbox") for a Developer-Edition/`*.my.salesforce.com` org. Sandbox =
  `*.sandbox.my.salesforce.com` / `test.salesforce.com`.
- List tokens: `intercom auth-tokens list` or `intercom api /auth_tokens`.

### 7.2 Building the ECA (fully metadata-deployable)
Metadata types: `ExternalClientApplication`, `ExtlClntAppOauthSettings` (scopes `Api`, `RefreshToken`),
`ExtlClntAppGlobalOauthSettings` (`isClientCredentialsFlowEnabled: true`, **supply your own**
`consumerKey`/`consumerSecret` with `shouldRotate*: true`), `ExtlClntAppOauthConfigurablePolicies`
(`clientCredentialsFlowUser` = run-as user; `permittedUsersPolicyType: AdminApprovedPreAuthorized` +
`commaSeparatedProfile`).

Gotchas:
- Consumer key/secret **max 64 chars** → `openssl rand -hex 30`. Longer fails deploy.
- `AdminApprovedPreAuthorized` needs the run-as user's **profile** in `<commaSeparatedProfile>`.
- Deploy **from a temp directory outside git** with `sf project deploy start --ignore-warnings`; never commit the
  secret. Keep key/secret in `fin/.secrets/*.txt` (gitignored).
- Classic `ConnectedApp` **cannot** set run-as/secret via CLI (UI-only) → use ECA.
- Grant the run-as user access to your Apex REST classes with a **permission set** (`classAccesses`), or you get
  `INSUFFICIENT_ACCESS` / 403 / "class not accessible".
- Token: `POST {instanceUrl}/services/oauth2/token` with `grant_type=client_credentials`.
- Verify with `curl --oauth2-bearer "$TOKEN" …` (avoids header mangling when the token contains `!`).

### 7.3 ⚠️ The recurring failure: `401 token_refresh_error`
**Symptom:** connector returns `success:false http:401 error_type:token_refresh_error "Token refresh failed (Bad
Request)"`. In the Preview the agent then gives **wrong/generic/"em dia"/"no data" answers** — the failure is silent
to the customer.

**Diagnose (don't guess):**
```bash
intercom api "/data_connectors/<id>/execution_results?per_page=5" --json
```
If the failure is at the token step (~150 ms, never reached Salesforce), inputs are fine; the stored OAuth token's
refresh went stale.

**Why a permanent headless fix is impossible** (all verified):
1. OAuth authorization is interactive by design.
2. The CLI/API token is `permission_denied` on `POST /auth_tokens` (can't create/modify credentials — `intercom auth doctor`).
3. `auth-tokens update` can't change a credential value.
4. Intercom has no self-refreshing token for generic custom actions.
5. A client-credentials access token expires, so it can't be stored statically.

**Headless workaround (demo-grade, lasts ~session):** mint a fresh ECA token and **PATCH it as an
`Authorization: Bearer <tok>` header** onto each connector with `token_ids: []` + `bypass_authentication: true`.
Script: `fin/scripts/inject-eca-auth.py` (`--dry-run`, `--name-prefix "Fin Collection"`, `--restore "<token name>"`).
**Re-run right before any live demo/recording.** Never print/commit the token.

**Permanent fix (one-time UI):** Settings → Authentication tokens → reconnect the Salesforce OAuth token, backed by a
connected app whose refresh-token policy is **"valid until revoked"** with a non-expiring secret (scopes `api` +
`refresh_token`). Then restore: `python3 fin/scripts/inject-eca-auth.py --restore "<token name>"` or re-run
`push-connectors.py`.

**Rule:** the versioned `push-connectors.py` always uses `token_ids`; header injection is a runtime-only override and
must never be committed.

---

## 8. Guidance, workflows, inactivity follow-up

### Guidance
```bash
fin fin guidance list
fin fin guidance create -f title="…" -f prompt="…" -f category=tone
```
- Categories: `tone`, `clarification`, `content`, `spam_detection`, `other`, `copilot`, `voice_*`.
- **No CLI update/delete; PATCH/PUT/DELETE on `/fin-sdk/guidance/{id}` is permission-blocked.** Fix a bad guidance
  in the UI. **Therefore draft guidance carefully — you can't iterate on it from the CLI.** Create sparingly.
- Guidance is soft. Anything mandatory goes in procedure instructions.

### Workflows
```bash
fin fin workflows list|get <id>|upload <file>|enable
```
- `upload` **rejects** any workflow containing a `handoff_to_salesforce_case` step ("edit in the workflow
  builder"). To edit via CLI, rebuild the workflow **without** that step; the step itself is UI-only.
- Never use `fin fin workflows enable`/`fin fin enable` without explicit approval — it can turn Fin on for real
  traffic.

### Inactivity follow-up (re-engage silent users at any funnel stage)
In the workflow's `fin` step settings:
```yaml
use_fin_inactivity_settings: false
inactivity_timer: 300                 # seconds — the ONE cadence knob
auto_close_follow_up_messages:
  - blocks:
      - type: paragraph
        text: "Ainda está por aí? …"
```
- Each item needs `blocks:[{type:paragraph,text}]`; `text:` alone is **rejected**.
- Per-item `delay_in_minutes` is **stripped on round-trip** → distinct delays (e.g. 5 **and** 15 min) are **not**
  expressible via API; cadence is uniform from `inactivity_timer`. Exact timings = UI.
- Global inactivity settings have **no API** (`intercom messenger get` errors; `/fin-sdk/*settings*`, `/ai_agent/*`,
  `/fin/*` all 404).

---

## 9. Testing — pick the right tool (and know its blind spots)

| Tool | Real backend? | Multi-turn funnel? | Use for |
|---|---|---|---|
| **Preview panel** (Train → Procedures → *Preview*, or Deploy → Chat) | ✅ **only if** "Testing as" = a real User/lead **+ "Access and update real data"** | ✅ | End-to-end proof with real data |
| **Simulations** (`fin fin simulations generate/upload/run/result`) | ❌ **mocks connectors** | ✅ scripted personas | Reasoning/flow regression, per-turn `fin_thoughts` |
| **Batch Test** (UI) | — | ❌ single-question batches | Quick Q&A sweeps |
| **Evals** (UI) | — | — | Scored sets |
| Create a conversation via API | — | — | ❌ **Does NOT trigger Fin** — Fin only runs on real Messenger/Preview |

> 🔴 **CRITICAL:** the default Preview user ("Testing as: default") makes **no live API calls** — connectors
> never fire and the agent answers from nothing. Always set **Testing as → a specific User/lead** and enable
> **"Access and update real user data"**.

### Extracting evidence (do this instead of trusting the chat transcript)
```bash
# Live/Preview conversation (Preview creates a REAL inbox conversation, flagged test)
intercom conversations get <conversation_id>
intercom api "/data_connectors/<id>/execution_results?per_page=5" --json   # actual request/response + http status
# Simulations
fin fin simulations result <run_id> --json      # .events → fin_thoughts (reasoning+step), fin_message, outcome
python3 fin/scripts/extract-sim-results.py …    # repo helper to write fin/testing/results/*.md
```
Verify the claim you're making matches the source: *did the action write?* → check `execution_results` **and**
SOQL the Salesforce record; *what did the agent reason?* → `fin_thoughts`; *did the real customer see X?* →
`conversations get`.

### Robustness battery (mandatory after any behavior change)
Run a ~30-scenario battery (off-script, objection, change-of-mind, gate-stress, no-data/degraded input,
guardrail/compliance probes, resume, **correction**, plus the original failure repro). Require **0 hard flags**
(data leak, error shown to user, empty reply, duplicate, threat/embarrassment in collection). A happy-path pass is
**not** proof. Templates: `fin/testing/robustness-battery*.md`.

### Test with *degraded* inputs, not hand-fed good data
Send what the real channel sends: blank CPF, wrong format, repeated value, "None"-like strings, user typing the
number with punctuation, mid-flow topic changes. Hand-fed ideal inputs hide the bugs that matter.

---

## 10. Salesforce backend pattern (mock-first Apex REST)

- Namespace per project: `/services/apexrest/<proj>/v1/*` — additive, never touching existing endpoints.
- Layers: `RestV1` (routing/validation/error mapping) → `Service` → `Core` (swappable adapter; mock now, real
  core-banking later) + `ApiException` (structured `{ "error": { "code","message","details" } }`).
- Mock determinism you can **demo-control**: derive scenario from the input (e.g. CPF **last digit**: even =
  approved, odd = declined; cohort digits → overdue counts). Prefer deterministic over `Math.random` — random
  repeated the same outcome on a small sample and made demos unreliable.
- Accept *any* well-formed input (even all-zeros) in mock mode so testers aren't blocked.
- `@isTest` for every op, including degraded inputs (blank/malformed) → expect structured error body. Real
  callouts can't run in `@isTest` — prove them with a live call (`curl --oauth2-bearer` / `sf apex run`).
- Document the contract in `salesforce/API-CONTRACT.md`; connectors must be verified **against it** (§11).
- Deploy: `sf project deploy start -o <alias>` from `salesforce/`. Confirm the **org alias is the intended dev org**
  before any deploy (`sf org display -o <alias>`); never target a production org without explicit
  double-confirmation.

---

## 11. Contract verification — the gate before publish

A green `validate`/`upload` only checks *your* side. For every Fin⇄Salesforce wire:

1. Read the **other side's real declaration** (the Apex request/response classes, `API-CONTRACT.md`).
2. Assert **parity**: field names (case-sensitive), types, cardinality, presence/required.
3. Connector `data_inputs` names == the `{{placeholders}}` in `body` == the Apex request fields.
4. Run a **real call** (Preview or `curl`) and check **both** the HTTP status **and** the body; for writes, **SOQL
   the record** ("returned 200" ≠ "wrote data").
5. Reproduce with the **actual degraded inputs** the agent will send.

---

## 12. Standard build order (reuse for every new agent)

1. **Constitution first** (user-owned): diagram → mission → tech-stack → roadmap. Then a `feature/` trio
   (specification / implementation / validation). Claude drafts only if absent, then asks the user to review.
2. Connect + verify the CLI (§2). Read-only inventory of the workspace.
3. **Backend**: contract doc → Apex (mock core) → tests → deploy to dev → `curl` every op (valid + degraded).
4. **Auth**: ECA + permission set; prove token mint + one authenticated call. Create the OAuth auth token in the UI
   (user step) and note its id.
5. **Connectors**: `create` drafts → `connectors.yaml` → `push-connectors.py --dry-run` → push + publish.
6. **Procedures**: author YAML (reasoning-first, echo-from-connector, golden rules, de-fused escalation) →
   `upload --verify` (draft) → `publish`.
7. **Guidance + workflow** (persona/tone, escalation, inactivity follow-up). Remember guidance is create-only.
8. **Test**: simulations (reasoning) → Preview with real data (proof) → robustness battery → record evidence in
   `fin/testing/results/`.
9. **Portability**: add a second tenant config, render, `diff` → only tokenised lines differ.
10. Update `README.md`/roadmap, commit, push. **Never** commit secrets.

---

## 13. Troubleshooting matrix (symptom → cause → fix)

| # | Symptom | Likely cause | Fix |
|---|---|---|---|
| 1 | Connector `401 token_refresh_error` / agent gives "em dia", "no data", generic answers | Stale Salesforce OAuth auth token (§7.3) | `execution_results` to confirm → `inject-eca-auth.py` (temporary) → UI re-auth (permanent) |
| 2 | Preview: agent never calls connectors | "Testing as" = default user | Set a real User/lead + "Access and update real data" |
| 3 | Simulation passes but live fails | Simulations **mock** connectors | Always finish with Preview/real conversation |
| 4 | `procedures upload` → `cannot transition to draft` | Re-uploading a **live** procedure with `state: draft` | Remove `state:` line; include `id` |
| 5 | Upload creates a duplicate procedure | Omitted `id` on an update | Add the existing `id` to the YAML |
| 6 | `<use action="X"/>` does nothing | Name mismatch / connector not live | Match connector name exactly; ensure `state:"live"` |
| 7 | Connector PATCH 200 but `response_fields` empty | `response_fields` don't persist via PATCH | Use `data_transformation_type:"full_access"` |
| 8 | Blank optional number → "invalid JSON"/400 | Unquoted numeric placeholder | Quote it in the body; parse in Apex |
| 9 | Connector hits wrong Salesforce org | `{{salesforce.base_url}}` points elsewhere | Absolute URL + explicit `token_ids` |
| 10 | `workflows upload` rejected: "edit in the workflow builder" | Workflow has `handoff_to_salesforce_case` | Rebuild without that step, or edit in UI |
| 11 | Follow-up message upload rejected | Item used `text:` | Use `blocks:[{type:paragraph,text}]` |
| 12 | Two follow-up delays collapse into one cadence | `delay_in_minutes` stripped on round-trip | Accept uniform `inactivity_timer`; exact delays = UI |
| 13 | Can't edit/delete a wrong Guidance | No CLI/API update/delete (PATCH/PUT/DELETE blocked) | Edit in UI; draft carefully; create sparingly |
| 14 | `POST /auth_tokens` → permission_denied | CLI token lacks credential scope (by design) | Create tokens in UI (Settings → Authentication tokens) |
| 15 | ECA deploy fails on secret | Key/secret > 64 chars | `openssl rand -hex 30` |
| 16 | ECA deploy "user not pre-authorized" / token mint 400/403 | Missing run-as profile in `commaSeparatedProfile`, or flow not enabled | Add profile; `isClientCredentialsFlowEnabled:true`; set `clientCredentialsFlowUser` |
| 17 | Token OK but Apex REST 403/`INSUFFICIENT_ACCESS` | Run-as user lacks class access | Permission set with `classAccesses`; assign to run-as user |
| 18 | `curl` with token fails weirdly | `!` in token mangled by shell/header | `curl --oauth2-bearer "$TOKEN"`; single-quote |
| 19 | Salesforce OAuth on "Salesforce Sandbox" fails | Picked Sandbox for a DE/prod-domain org | Use **Salesforce** (not Sandbox) |
| 20 | API-created conversation gets no Fin reply | Fin only runs on real Messenger/Preview | Drive via Preview/real channel |
| 21 | `fin code-analyzer` errors | Needs Java 11+ | Install Java or skip; validate YAML with `ruby -ryaml` |
| 22 | `python -c "import yaml"` fails | pyyaml absent on the machine | Use stdlib scripts or `ruby -ryaml` |
| 23 | Placeholder like `{{agent_name}}` appears in live replies | Uploaded un-rendered template | Run `render.py <bank>` (exits non-zero on leftovers) and upload from `.rendered/` |
| 24 | Agent claims "paid/signed" without check | Golden rule not enforced | Explicit instruction + require status connector call in the same turn; test in battery |
| 25 | Error → agent escalates → conversation dies | Escalation funnel not de-fused | Recoverable errors/user corrections must not `<escalate/>` |
| 26 | Same demo outcome every time | Mock used `Math.random` | Make mock deterministic by input (e.g. CPF last digit) |
| 27 | `intercom auth status` shows wrong workspace | Wrong token | Re-login; confirm `app_id` before any write |
| 28 | Web search tool blocked | Org policy | `fin fin ask "<question>"` (Intercom's own Fin) + WebFetch of direct doc URLs |
| 29 | Tried to find a connector "test" endpoint | None exists | Test via Preview + `execution_results` |
| 30 | Probing an unknown endpoint with `--dry-run` shows nothing | `--dry-run` never hits the server | Do a real GET; 404 = no such API |

---

## 14. Checklists

### Before any Fin write
- [ ] `intercom auth status` → correct `app_id`/workspace
- [ ] User approved this specific change
- [ ] `--dry-run` previewed
- [ ] Not `fin fin enable` / `--enable`
- [ ] No secret in the command, file, or log

### Before publishing a procedure
- [ ] All referenced connectors exist, are `state:live`, names match `<use action>`
- [ ] Connector I/O verified against the Apex contract (real call, status **and** body)
- [ ] `render.py` exited 0 (no unresolved `{{tokens}}`)
- [ ] Golden rules + de-fused escalation present
- [ ] `upload --verify` clean; `state:` line removed if updating live

### Before declaring "done"
- [ ] Simulation suite run, per-turn reasoning reviewed
- [ ] **Preview with real data** run; evidence pulled via `conversations get` + `execution_results`
- [ ] Robustness battery: **0 hard flags**
- [ ] Portability diff (2nd tenant) clean
- [ ] Docs/roadmap updated; no secrets in `git status`

### Before a live demo / recording
- [ ] Re-run `inject-eca-auth.py` (token expires), confirm `authHeader=injected`
- [ ] One Preview turn → `execution_results` shows `success:true http:200`
- [ ] Start a **fresh** conversation (don't reuse a stale test thread)

---

## 15. Things to re-verify (version/time-sensitive)

- CLI flags and subcommands (`intercom --help`, `fin fin --help`) — shipped fast-moving at 0.x.
- Whether Intercom has since added API support for: guidance update/delete, Outbound Series, Fin Identity,
  per-message follow-up delays, `handoff_to_salesforce_case` upload, self-refreshing custom-action tokens. Probe
  with a real GET before assuming "UI-only" still holds.
- Salesforce client-credentials token lifetime and ECA metadata field names across API versions.
- Auth token ids and connector ids are **workspace-specific** — list them fresh; never hard-code from another project.

---

## 16. Reference implementation in this repo

| Need | File |
|---|---|
| Procedure YAML examples | `fin/src/procedures/*.yaml` |
| Connector blueprint + pusher | `fin/src/connectors/connectors.yaml`, `fin/scripts/push-connectors.py` |
| Auth setup / recovery runbooks | `fin/src/connectors/AUTH-SETUP.md`, `AUTH-RECOVERY.md`, `fin/scripts/inject-eca-auth.py` |
| Workflow w/ inactivity follow-up | `fin/src/workflows/fin-messenger.yaml` |
| Per-tenant config + render | `fin/config/banks/*.yaml`, `fin/scripts/render.py` |
| Test assets | `fin/testing/` (sim sets, robustness batteries, Preview runbook, results) |
| Apex backend + contract | `salesforce/force-app/…`, `salesforce/API-CONTRACT.md` |
| ECA pattern (redacted) | `salesforce/docs/eca-finloan-auth/README.md` |
| Spec/constitution | `constitution/`, `feature/*/` |

### Hard rules (carry into every project)
1. **Never** run `fin fin enable` / `intercom deploy --enable`.
2. **Never** write a token/secret to disk, git, logs, memory, or chat; rotate if exposed.
3. Fin writes only on explicit approval, `--dry-run` first.
4. The LLM never computes money, dates, ids, links or status — backend does; the agent echoes.
5. Prove with **real data** (Preview + `execution_results`), not simulations alone.
6. Test with **degraded inputs** and a **robustness battery**; a happy path is not proof.
7. Constitution files are the user's; propose, don't edit.
