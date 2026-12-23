#!/usr/bin/env python3
"""Copies chosen parts of an exported mesh pack into the game.

    tools/world/pick_pack.py assets/export/skyline/pack/skyline src/shared/CarMeshes/kit_skyline TowerAMid TowerAMidLensA ...

Every part of a pack is sent to every player, so the game's copy holds only
what the map uses. The target folder is written anew.
"""
import os
import re
import shutil
import sys

source, target, names = sys.argv[1], sys.argv[2], sys.argv[3:]
header = open(os.path.join(source, "init.luau")).read()
line = re.compile(r'\t\t\{ name = "([^"]+)", verts = \d+, tris = (\d+), flags = \d+, chunks = \{([^}]*)\} \},\n')
found = {m.group(1): m for m in line.finditer(header)}
missing = [n for n in names if n not in found]
if missing or not names:
    sys.exit("not in the pack: " + ", ".join(missing) if missing else __doc__)
if os.path.isdir(target):
    if not os.path.exists(os.path.join(target, "init.luau")):
        sys.exit(target + " is not a mesh pack")
    shutil.rmtree(target)
os.makedirs(target)
for name in names:
    for chunk in re.findall(r'"([^"]+)"', found[name].group(3)):
        shutil.copy(os.path.join(source, chunk + ".luau"), target)
header = line.sub(lambda m: m.group(0) if m.group(1) in names else "", header)
header = re.sub(r"triangles = \d+", "triangles = %d" % sum(int(found[n].group(2)) for n in names), header, count=1)
open(os.path.join(target, "init.luau"), "w").write(header)
print(target, len(names), "parts")
