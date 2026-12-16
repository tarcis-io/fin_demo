#!/usr/bin/env python3
"""Recover Fin→Salesforce data-connector auth WITHOUT the UI (headless workaround).

WHEN TO USE — the Intercom→Salesforce OAuth auth token has stopped refreshing, so connectors
return `success:false http:401 error_type:token_refresh_error "Token refresh failed (Bad Request)"`
(symptom in the Preview: wrong/"em dia"/generic answers because the data connector call fails).
Diagnose with:  intercom api "/data_connectors/<id>/execution_results?per_page=5"

WHAT THIS DOES — mints a fresh Salesforce access token from the ECA client-credentials app
(`fin/.secrets/finloan-eca.txt`, gitignored) and injects it as an `Authorization: Bearer <token>`
header on the matching connectors (and clears `token_ids`, keeps `bypass_authentication=true`).

⚠️ NON-PERMANENT: a Salesforce client-credentials access token expires (~session lifetime, 30 min–2 h),
so RE-RUN this right before a live demo/recording. The DURABLE fix is a one-time Intercom UI re-auth of
the Salesforce OAuth token (then use `--restore` to point connectors back at it). The secret/token are
never printed, never written to git.

Usage:
  python3 fin/scripts/inject-eca-auth.py --dry-run                 # show what would change
  python3 fin/scripts/inject-eca-auth.py                           # inject into all "Fin " connectors
  python3 fin/scripts/inject-eca-auth.py --name-prefix "Fin Collection"   # only collection connectors
  python3 fin/scripts/inject-eca-auth.py --restore "Salesforce - Production"  # undo: repoint to a named token
"""
import argparse, json, os, re, subprocess, sys, urllib.parse, urllib.request

SECRET_FILE = os.path.join(os.path.dirname(__file__), "..", ".secrets", "finloan-eca.txt")
DEFAULT_TOKEN_URL = "https://trailsignup-2bece91ce034db.my.salesforce.com/services/oauth2/token"


def api(path, method=None, body=None):
    cmd = ["intercom", "api", path, "--json"]
    if method:
        cmd += ["-X", method]
    if body is not None:
        cmd += ["--input", "-"]
    p = subprocess.run(cmd, input=(json.dumps(body) if body is not None else None),
                       capture_output=True, text=True)
    try:
        return json.loads(p.stdout)
    except Exception:
        return {"_raw": (p.stdout or "")[:200], "_err": (p.stderr or "")[:200]}


def read_secret(key):
    with open(SECRET_FILE, "r", encoding="utf-8") as fh:
        text = fh.read()
    m = re.search(key + r"\s*[:=]\s*(\S+)", text, re.IGNORECASE)
    return m.group(1) if m else None


def mint_eca_token():
    cid, csec = read_secret("client_id"), read_secret("client_secret")
    token_url = read_secret("token_url") or DEFAULT_TOKEN_URL
    if not (cid and csec):
        sys.exit("ERROR: client_id/client_secret not found in " + SECRET_FILE)
    data = urllib.parse.urlencode({
        "grant_type": "client_credentials", "client_id": cid, "client_secret": csec,
    }).encode()
    req = urllib.request.Request(token_url, data=data, method="POST")
    with urllib.request.urlopen(req, timeout=30) as resp:
        tok = json.load(resp).get("access_token")
    if not tok:
        sys.exit("ERROR: no access_token from the ECA token endpoint")
    return tok


def matching_connectors(prefix):
    conns = api("/data_connectors?per_page=100").get("data", [])
    return [c for c in conns if (c.get("name") or "").startswith(prefix)]


def patch(cid, headers, token_ids):
    full = api("/data_connectors/%s" % cid)
    payload = {
        "http_method": full.get("http_method", "post"),
        "url": full.get("url"),
        "body": full.get("body"),
        "headers": headers,
        "data_inputs": full.get("data_inputs") or [],
        "response_fields": full.get("response_fields") or [],
        "token_ids": token_ids,
        "bypass_authentication": True,
        "direct_fin_usage": True,
        "state": "live",
    }
    return api("/data_connectors/%s" % cid, method="PATCH", body=payload)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--name-prefix", default="Fin ", help='Only connectors whose name starts with this (default "Fin ")')
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--restore", metavar="TOKEN_NAME", default=None,
                    help="Undo: repoint connectors to the named auth token and drop the injected header")
    args = ap.parse_args()

    conns = matching_connectors(args.name_prefix)
    if not conns:
        print("No connectors match prefix:", args.name_prefix)
        return 1

    if args.restore:
        tokens = api("/auth_tokens").get("data", [])
        tok = next((t for t in tokens if args.restore.lower() in (t.get("name") or "").lower()), None)
        if not tok:
            print("ERROR: no auth token matching", args.restore, "— found:", [t.get("name") for t in tokens])
            return 1
        print("restore → token_ids=[%s] (%s), drop injected Authorization header" % (tok["id"], tok["name"]))
        for c in conns:
            if args.dry_run:
                print("  would restore:", c["name"])
                continue
            headers = [h for h in (c.get("headers") or []) if h.get("name", "").lower() != "authorization"]
            r = patch(c["id"], headers, [tok["id"]])
            print(("OK " if r.get("state") == "live" else "ERR"), c["name"], "state=", r.get("state"))
        return 0

    # inject mode
    tok_value = mint_eca_token()
    print("ECA token minted OK (len %d); injecting into %d connector(s) with prefix %r"
          % (len(tok_value), len(conns), args.name_prefix))
    for c in conns:
        if args.dry_run:
            print("  would inject Authorization: Bearer <token>, token_ids=[] into:", c["name"])
            continue
        headers = [h for h in (c.get("headers") or []) if h.get("name", "").lower() != "authorization"]
        headers.append({"name": "Authorization", "value": "Bearer " + tok_value})
        r = patch(c["id"], headers, [])
        print(("OK " if r.get("state") == "live" else "ERR"), c["name"], "state=", r.get("state"),
              "authHeader=injected" if r.get("state") == "live" else r.get("_raw") or r.get("error"))
    print("Done. NON-PERMANENT (token expires ~session). Re-run before a live demo; "
          "for permanent auth re-auth the Salesforce token in the Intercom UI, then `--restore`.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
