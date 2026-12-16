# Fin Loan — Testing in the Fin UI (authoritative)

Sourced from Intercom docs (not guessing): **Use Fin previews**
(https://www.intercom.com/help/en/articles/12599471-use-fin-previews) and
**Evals vs Simulations vs Batch tests vs Previews**
(https://www.intercom.com/help/en/articles/14077180-evals-vs-simulations-vs-batch-tests-vs-previews).

## The 4 test tools in the Fin UI — what each is
| Tool | Where | What |
|---|---|---|
| **Preview** (interactive chat) | **Train → Procedures → open a procedure → "Preview" button (top-right)** (also inside the Deploy chat channel, which is named **"Fin Messenger"** in this workspace — there is NO "Chat" item) | Chat with YOUR Fin as a customer, **multi-turn**. This is the "playground". |
| **Batch Test** | Test → Batch Test | **Single-question** batch (add/generate/CSV up to 50 Qs) → Fin answers → review. Not multi-turn; not the funnel. |
| **Simulations** | per-procedure (CLI: `fin fin simulations`) | Scripted persona conversations per procedure. **Mock the connectors** (no live data). |
| **Evals** | Test → Evals | Scored evaluation sets (often over simulations). |

## Interactive chat test (the funnel) — Train → Procedures → Preview
1. Left nav → **Train → Procedures** → open **"Fin Loan — Credit Sales"** → click **"Preview"** (top-right) → the Preview chat panel opens. (Alt: **Deploy → Fin Messenger** channel preview. There is NO "Chat"/"Playground" item.)
2. **"Testing as" dropdown (top of panel): switch from "Preview user (default)" to a specific User/lead and enable "access and update real data".**
   - ⚠️ The **default preview user makes NO live API calls** → connectors won't fire → no real offers. You MUST test as a real user with real-data access to exercise the live backend.
   - Data connectors also only fire when **live** (ours are).
3. Chat multi-turn:
   - `Quero simular um empréstimo consignado` → CPF `00000000009` (margem+refin) → choose **refin** → `quero um valor maior` (ladder) → bank `237` / ag `1234` / conta `56789` → `pode formalizar` → `já assinei?` (status).
   - Other CPFs: `00000000003` = no offers (sem_oferta); `00000000004` = margem only; any value incl `00000000000` is accepted.
4. **"Event log"** tab (next to "Customer view") shows per-turn internals in the UI.
5. Every preview chat appears as a **real conversation in the inbox** (flagged test, excluded from reporting).

## Extract the real per-turn data afterward (I do this)
Since the preview creates a real conversation and fires connectors for real:
```bash
intercom conversations get <conversation_id> --json           # replies + reasoning per turn
intercom api /data_connectors/<id>/execution_results --json   # the ACTUAL request/response of each connector call = real data
```
Connector ids: identify 714977 · simulate 714979 · negotiate 714981 · bank-data 714983 · formalize 714985 · status 714987 · followup 714989.
Run a scenario in Deploy → Chat, then tell me — I'll pull the conversation + each connector's execution_results and produce the grounded per-turn trace (answers + real data).
