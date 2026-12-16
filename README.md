# Fin Loan Agent

A **bank-agnostic conversational credit platform**, built on **Intercom Fin** (conversation) + **Salesforce** (backend), porting the architecture and full sales funnel of Daycoval's Dayane 3.1 so the same template serves many banks. It now spans the **full credit lifecycle** with two sibling agents on the same Fin workspace + `finloan/v1` backend: a **sales** agent (acquisition) and a **collection / renegotiation** agent (overdue customers, added 2026-12-08).

## Layout
```
constitution/   Project source-of-truth (mission, tech-stack, roadmap, diagram) — user-owned
feature/        Scoped feature phases (specification / implementation / validation)
fin/            Intercom Fin as-code
  src/          procedures/ guidance/ connectors/ identities/  (YAML)
  config/banks/ per-bank config (_template.yaml, reference-inss.yaml)
  scripts/      render config -> artifacts, push via the `fin` CLI (--dry-run first)
salesforce/     SF DX backend: Apex REST /services/apexrest/finloan/v1/* (mock-first) + installer
```

## Key references
- Fin connection runbook: `~/.claude/FIN-CONNECT.md` (driven by `@intercom/cli`: `fin` / `intercom`).
- Salesforce target org alias: `WhatsAppSF` (`trailsignup-2bece91ce034db.my.salesforce.com`). Fin workspace: `zwj8r20o`.
- Architecture & decisions: `constitution/` and `feature/2026-12-06-full-funnel-fin-loan-agent/`.

## Status
**COMPLETE & LIVE (2026-12-07).** All phases (0–7) + auth shipped: Apex REST mock backend deployed to `WhatsAppSF` (37 tests pass), 7 Fin data connectors published live, 4 funnel procedures published, bank-agnostic config + render tooling, escalation + inactivity follow-up, and a 2nd-bank portability proof. Demoed end-to-end in the Fin Preview against real backend data (identify → offer → bank data → formalize → status, both aprovado and recusado reachable). Agent persona: **concierge de soluções financeiras**. See `constitution/roadmap.md`.

**Collection / renegotiation agent (2026-12-08).** A second, empathetic, **CDC-compliant** agent that approaches overdue customers (target: 3 parcelas em atraso) positively and politely to regularize — à vista com desconto / parcelar em escada / promessa de pagamento / transbordo. Backend: 6 ops added to `finloan/v1` (`FinLoanCollectionCore`, seed-by-CPF; cohort by CPF last digit) — **70 Apex tests pass**, every op live-verified. Fin as-code: 3 procedures, 6 connectors, persona + hardship guidance, inbound Messenger variant. Grounded in real collection practice (deskmanager/vindi/modelodecartas + CDC). See `feature/2026-12-08-collection-renegotiation-agent/`.

## Guardrails
Fin mutations only on explicit approval (`--dry-run` previewed); never `fin fin enable`; the Fin token is never written to disk/log/git. The `~/Downloads/challenge/` package is read-only reference and is never edited or run.
