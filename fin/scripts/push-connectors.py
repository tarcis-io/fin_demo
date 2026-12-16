#!/usr/bin/env python3
"""Configure + publish the Fin Loan data connectors via the Intercom API (no UI).

Uses the `intercom` CLI's auth (`intercom api` passthrough). Matches each connector by NAME,
PATCHes its full config (method/url/body/headers/inputs/outputs) + the Salesforce auth token,
then sets state=live. Idempotent. Mirror of fin/src/connectors/connectors.yaml.

Usage:
  python3 fin/scripts/push-connectors.py --dry-run            # print payloads, no changes
  python3 fin/scripts/push-connectors.py                      # configure + publish
  python3 fin/scripts/push-connectors.py --token-name "Salesforce - Production"
"""
import argparse
import json
import subprocess
import sys

BASE = "https://trailsignup-2bece91ce034db.my.salesforce.com/services/apexrest/finloan/v1"

# (connector name, op path, request-body dict, [(input, required, desc)], [(output path, type)])
SPECS = [
    ("Fin Loan — Identify customer", "identify",
     {"cpf": "{{cpf}}"},
     [("cpf", True, "Customer CPF; any value incl 000000000000")],
     [("isValidCPF", "boolean"), ("name", "string"), ("lastDigits", "string"),
      ("eligibility.margem", "boolean"), ("eligibility.refin", "boolean"), ("eligibility.saque", "boolean")]),
    ("Fin Loan — Simulate offers", "simulate",
     {"cpf": "{{cpf}}"},
     [("cpf", True, "Customer CPF")],
     [("status", "string"), ("offersOutcome", "string"), ("refinLadderAvailable", "boolean"),
      ("offers[*].product", "string"), ("offers[*].amount", "string"), ("offers[*].installment", "string"),
      ("offers[*].term", "integer"), ("offers[*].monthlyRate", "string"), ("offers[*].proposalCode", "string")]),
    ("Fin Loan — Negotiate refin ladder", "negotiate",
     {"cpf": "{{cpf}}", "stepIndex": "{{stepIndex}}"},
     [("cpf", True, "Customer CPF"), ("stepIndex", False, "Current ladder step (blank = start); server returns the next")],
     [("status", "string"), ("stepIndex", "integer"), ("currentTroco", "string"),
      ("currentInstallment", "string"), ("noMore", "boolean")]),
    ("Fin Loan — Save bank data", "bank-data",
     {"cpf": "{{cpf}}", "bankCode": "{{bankCode}}", "agency": "{{agency}}", "account": "{{account}}"},
     [("cpf", True, "Customer CPF"), ("bankCode", True, "Bank code"), ("agency", True, "Agency"), ("account", True, "Account")],
     [("success", "boolean"), ("hasRegistration", "boolean"), ("accountMasked", "string")]),
    ("Fin Loan — Arm formalization", "formalize",
     {"cpf": "{{cpf}}", "product": "{{product}}"},
     [("cpf", True, "Customer CPF"), ("product", False, "margem/refin/saque/todos (default todos)")],
     [("ok", "boolean"), ("outcome", "string"), ("link", "string"), ("customerMessage", "string"), ("linkCount", "integer")]),
    ("Fin Loan — Proposal status", "status",
     {"cpf": "{{cpf}}", "proposalCode": "{{proposalCode}}"},
     [("cpf", True, "Customer CPF"), ("proposalCode", True, "Proposal code")],
     [("status", "string"), ("statusSummary", "string"), ("message", "string"), ("proposalCode", "string")]),
    ("Fin Loan — Save follow-up", "followup",
     {"cpf": "{{cpf}}", "stage": "{{stage}}", "status": "{{status}}"},
     [("cpf", True, "Customer CPF"), ("stage", False, "Funnel stage"), ("status", False, "ativo/optout/convertido")],
     [("saved", "boolean"), ("stage", "string"), ("status", "string")]),

    # ── Collection / renegotiation funnel (same finloan/v1 backend) ──────────
    ("Fin Collection — Debt status", "debt-status",
     {"cpf": "{{cpf}}"},
     [("cpf", True, "Customer CPF; any value accepted")],
     [("hasDebt", "boolean"), ("name", "string"), ("overdueInstallments", "integer"),
      ("installmentValue", "string"), ("originalAmount", "string"), ("chargesAmount", "string"),
      ("currentAmount", "string"), ("daysLate", "integer"), ("lastDueDate", "string"), ("contractCode", "string")]),
    ("Fin Collection — Simulate settlement", "simulate-settlement",
     {"cpf": "{{cpf}}"},
     [("cpf", True, "Customer CPF")],
     [("outcome", "string"), ("currentAmount", "string"), ("discountPercent", "integer"),
      ("discountAmount", "string"), ("settlementAmount", "string"), ("validUntil", "string"),
      ("paymentArtifact.type", "string"), ("paymentArtifact.pixCopiaECola", "string"), ("paymentArtifact.link", "string")]),
    ("Fin Collection — Negotiate acordo", "negotiate-acordo",
     {"cpf": "{{cpf}}", "stepIndex": "{{stepIndex}}"},
     [("cpf", True, "Customer CPF"), ("stepIndex", False, "Current acordo step (blank = start); server returns the next, conceding")],
     [("status", "string"), ("stepIndex", "integer"), ("entrada", "string"), ("numParcelas", "integer"),
      ("valorParcela", "string"), ("totalAcordo", "string"), ("discountPercent", "integer"), ("noMore", "boolean")]),
    ("Fin Collection — Formalize acordo", "formalize-acordo",
     {"cpf": "{{cpf}}", "option": "{{option}}", "stepIndex": "{{stepIndex}}", "promiseDate": "{{promiseDate}}"},
     [("cpf", True, "Customer CPF"), ("option", True, "avista|parcelado|promessa"),
      ("stepIndex", False, "Chosen acordo step (parcelado)"), ("promiseDate", False, "Promise-to-pay date (promessa)")],
     [("ok", "boolean"), ("outcome", "string"), ("option", "string"), ("acordoCode", "string"),
      ("promiseId", "string"), ("promiseDate", "string"), ("settlementAmount", "string"), ("discountPercent", "integer"),
      ("plan.numParcelas", "integer"), ("plan.valorParcela", "string"), ("plan.entrada", "string"),
      ("paymentArtifact.type", "string"), ("paymentArtifact.link", "string"), ("customerMessage", "string")]),
    ("Fin Collection — Collection status", "collection-status",
     {"cpf": "{{cpf}}", "acordoCode": "{{acordoCode}}"},
     [("cpf", True, "Customer CPF"), ("acordoCode", False, "Acordo/promise reference (optional)")],
     [("status", "string"), ("statusSummary", "string"), ("message", "string"), ("acordoCode", "string")]),
    ("Fin Collection — Save follow-up", "collection-followup",
     {"cpf": "{{cpf}}", "stage": "{{stage}}", "status": "{{status}}"},
     [("cpf", True, "Customer CPF"), ("stage", False, "Collection stage"), ("status", False, "em_negociacao/acordo/promessa/optout")],
     [("saved", "boolean"), ("stage", "string"), ("status", "string")]),
]


def api(path, method=None, body=None):
    cmd = ["intercom", "api", path, "--json"]
    if method:
        cmd += ["-X", method]
    if body is not None:
        cmd += ["--input", "-"]
    proc = subprocess.run(cmd, input=(json.dumps(body) if body is not None else None),
                          capture_output=True, text=True)
    out = proc.stdout.strip()
    try:
        return json.loads(out)
    except Exception:
        return {"_nonjson": out[:300], "_stderr": proc.stderr[:300]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--token-name", default="Salesforce - Production")
    args = ap.parse_args()

    # resolve connector ids by name
    conns = api("/data_connectors?per_page=100").get("data", [])
    id_by_name = {c["name"]: c["id"] for c in conns}
    # resolve the Salesforce auth token id by name
    tokens = api("/auth_tokens").get("data", [])
    tok = next((t for t in tokens if args.token_name.lower() in (t.get("name") or "").lower()), None)
    if not tok:
        print("ERROR: no auth token matching", args.token_name, "— found:", [t.get("name") for t in tokens])
        return 1
    token_id = tok["id"]
    print("auth token:", tok["name"], "(id", token_id + ")")

    rc = 0
    for name, op, body, inputs, outputs in SPECS:
        cid = id_by_name.get(name)
        if not cid:
            print("SKIP (no draft):", name)
            rc = 1
            continue
        payload = {
            "http_method": "post",
            "url": f"{BASE}/{op}",
            "body": json.dumps(body),
            "headers": [{"name": "Content-Type", "value": "application/json"}],
            "data_inputs": [{"name": n, "type": "string", "required": r, "description": d} for (n, r, d) in inputs],
            "response_fields": [{"path": p, "type": t, "redacted": False} for (p, t) in outputs],
            "token_ids": [token_id],
            "bypass_authentication": True,
            "direct_fin_usage": True,
            "state": "live",
        }
        if args.dry_run:
            print(f"\n== {name}  (id {cid}) ==")
            print(json.dumps(payload, indent=1))
            continue
        res = api(f"/data_connectors/{cid}", method="PATCH", body=payload)
        state = res.get("state")
        err = res.get("error") or res.get("_nonjson")
        print(f"{'OK ' if state == 'live' else 'ERR'} {name} (id {cid}) state={state} {('<' + str(err) + '>') if err else ''}")
        if state != "live":
            rc = 1
    return rc


if __name__ == "__main__":
    sys.exit(main())
