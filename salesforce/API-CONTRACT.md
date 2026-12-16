# Fin Loan — Mock Backend API Contract (v1)

Source of truth for the Salesforce mock test APIs **and** the Phase-2 Fin data connectors (verify both sides against this).

- **Base URL:** `https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1/`
- **Auth:** OAuth 2.0 (Connected App). **Method:** all operations are `POST`. **Body:** JSON object.
- **MOCK/TEST:** no records are mutated. `cpf` accepts **any** non-blank value incl. `000000000000`. Product availability is **seeded by CPF** (same CPF → same products; varies across CPFs; can be empty → `sem_oferta`).
- **Error envelope (any op):**
  ```json
  { "error": { "code": "missing_param", "message": "Missing required field: cpf", "details": {} } }
  ```
  Codes: `missing_param` (400), `invalid_body`/`invalid_json` (400), `not_found` (404, unknown op), `internal_error` (500).

| Op | Path | Required | Optional |
|---|---|---|---|
| identify | `POST /identify` | `cpf` | — |
| simulate | `POST /simulate` | `cpf` | `products` (list), `requestedAmount` |
| negotiate | `POST /negotiate` | `cpf` | `stepIndex` (current; default -1) |
| bank-data | `POST /bank-data` | `cpf`,`bankCode`,`agency`,`account` | `accountType` |
| formalize | `POST /formalize` | `cpf` | `product` (default `todos`) |
| status | `POST /status` | `cpf`,`proposalCode` | — |
| followup | `POST /followup` | `cpf` | `stage`,`status` |

### identify
```json
// → request
{ "cpf": "000000000000" }
// ← 200
{ "isValidCPF": true, "cpf": "000000000000", "name": "Maria Silva", "lastDigits": "000",
  "eligibility": { "margem": true, "refin": false, "saque": true },
  "availableProducts": ["margem","saque"], "hasRegistration": true, "bankOnFile": true }
```

### simulate
```json
// ← 200 (hasOffers)
{ "status": "fresh", "offersOutcome": "OK", "refinLadderAvailable": false,
  "offers": [ { "product":"margem","amount":8421.00,"installment":142.60,"term":72,
               "monthlyRate":1.75,"cet":1.96,"proposalCode":"PRP-MAR-523145" } ] }
// ← 200 (no products for this CPF)
{ "status": "sem_oferta", "offersOutcome": "SEM_OFERTA", "offers": [], "refinLadderAvailable": false }
```

### negotiate
```json
// ← 200 sent | top | no_ladder
{ "status": "sent", "noMore": false, "stepIndex": 0, "currentTroco": 712.00, "currentInstallment": 8.63 }
{ "status": "top", "noMore": true, "stepIndex": 3, "currentTroco": 2848.00, "currentInstallment": 34.52 }
{ "status": "no_ladder", "noMore": true }
```

### bank-data
```json
// → { "cpf":"...", "bankCode":"001", "agency":"1234", "account":"567890", "accountType":"checking" }
// ← 200
{ "success": true, "hasRegistration": true, "bankCode": "001", "agency": "1234", "accountMasked": "••••90" }
```

### formalize
```json
// ← 200
{ "ok": true, "outcome": "OK", "link": "https://sign.mock.finloan.example/s/ab12cd34ef56",
  "customerMessage": "Seu link de assinatura está pronto. É rápido e seguro.", "linkCount": 1 }
```

### status
```json
// → { "cpf":"...", "proposalCode":"PRP-MAR-523145" }
// ← 200  (status ∈ aprovado | recusado — by CPF last digit: EVEN=aprovado, ODD=recusado)
{ "status": "aprovado", "proposalCode": "PRP-MAR-523145",
  "statusSummary": "Proposta aprovada", "message": "Parabéns! Sua proposta foi aprovada e o crédito será liberado na sua conta." }
```

### followup
```json
// → { "cpf":"...", "stage":"simulacao", "status":"ativo" }
// ← 200
{ "saved": true, "cpf": "...", "stage": "simulacao", "status": "ativo" }
```

> Example values are illustrative; exact numbers are deterministic per CPF. The golden rule: the agent must call `status` before claiming a proposal is signed/paid — never infer it.

---

## Collection / renegotiation operations (same base URL)

Second agent, **same `finloan/v1` backend**. MOCK. The overdue cohort is **demo-controllable by the CPF's LAST DIGIT**: `0` = em dia · `1,2` = 1 overdue · `3,4` = 2 overdue · **`5,6,7` = 3 overdue (target cohort)** · `8,9` = 4 overdue.

| Op | Path | Required | Optional |
|---|---|---|---|
| debt-status | `POST /debt-status` | `cpf` | — |
| simulate-settlement | `POST /simulate-settlement` | `cpf` | — |
| negotiate-acordo | `POST /negotiate-acordo` | `cpf` | `stepIndex` (current; default -1) |
| formalize-acordo | `POST /formalize-acordo` | `cpf`,`option` (`avista`\|`parcelado`\|`promessa`) | `stepIndex` (parcelado), `promiseDate` (promessa) |
| collection-status | `POST /collection-status` | `cpf` | `acordoCode` |
| collection-followup | `POST /collection-followup` | `cpf` | `stage`,`status` |

### debt-status
```json
// → { "cpf": "15" }     // last digit 5 → 3 overdue
// ← 200
{ "hasDebt": true, "name": "Pedro Santos", "cpf": "15", "lastDigits": "15",
  "contractCode": "CTR-854972", "overdueInstallments": 3, "installmentValue": 586,
  "originalAmount": 1758, "chargesAmount": 97.86, "currentAmount": 1855.86,
  "daysLate": 107, "lastDueDate": "24/08/2026" }
// ← 200 (em dia, e.g. cpf ending in 0)  { "hasDebt": false, "overdueInstallments": 0, ... }
```

### simulate-settlement (à vista com desconto)
```json
// ← 200
{ "outcome": "OK", "currentAmount": 1855.86, "discountPercent": 35, "discountAmount": 649.55,
  "settlementAmount": 1206.31, "validUntil": "12/12/2026",
  "paymentArtifact": { "type": "pix", "pixCopiaECola": "00020126BR.MOCK...", "link": "https://pay.mock.finloan.example/pix/..." } }
// ← 200 (em dia)  { "outcome": "SEM_DEBITO", "hasDebt": false, "message": "...em dia!" }
```

### negotiate-acordo (escada de parcelamento — anchor → concede)
```json
// ← 200 sent | top | no_acordo   (entrada desce, parcelas sobem, desconto sobe por degrau)
{ "status": "sent", "noMore": false, "stepIndex": 0, "entrada": 927.93, "numParcelas": 3,
  "valorParcela": 247.45, "totalAcordo": 1670.28, "discountPercent": 10 }
{ "status": "no_acordo", "noMore": true }   // cliente em dia
```

### formalize-acordo
```json
// → { "cpf":"15", "option":"avista" }
// ← 200  { "ok": true, "outcome": "OK", "option": "avista", "acordoCode": "ACD-295706",
//          "settlementAmount": 1206.31, "discountPercent": 35, "paymentArtifact": {...}, "customerMessage": "..." }
// → { "cpf":"15", "option":"parcelado", "stepIndex":1 }
// ← 200  { "ok": true, "option": "parcelado", "acordoCode": "ACD-...", "plan": {...}, "paymentArtifact": {boleto} }
// → { "cpf":"15", "option":"promessa", "promiseDate":"20/12/2026" }
// ← 200  { "ok": true, "outcome": "PROMESSA", "promiseId": "PRM-494390", "promiseDate": "20/12/2026" }
// promessa without promiseDate → 400 missing_param
```

### collection-status (golden rule for collection)
```json
// → { "cpf":"15" }                       ← { "status": "em_atraso",  "statusSummary": "Parcelas em aberto", ... }
// → { "cpf":"16", "acordoCode":"ACD-1" } ← { "status": "acordo_quitado", ... }   // even last digit
// → { "cpf":"15", "acordoCode":"ACD-1" } ← { "status": "acordo_ativo", ... }     // odd last digit
// → { "cpf":"15", "acordoCode":"PRM-1" } ← { "status": "promessa_registrada", ... }
```

### collection-followup
```json
// → { "cpf":"15", "stage":"diagnostico", "status":"em_negociacao" }
// ← 200  { "saved": true, "cpf": "15", "stage": "diagnostico", "status": "em_negociacao" }
```

> Collection golden rule: the agent must call `collection-status` before claiming a contract is regularizado/quitado — never infer it. Compliance (CDC art. 42/42-A/71): the agent must never expose, threaten or embarrass the customer.
