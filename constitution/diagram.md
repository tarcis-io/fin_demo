# Project Diagram — Fin Loan Agent

> Status: **built as drawn (2026-12-07)** — the three layers below shipped and run end-to-end.
> **Extended 2026-12-08** with the collection / renegotiation agent branch (same Fin workspace + same
> `finloan/v1` backend). *(Edited by Claude under the user's explicit one-time authorization to update the
> constitution `.md` files — the diagram is normally user-drawn-only.)*

```mermaid
flowchart TB
  Cust["Customer — WhatsApp / Fin Messenger"]

  subgraph Fin["Intercom Fin — conversational layer (as-code)"]
    RT["Triage Workflow + intent routing"]
    subgraph P["Procedures = funnel stages"]
      P1["identify + eligibility"] --> P2["simulate / offers"] --> P3["refin ladder (escada)"] --> P4["accept / choice"]
      P4 --> P5["bank data"] --> P6["formalization (signing link)"] --> P7["status / anuencia"]
      P8["faq / objections"]
      P9["escalation"]
      P10["followup / re-engage"]
      P11["off-topic / close"]
    end
    subgraph CP["Collection Procedures = renegotiation funnel (2026-12-08)"]
      C1["acolhimento + identificação"] --> C2["debt-status (diagnóstico)"] --> C3["opções de regularização"]
      C3 --> C4["à vista c/ desconto"]
      C3 --> C5["parcelar acordo (escada)"]
      C3 --> C6["promessa de pagamento"]
      C4 --> C7["formalize-acordo"]
      C5 --> C7
      C6 --> C7
      C7 --> C8["collection-status (golden rule)"]
      C9["faq / direitos (CDC 42/71)"]
      C10["hardship / escalation"]
    end
    G["Guidance: persona / tone"]
    GATE["code conditions: eligibility, golden-rule, opt-out"]
    AT[("Fin Attributes: funnel_stage, funnel_path, product/offer state")]
  end

  subgraph DC["Fin Data Connectors (OAuth → SF REST)"]
    direction LR
  end

  subgraph SF["Salesforce (WhatsAppSF) — mock test backend"]
    REST["Apex REST /services/apexrest/finloan/v1/*"]
    OPS["sales: identify · simulate · negotiate · bank-data · formalize · status · followup"]
    OPSC["collection: debt-status · simulate-settlement · negotiate-acordo · formalize-acordo · collection-status · collection-followup"]
    CORE[("pluggable core-banking adapter / mock")]
    REST --> OPS --> CORE
    REST --> OPSC --> CORE
  end

  subgraph CFG["Bank-agnostic config layer — config/banks/&lt;bank&gt;.yaml"]
    B["products · rates/ladder · branding/Identity · compliance text · endpoints · locale · channel"]
  end

  Cust --> RT --> P --> DC --> REST
  RT --> CP --> DC
  P -.hard gates.- GATE
  CP -.hard gates.- GATE
  G -.shapes.- P
  P -.reads/writes.- AT
  CFG -.templating.-> P
  CFG -.-> REST
```

## The portable boundary
Everything bank-specific lives in **`config/banks/<bank>.yaml`** + the **core-banking adapter** behind the Salesforce REST contract. The Fin Procedures, the REST contract shape, and the funnel logic are **bank-neutral** and reused unchanged across banks.
