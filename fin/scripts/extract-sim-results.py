#!/usr/bin/env python3
"""Poll Fin simulation runs and extract the full per-turn trace to markdown.

Usage: python3 fin/scripts/extract-sim-results.py <run_id> [<run_id> ...]

For each run it captures (via `fin fin simulations result <id> --json`): the ordered
`events` — customer_message, fin_thoughts (step + reasoning + reasoned steps),
fin_message (reply + applied_guidelines + sources), language_detected, tool/connector
events, and the outcome/assertions. Writes fin/testing/results/run_<id>.md and prints a summary.
Note: Fin sims MOCK connectors, so connector payloads are not live data (see sim-set file).
"""
import json, os, subprocess, sys, time

RESULTS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "testing", "results")


def result(run_id):
    p = subprocess.run(["fin", "fin", "simulations", "result", str(run_id), "--json"],
                       capture_output=True, text=True)
    try:
        return json.loads(p.stdout)
    except Exception:
        return {}


def trace_md(d):
    out = []
    for e in d.get("events", []):
        t = e.get("event_type"); data = e.get("data", {}) or {}
        if t == "customer_message":
            out.append("\n**USER:** " + (data.get("text") or ""))
        elif t == "fin_message":
            ml = data.get("ml_part") or {}
            extra = []
            if ml.get("applied_guidelines"): extra.append("guidelines=" + ",".join(str(g) for g in ml["applied_guidelines"]))
            if ml.get("sources"): extra.append("sources=" + json.dumps(ml["sources"])[:160])
            out.append("**FIN:** " + (data.get("text") or "") + (("  _(" + "; ".join(extra) + ")_") if extra else ""))
        elif t == "fin_thoughts":
            steps = ",".join(s.get("step_number", "?") for s in (data.get("reasoned_step_ids") or []))
            out.append("  - _think [step %s]:_ %s" % (data.get("step_number"), (data.get("step_choice_reasoning") or "")))
        elif t == "language_detected":
            out.append("  - _language: %s (%s)_" % (data.get("language"), data.get("reason")))
        elif any(k in t for k in ("connector", "action", "tool")):
            out.append("  - _%s:_ %s" % (t, json.dumps(data)[:320]))
        else:
            out.append("  - _%s_" % t)
    return "\n".join(out)


def main():
    runs = sys.argv[1:]
    if not runs:
        print("usage: extract-sim-results.py <run_id> ..."); return 2
    os.makedirs(RESULTS, exist_ok=True)
    pending = set(runs); done = {}
    deadline = time.time() + 85
    while pending and time.time() < deadline:
        for rid in list(pending):
            d = result(rid)
            if d.get("status") in ("passed", "failed", "error", "completed"):
                done[rid] = d; pending.discard(rid)
        if pending:
            time.sleep(5)
    print("results -> %s" % os.path.relpath(RESULTS))
    for rid in runs:
        d = done.get(rid) or result(rid)
        name = d.get("simulation_name", "?"); st = d.get("status", "timeout/pending")
        assertion = (d.get("assertions_results") or [{}])[0].get("global", {}).get("status")
        md = "# Simulation run %s — %s\n\n- status: **%s** · assertion: %s · duration: %ss · events: %d\n\n%s\n" % (
            rid, name, st, assertion, d.get("duration_seconds"), len(d.get("events", [])), trace_md(d))
        open(os.path.join(RESULTS, "run_%s.md" % rid), "w", encoding="utf-8").write(md)
        print("  %s  %-46s %s (assert=%s)" % (rid, name[:46], st, assertion))
    return 0


if __name__ == "__main__":
    sys.exit(main())
