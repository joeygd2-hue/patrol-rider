#!/usr/bin/env bash
# Builds build/PATROLRIDER-preview.rbxlx: the normal game plus the Studio-only spawn lot (DevLot), test
# road (DevExpressway) and night look (DevLook), with the Blender road kit. The game ships its own car meshes now, so a car is added only when asked.
# Usage: assets/studio/build_preview.sh [vehicleId]   (default: none). Nothing is uploaded.
set -euo pipefail
cd "$(dirname "$0")/../.."
ID="${1:-}"
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
OUT="build/preview/DevMeshTemplates"
rm -rf "$OUT"
mkdir -p "$OUT/roadkit"
if [ -n "$ID" ]; then
	mkdir -p "$OUT/$ID"
	"$BLENDER" -b "assets/blender/$ID/$ID.blend" -P assets/blender/preview_export.py -- "$ID" "$OUT/$ID" vehicles 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
fi
"$BLENDER" -b assets/blender/roadkit/roadkit.blend -P assets/blender/preview_export.py -- roadkit "$OUT/roadkit" props 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
# the highway pieces
mkdir -p "$OUT/highway"
"$BLENDER" -b assets/blender/highway/highway.blend -P assets/blender/preview_export.py -- highway "$OUT/highway" props 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
# the background buildings
mkdir -p "$OUT/skyline"
"$BLENDER" -b assets/blender/skyline/skyline.blend -P assets/blender/preview_export.py -- skyline "$OUT/skyline" props 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
# the two buildings of the new spawn lot
mkdir -p "$OUT/spawn"
"$BLENDER" -b assets/blender/spawn/spawn.blend -P assets/blender/preview_export.py -- spawn "$OUT/spawn" props 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
# a car body for the spawn yard's showroom and parking rows (my own Sentinel, delivered as a prop)
mkdir -p "$OUT/yardcar"
"$BLENDER" -b assets/blender/sentinel/sentinel.blend -P assets/blender/preview_export.py -- yardcar "$OUT/yardcar" props 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
cp assets/studio/DevMeshTemplates.server.luau "$OUT/init.server.luau"
node -e "
const fs=require('fs');
const p=JSON.parse(fs.readFileSync('default.project.json','utf8'));
const fix=n=>{ for(const k of Object.keys(n)){ if(k==='\$path') n[k]='../'+n[k]; else if(n[k]&&typeof n[k]==='object'&&!Array.isArray(n[k])&&!k.startsWith('\$')) fix(n[k]); } };
fix(p.tree);
p.tree.ServerScriptService.DevMeshTemplates={'\$path':'preview/DevMeshTemplates'};
p.tree.ServerScriptService.DevExpressway={'\$path':'../assets/studio/DevExpressway.server.luau'};
p.tree.ServerScriptService.DevLot={'\$path':'../assets/studio/DevLot.server.luau'};
p.tree.ServerScriptService.DevHighway={'\$path':'../assets/studio/DevHighway.server.luau'};
p.tree.StarterPlayer.StarterPlayerScripts.DevLook={'\$path':'../assets/studio/DevLook.client.luau'};
fs.writeFileSync('build/preview.project.json',JSON.stringify(p,null,2));
"
./tools/bin/rojo.exe build build/preview.project.json -o build/PATROLRIDER-preview.rbxlx
