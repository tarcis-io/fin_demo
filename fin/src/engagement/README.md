# Fin Loan — Phase 5: Escalation & Follow-up (engagement)

Repo **specs** for the two Phase-5 pieces. In Intercom these are configured in the UI (Workflows,
Escalation rules/guidance, and Outbound/Series are CLI `list`-only — not as-code), so these files are
the blueprint + the portable record.

| File | What | Apply in Intercom |
|---|---|---|
| `escalation.yaml` | When Fin hands over (guidance + rules) + the routing Workflow + de-fuse anti-patterns | Settings → Fin → Escalation; Automation → Workflows |
| `inactivity-followup.md` | **In-conversation** re-engage when the user goes quiet at ANY step (Fin inactivity follow-up) | ✅ DONE via CLI — handoff-free workflow `fin/src/workflows/fin-messenger.yaml` (timing caveat in file) |
| `followup-series.yaml` | **Out-of-session** re-engagement "régua" per stage; stops on opt-out/converted | Outbound → Series (UI-only) |

Both read from `config/banks/<bank>.yaml` (`escalation.human_team`, `channel`). **Critical** (grounded
Daycoval lesson): a recoverable error or a user *correction* must **never** route to escalation — see the
`anti_patterns` in `escalation.yaml`.
