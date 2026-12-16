# Mission — Fin Loan Agent

> Status: **built & live (2026-12-07)** — sales agent runs end-to-end on Intercom Fin + the Salesforce (trailsignup) backend. **Extended (2026-12-08)** with a sibling **collection / renegotiation agent** on the same Fin workspace + the same `finloan/v1` backend, covering the full credit lifecycle (acquisition → collection).

## Problem
Daycoval's **Dayane 3.1** is a sophisticated, proven conversational **credit-sales** agent (Brazilian INSS *consignado*), but it is locked to one bank's Agentforce/SOMA stack. Other banks that want the same consultative sales funnel have no portable way to adopt it, and the logic is entangled with Daycoval-specific backends.

## Who it's for
- **Bank customers (borrowers)** who want to simulate, negotiate, and contract a loan over chat (WhatsApp / Messenger), in natural language.
- **The bank's growth & operations teams**, who want a deployable, configurable sales agent without rebuilding the funnel each time.
- **Us / integrators**, who stand up a new bank from configuration rather than code.

## Differentiators
1. **Full consultative sales funnel** — not a FAQ bot: identify → simulate → negotiate → accept → collect data → formalize → confirm credit, with follow-up re-engagement.
2. **Deterministic where it matters** — all money, rate-ladders, signing links, and status come from **server-side** calls; the LLM never computes amounts (it echoes). Hard gates (eligibility, "never claim signed/paid without a real status check", opt-out) are enforced by code conditions.
3. **Bank-agnostic & portable** — one template, many banks; everything bank-specific is config + a pluggable backend adapter.
4. **As-code** — Procedures, Guidance, connectors, and the Salesforce contract live in a version-controlled repo.
5. **Built on Intercom Fin + Salesforce** — Fin for the conversation, Salesforce as the system-of-record / integration surface.

## Key features (full funnel)
- Identification + eligibility (CPF-based in the reference bank).
- Automatic first simulation + multi-product offer presentation.
- Refinancing ladder ("escada") negotiation (server-side, step-by-step).
- Choice resolution, bank-data capture, synchronous formalization/signing link.
- Post-accept status/anuência polling under the "golden rule".
- FAQ/objections (optionally RAG-grounded), human escalation, follow-up/re-engagement, off-topic handling, clean opt-out/close.

## Key features (collection / renegotiation agent — added 2026-12-08)
- Positive, empathetic, **CDC-compliant** approach (art. 42/42-A/71: never ridículo, constrangimento or ameaça) to customers with overdue installments (target: **3 parcelas em atraso**).
- Identification + debt diagnosis (overdue count, current amount, charges) — no debt detail disclosed before identification (LGPD).
- Four resolution paths: **à vista com desconto** (Pix/boleto), **parcelar o acordo** (server-side escada), **promessa de pagamento**, **transbordo para humano**.
- Golden rule for collection: never claim regularizado/quitado without a real status check.
- Same determinism, portability, and as-code principles as the sales agent; inbound-only in this build.

## Explicit non-goals (for now)
- Real core-banking integration (reference build is **mock-first**; real adapters come later).
- Replacing Dayane 3.1 in Daycoval's production.
- Voice channel.
