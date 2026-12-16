#!/usr/bin/env python3
"""Render per-bank Fin procedure files from the templates + a bank config's render_tokens.

Usage:
    python3 fin/scripts/render.py <bank_key>

Reads  fin/config/banks/<bank_key>.yaml   (only its `render_tokens:` block)
       fin/src/procedures/*.yaml           (templates with {{token}} placeholders)
Writes fin/.rendered/<bank_key>/procedures/*.yaml   (concrete, ready to `fin procedures upload`)

Dependency-free (stdlib only — pyyaml is not required). Exits non-zero if any {{placeholder}}
is left unresolved, so it is safe to use as a pre-upload gate.
"""
import os
import re
import sys

FIN_ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))  # .../fin
BANKS_DIR = os.path.join(FIN_ROOT, "config", "banks")
PROC_SRC = os.path.join(FIN_ROOT, "src", "procedures")
PLACEHOLDER = re.compile(r"\{\{\s*([A-Za-z0-9_]+)\s*\}\}")


def load_render_tokens(config_path):
    """Parse the flat `render_tokens:` block from a bank YAML (no pyyaml dependency)."""
    tokens = {}
    in_block = False
    with open(config_path, encoding="utf-8") as handle:
        for line in handle:
            if re.match(r"^render_tokens:\s*(#.*)?$", line):
                in_block = True
                continue
            if in_block:
                if re.match(r"^\S", line):  # a new top-level key ends the block
                    break
                match = re.match(r"^\s+([A-Za-z0-9_]+):\s*(.*?)\s*$", line)
                if match:
                    key, value = match.group(1), match.group(2)
                    if len(value) >= 2 and value[0] in "\"'" and value[-1] == value[0]:
                        value = value[1:-1]
                    tokens[key] = value
    return tokens


def main():
    if len(sys.argv) != 2:
        print("usage: render.py <bank_key>")
        return 2
    bank = sys.argv[1]
    config_path = os.path.join(BANKS_DIR, bank + ".yaml")
    if not os.path.exists(config_path):
        print("no such bank config:", config_path)
        return 1

    tokens = load_render_tokens(config_path)
    out_dir = os.path.join(FIN_ROOT, ".rendered", bank, "procedures")
    os.makedirs(out_dir, exist_ok=True)

    print("bank:", bank, "| render_tokens:", tokens)
    unresolved_total = 0
    for name in sorted(os.listdir(PROC_SRC)):
        if not name.endswith(".yaml"):
            continue
        with open(os.path.join(PROC_SRC, name), encoding="utf-8") as handle:
            text = handle.read()
        text = PLACEHOLDER.sub(lambda m: tokens.get(m.group(1), m.group(0)), text)
        leftover = sorted(set(PLACEHOLDER.findall(text)))
        unresolved_total += len(leftover)
        with open(os.path.join(out_dir, name), "w", encoding="utf-8") as handle:
            handle.write(text)
        flag = ("  UNRESOLVED: " + ", ".join(leftover)) if leftover else ""
        print("  rendered", name + flag)

    print("output:", os.path.relpath(out_dir, os.path.dirname(FIN_ROOT)))
    if unresolved_total:
        print("DONE with %d unresolved placeholder(s) — fix the bank config." % unresolved_total)
        return 1
    print("DONE — all placeholders resolved.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
