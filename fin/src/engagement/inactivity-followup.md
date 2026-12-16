# Fin Loan — Inactivity follow-up (re-engage when the user goes quiet)

In-conversation re-engagement: Fin's **inactivity follow-up** fires whenever the user **stops answering at
ANY funnel step** (conversation-level, stage-agnostic). ✅ **DONE via CLI** (2026-12-07).

## What's live
A **handoff-free** Fin Messenger workflow (id `2242981`, source: `fin/src/workflows/fin-messenger.yaml`),
uploaded via `fin fin workflows upload`. It greets (pt-BR), runs the Fin block (our procedures + guidance),
and on inactivity sends the two nudges below, then a human-handover message. (The original Salesforce-case
handoff path was dropped — it isn't CLI-round-trippable — per your choice; escalation still works via the
escalation guidance / Fin human handover.)

## Follow-up messages (generic, any step)
- `Ainda está por aí? Posso continuar com a simulação do seu empréstimo consignado quando quiser.`
- `Se quiser retomar, é só me chamar — sigo à disposição para te ajudar com o seu consignado.`

## ⚠️ Timing limitation (5 vs 15 min)
The Fin block stores follow-ups as `auto_close_follow_up_messages: [{blocks:[{type:paragraph,text}]}]` with a
**single `inactivity_timer`** (set to **300 s = 5 min**). A per-message `delay_in_minutes` is **not supported**
— the API **stripped it** on round-trip. So the first nudge fires ~5 min after silence and the second on the
next inactivity cycle; an independently-set **15-min** second nudge is **not expressible via the API**. For exact
5-and-15 timing you'd need the Intercom UI (if it even exposes per-follow-up wait times) — there is no settings API.

## Schema (for reference / another bank)
```yaml
# inside paths.<fin path>[0].settings
use_fin_inactivity_settings: false
inactivity_timer: 300
auto_close_follow_up_messages:
  - blocks: [{ type: paragraph, text: "…5-min nudge…" }]
  - blocks: [{ type: paragraph, text: "…second nudge…" }]
```
`text:` alone is rejected (needs `blocks`); `delay_in_minutes` is ignored. `fin fin workflows upload` rejects
any workflow containing a `handoff_to_salesforce_case` step — rebuild it without that step (as done here).
