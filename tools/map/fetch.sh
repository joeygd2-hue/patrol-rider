#!/usr/bin/env bash
# Downloads the motorway lines round central Tokyo from OpenStreetMap (Overpass)
# for centrelines.py:  tools/map/fetch.sh all.json
# Only needed to change the corridors; the game is built from centrelines.json.
set -euo pipefail
out="${1:?usage: fetch.sh <out.json>}"
query='[out:json][timeout:120];way["highway"~"^motorway(_link)?$"](35.590,139.725,35.705,139.835);out body geom;'
for host in https://overpass-api.de/api/interpreter https://maps.mail.ru/osm/tools/overpass/api/interpreter; do
	if curl -sf -m 120 -A "road-layout-study/1.0" --data-urlencode "data=$query" "$host" -o "$out" && head -c 1 "$out" | grep -q '{'; then
		echo "$out from $host"
		exit 0
	fi
done
echo "no server answered" >&2
exit 1
