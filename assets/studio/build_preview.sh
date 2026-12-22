#!/usr/bin/env bash
# Builds build/PATROLRIDER-preview.rbxlx: the normal game plus the Studio-only mesh preview of one car.
# Usage: assets/studio/build_preview.sh [vehicleId]   (default: sentinel). Nothing is uploaded.
set -euo pipefail
cd "$(dirname "$0")/../.."
ID="${1:-sentinel}"
BLENDER="${BLENDER:-C:/Program Files/Blender Foundation/Blender 5.2/blender.exe}"
OUT="build/preview/DevMeshTemplates"
mkdir -p "$OUT"
"$BLENDER" -b "assets/blender/$ID/$ID.blend" -P assets/blender/preview_export.py -- "$ID" "$OUT" 2>&1 | grep -E "PREVIEW|Error|Traceback" || true
cp assets/studio/DevMeshTemplates.server.luau "$OUT/init.server.luau"
node -e "
const fs=require('fs');
const p=JSON.parse(fs.readFileSync('default.project.json','utf8'));
const fix=n=>{ for(const k of Object.keys(n)){ if(k==='\$path') n[k]='../'+n[k]; else if(n[k]&&typeof n[k]==='object'&&!Array.isArray(n[k])&&!k.startsWith('\$')) fix(n[k]); } };
fix(p.tree);
p.tree.ServerScriptService.DevMeshTemplates={'\$path':'preview/DevMeshTemplates'};
fs.writeFileSync('build/preview.project.json',JSON.stringify(p,null,2));
"
./tools/bin/rojo.exe build build/preview.project.json -o build/PATROLRIDER-preview.rbxlx
