# Fin Loan — Procedures

Reasoning-first Fin **Procedures** that reproduce the Dayane credit-sales funnel. These are **real as-code**
(unlike connectors): `fin fin procedures get/upload/publish` round-trips them as YAML.

| File | Procedure | Role |
|---|---|---|
| `credit-sales.yaml` | Fin Loan — Credit Sales | Main funnel: identify → simulate → (refin) negotiate → accept → bank data → formalize → status; opt-out/escalate gates. |
| `faq.yaml` | Fin Loan — FAQ e objeções | Product Q&A / objections, bridges back to the sale. |
| `status-check.yaml` | Fin Loan — Status e acompanhamento | Returning customer: real status (golden rule) + resume. |
| `off-topic-close.yaml` | Fin Loan — Fora de escopo e encerramento | Out-of-scope + opt-out/close. |

## Design
- **Reasoning-first** (your default lean): NL `Instruction` steps + `decide:` blocks. The **determinism that matters** is server-side — every amount/ladder/link/status comes from a connector (`<use action="…" />`) and the LLM only **echoes** it (never computes). Hard rule in prose: the **golden rule** (never claim signed/paid without `Proposal status`).
- Each `<use action="Fin Loan — …" />` references a **Phase-2 connector by name** — those must be finished + published in the UI first, or the procedure can't run.
- Determinism can be hardened later (Fin **code conditions** / explicit gates) **only if robustness testing (Phase 6) shows a reasoning-first failure** — per the escalation ladder; never pre-emptively.

## Upload / publish workflow
> The files here are **templates** (contain `{{agent_name}}` etc.). **Render first** (Phase 4),
> then upload the rendered output — never upload a template directly.
```bash
python3 fin/scripts/render.py <bank>                                                  # templates -> fin/.rendered/<bank>/
fin fin procedures upload fin/.rendered/<bank>/procedures/credit-sales.yaml --note "<change>"   # DRAFT
fin fin procedures publish <id>                                                       # go live
fin fin procedures versions <id>                                                      # which version is live
fin fin procedures get <id> /tmp/compare.yaml                                         # pull live def back to compare
```
Notes: `upload` has no dry-run (it writes a draft); use `--verify` to confirm the round-trip. New files carry no
`id`/`version` (server assigns). Set a targeting **audience** at upload if the workspace needs one (only
`all_channels` is used here for channel targeting).

## Draft IDs (uploaded 2026-12-07, workspace `zwj8r20o`, state = draft/not published)
Schema validated by Fin on upload. Publish with `fin fin procedures publish <id>` once the connectors are live.
The portable YAML files intentionally carry **no `id`** (bank-agnostic); these ids are this workspace's drafts.

| File | Procedure | Draft id |
|---|---|---|
| credit-sales.yaml | Fin Loan — Credit Sales | 2255798 |
| faq.yaml | Fin Loan — FAQ e objeções | 2255799 |
| status-check.yaml | Fin Loan — Status e acompanhamento | 2255800 |
| off-topic-close.yaml | Fin Loan — Fora de escopo e encerramento | 2255801 |
