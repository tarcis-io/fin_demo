# Fin Loan — Scripts (render + push)

Thin tooling that turns the **bank-agnostic templates** + a **bank config** into per-bank Fin artifacts.

## render.py — templates → per-bank procedures
```bash
python3 fin/scripts/render.py reference-inss
# → fin/.rendered/reference-inss/procedures/*.yaml   (concrete, uploadable; gitignored)
```
Substitutes `{{token}}` placeholders in `fin/src/procedures/*.yaml` with the chosen bank's
`render_tokens` (from `fin/config/banks/<bank>.yaml`). Exits non-zero if any placeholder is left
unresolved, so it doubles as a pre-upload gate. Stdlib only (no pyyaml needed).

## Push (per bank)
1. **Render:** `python3 fin/scripts/render.py <bank>`
2. **Procedures (as-code):** for each rendered file →
   `fin fin procedures upload fin/.rendered/<bank>/procedures/<file>.yaml --note "<bank> <change>"`
   then `fin fin procedures publish <id>` once connectors are live.
3. **Backend:** `sf project deploy start -o <bank.backend.salesforce_org_alias>` (from `salesforce/`).
4. **Connectors / Identity / Guidance / Escalation:** finished in the Intercom UI per the bank config
   (see `fin/src/connectors/README.md`). These are not CLI-as-code (Fin limitation).

## What is portable vs per-bank
- **Portable (reused unchanged):** procedure *structure*, the Apex REST contract (`finloan/v1`), connector specs.
- **Per-bank (config):** agent name (rendered), branding/Identity, products, rates (mock), backend org,
  compliance wording, escalation routing, channel, locale. See `fin/config/banks/_template.yaml`.
- **Cross-market note:** a different language/market needs the procedure *prose* re-authored (templates
  help, but token substitution alone won't translate). Same-market banks swap config only.
