#!/usr/bin/env python3
"""Flag Luau code that writes Roblox properties or calls methods a game script may not use.

Some engine members need a capability that ordinary Scripts and LocalScripts do not have
(PluginOrOpenCloud, InternalTest, ...). Writing one throws at run time, e.g.
`Terrain.Decoration = true` -> "The current thread cannot write 'Decoration' (lacking capability
PluginOrOpenCloud)", which stopped the world build in the engine on 2026-12-22. The offline harness
cannot see capabilities, so this scan runs in tools/check.sh instead.

Data: tools/lint/restricted-members.json, generated from the full API dump
(MaximumADHD/Roblox-Client-Tracker, Full-API-Dump.json). Set such values in default.project.json.

The scan has no types: it reports `<expr>.<Name> = ...` and `<expr>:<Name>(` only when *no* class lets a
game script use a member of that name. A line can opt out with `-- lint: allow-restricted`.

Usage: python3 tools/lint/restricted_writes.py [paths...]   (exit 1 when something is found)
"""

import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]
TABLE = json.loads((ROOT / "tools/lint/restricted-members.json").read_text())


def blocked(section: str) -> dict[str, dict]:
    # InternalTest members live on classes a game cannot create, and their names (Disconnect, Driver)
    # collide with datatype methods the dump does not list, so they are not reported.
    result = {}
    for name, entry in TABLE[section].items():
        real = {cls: caps for cls, caps in entry["blockedOn"].items() if caps != ["InternalTest"]}
        if real and not entry["allowedOn"]:
            result[name] = {"blockedOn": real, "allowedOn": []}
    return result


PROPERTIES = blocked("properties")
FUNCTIONS = blocked("functions")
WRITE = re.compile(r"[\w\)\]]\.([A-Z][A-Za-z0-9]*)\s*=(?!=)")
CALL = re.compile(r"[\w\)\]]:([A-Z][A-Za-z0-9]*)\s*\(")


def describe(entry: dict) -> str:
    return ", ".join(f"{cls} ({'/'.join(caps)})" for cls, caps in list(entry["blockedOn"].items())[:3])


def scan(file: pathlib.Path) -> list[str]:
    out = []
    in_block_comment = False
    for lineno, line in enumerate(file.read_text().splitlines(), 1):
        if in_block_comment:
            if "]]" in line:
                in_block_comment = False
            continue
        if line.lstrip().startswith("--[["):
            in_block_comment = "]]" not in line
            continue
        if "lint: allow-restricted" in line:
            continue
        code = line.split("--", 1)[0]
        rel = file.relative_to(ROOT) if file.is_relative_to(ROOT) else file
        for m in WRITE.finditer(code):
            if m.group(1) in PROPERTIES:
                out.append(f"{rel}:{lineno}: writes {m.group(1)}: needs {describe(PROPERTIES[m.group(1)])}")
        for m in CALL.finditer(code):
            if m.group(1) in FUNCTIONS:
                out.append(f"{rel}:{lineno}: calls {m.group(1)}: needs {describe(FUNCTIONS[m.group(1)])}")
    return out


def main() -> int:
    paths = [pathlib.Path(p).resolve() for p in sys.argv[1:]] or [ROOT / "src"]
    findings = []
    for base in paths:
        files = [base] if base.is_file() else sorted(base.rglob("*.luau"))
        for file in files:
            if "Vendor" not in file.parts:
                findings += scan(file)
    for finding in findings:
        print(finding)
    print(f"restricted members: {len(findings)} finding(s)")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main())
