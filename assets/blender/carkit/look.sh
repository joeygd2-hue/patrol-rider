#!/usr/bin/env bash
# look.sh <car> <out folder> <python with bpy> <r,g,b paint> <views...>: builds without reduction and renders small pictures, 2 at a time
set -eu; here=$(cd "$(dirname "$0")" && pwd); car=$1; out=$2; py=$3; paint=$4; shift 4; mkdir -p "$out"; cd "$here"
python3 export.py "$car" --raw --cache "$out/raw.pkl" | cut -c1-400
printf '%s\n' "$@" | xargs -P 2 -I{} "$py" preview.py "$out/raw.pkl" "$out/pv_{}.jpg" {} --samples "${SAMPLES:-8}" --size "${SIZE:-960,560}" --threads 1 --paint "$paint" > "$out/log.txt" 2>&1 || true
grep Error "$out/log.txt" || echo "pictures in $out"
