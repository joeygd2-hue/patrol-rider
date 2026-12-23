# Road map

The game's road network follows real Tokyo expressways at true scale (1 stud = 0.28 m): the inner circular
route, the east side down to the bay, the bay straight, the south side and the bridge across the harbour.
Traffic keeps right, so every direction is reversed and the map keeps its shape. Names, signs, buildings
and everything on the road are our own. No file of another game or mod was used.

| Step | Command | Result |
|---|---|---|
| 1. Road lines (only to change the corridors) | `tools/map/fetch.sh all.json` | OpenStreetMap ways, not committed |
| 2. Centre lines | `python3 -I tools/map/centrelines.py all.json tools/map/centrelines.json` | one line per corridor, in metres |
| 3. The map | `python3 -I tools/map/build_map.py tools/map/centrelines.json src/shared/World/Map/MapData.luau` | lanes, ramps, walls, tunnels, start lot, in studs |

Lane widths, shoulders, speed limits, ramps, tunnels and the start lot are set at the top of `build_map.py`.
`src/shared/World/Map/Layout.luau` reads the result; `docs/ARCHITECTURE.md` says what is built from it.

## Licence of the data

The shapes come from OpenStreetMap: **© OpenStreetMap contributors**, available under the
[Open Database License 1.0](https://opendatacommons.org/licenses/odbl/1-0/)
([copyright page](https://www.openstreetmap.org/copyright)). Two duties follow, for as long as the map is used:

- The credit stays visible in the game: on the full-screen map and under Settings (`src/shared/Config/MapCredits.luau`).
- `tools/map/centrelines.json` and `src/shared/World/Map/MapData.luau` are databases derived from it. They stay
  under the ODbL and publicly available (this repository). The rest of the game is not affected.
