# Traffic AI and radar report

All numbers below come from the offline harness (Lune), not from Roblox Studio. Regenerate them with:

```
VERBOSE=1 tools/check.sh test traffic     # model, behaviour, codec, service, client specs (prints the numbers)
VERBOSE=1 tools/check.sh test radar
```

## Model (`src/shared/Traffic/`)

Cars are `(laneId, s, lateral, speed)` agents in flat arrays (`TrafficModel`). They are never physics bodies.
One 20 Hz step (`TrafficStep`) runs in this order:

1. **Awareness.** A player obstacle at light stage 2 or 3 within 450 studs behind a car, in a 30-stud
   corridor and heading the same way, triggers emergency mode. On highway lanes the car moves right and
   slows to 72 %. On streets it pulls to the kerb and stops. It resumes 1.5 s after the unit has passed. Cars
   within 160 studs of a fleeing car slow to 80 % and hold their lane. Cars steered by an incident (override)
   ignore both.
2. **Lane buckets.** Every car is sorted by `s` per lane. A car that is changing lanes also has a "ghost"
   entry in its old lane until `|lateral| < 3`. Player cars are projected onto lanes as obstacles.
3. **Lane changes** (`TrafficLaneChange`, MOBIL). The safety check requires:
   - both new gaps at least the jam distance + 4 studs;
   - nobody forced to brake harder than 12 studs/s² (21 for a fleeing car);
   - followers still on predecessor lanes included.

   The change itself is MOBIL gain + bias − politeness × the new follower's loss, compared with the
   personality's threshold. Biases: keep right, a planned exit, an emergency unit, pulling over, leaving an
   acceleration lane, and, for fleeing cars, the longest open lane. Cars never change into an acceleration
   lane. They change into a deceleration lane only when they take that exit.
4. **Longitudinal** (`TrafficLeaders`, IDM with δ = 4). The minimum acceleration over all leaders wins:
   - the car ahead in the same lane, and in the old lane while changing;
   - the first car of each planned lane up to 4.5 s ahead;
   - cars that just took a sibling branch of a diverge;
   - cars nearer a merge on the other branch (yielding lanes give 60 studs);
   - slower lanes ahead (soft);
   - stop lines.

   A hard advance limit keeps every bumper-to-bumper gap at 1.5 studs or more, so cars cannot collide by
   construction.
   - **Signals.** The yellow decision is latched once, with a firm-stop distance (2 × comfortable decel).
     Red stops anyone who still can.
   - **Stop signs.** A car stops for 1 s, then proceeds.
   - **Crossing conflicts.** A car must reserve its connector. It can only do so when no conflicting
     connector is occupied or reserved and the exit lane has room. The reservation is kept until the car's
     rear clears the intersection.
5. **Movement.** Cars move along a three-lane plan (`TrafficRouting`). Highway cars take each exit with
   probability 0.12; street turns are weighted straight 3 : right 1.2 : left 1. The Proving Grounds and rest
   areas are almost never chosen. Lateral motion, flags and world positions are updated last.

**Pull-over** is a firm, deliberate stop:
- indicator right, then moves to the right lane;
- pulls onto the shoulder (lateral 11, only where the edge lane continues) or to the kerb (4.5);
- stops with hazards on.

`setFleeing(id, true)` and `release(id)` undo it: hazards off, indicator left, and the car merges back only
when the lane is clear. Cars behind a car stopped at the kerb squeeze past at lateral −3.

**Fleeing cars**:
- drive at `maxSpeed × setSpeedFactor` and ignore controls, but still respect reservations;
- pick the escape branch farthest from the nearest player;
- ride the shoulder to pass.

**Crashed cars** brake at 25 studs/s², put their hazards on, and are removed after 25 s.

## Personalities (`Config/TrafficConfig.luau`, studs and seconds)

| | weight | desired speed | T | s0 | a | b | politeness | threshold | cooldown | keep right | weave |
|---|---|---|---|---|---|---|---|---|---|---|---|
| normal | 45 | limit + 3 mph | 1.5 | 6 | 7 | 9 | 0.3 | 1.0 | 8 | 1.0 | 0 |
| cautious | 15 | 0.92 × limit − 2 mph | 2.1 | 9 | 5 | 7 | 0.6 | 2.0 | 14 | 1.5 | 0 |
| impatient | 12 | 1.05 × limit + 6 mph | 1.0 | 4.5 | 9 | 11 | 0.1 | 0.5 | 4 | 0.4 | 0 |
| distracted | 10 | 0.95 × limit, ±12 % wander | 1.8 | 7 | 6 | 9 | 0.3 | 1.4 | 12 | 0.8 | 0.6 |
| speeder | 12 | limit + 10–25 mph (per car) | 1.2 | 5 | 9 | 10 | 0.15 | 0.6 | 5 | 0.5 | 0 |
| aggressive | 6 | 1.1 × limit + 8 mph | 0.8 | 3.5 | 13 | 13 | 0.0 | 0.3 | 3 | 0.2 | 0.15 |

Spawned suspects use the aggressive personality.

Measured on a one-lane ring with a 90 studs/s limit. "Free" is the speed when alone; "gap" is the gap behind
a leader at 40 studs/s:

| | free speed | vs limit | gap |
|---|---|---|---|
| normal | 94.8 | +3.0 mph | 67.0 |
| cautious | 78.5 | −7.2 mph | 95.8 |
| impatient | 104.5 | +9.1 mph | 45.0 |
| distracted | 84.8 | −3.3 mph | 81.4 |
| speeder | 114.2 | +15.2 mph | 53.4 |
| aggressive | 112.6 | +14.1 mph | 35.8 |

## Measured results

| Check | Result |
|---|---|
| Ring fixture, 44 cars, 600 s | 0 overlaps, 0 red violations, 77 lane changes. Mean speed 26 studs/s (queues at the ring's only signal). 4.5 s wall time. |
| City plan, 70 cars, 600 s (`WorldData.get()`) | 0 overlaps, 0 red violations, 5,078 lane transitions, 1,034 lane changes, 164 stop signs served. Longest stop 23.4 s; mean speed 107.8 studs/s. 2 hard-limit clamps. 7.2 s wall time. |
| Signal test (ring, 120 s) | 25 front-bumper crossings, 0 on red, 642 stopped-at-red samples |
| Lane-change safety (40 cars, 300 s) | Smallest new gap: 14.4 studs to the leader, 22.5 studs to the follower |
| Flow recovery (30 cars) | Baseline 90.5 studs/s, 86.4 with a crashed car, 88.1 after it is removed; 0 overlaps |
| Fleeing car in Beltway traffic (30 s) | 135 vs 104 studs/s; it overtook 13 of 24 cars with 0 overlaps |
| Population (one player, after 10 s) | 57 cars; closest spawn 685 studs (minimum 650); cap 70 respected |
| Population (two distant players) | 48 / 22 cars. A density zone with factor 0 gives 0 cars. |
| Snapshot size | 70 cars = 854 bytes, under the 900-byte budget. 104 cars split into 2 packets. |
| Server step, 70 cars | 1.0 ms average over 200 steps in interpreted Lune. This is a hint only; the budget is 1.0 ms in engine. |

## Replication and radar

- **Snapshot records** are 12 bytes, packed by `TrafficCodec`: id, lane, `s` (0.25-stud steps), lateral,
  speed, acceleration, flags and lateral velocity. Snapshots go out at 10 Hz and include cars within
  1,500 studs of each player.
- **Client prediction.** The client predicts with speed and acceleration, extrapolating at most 1 s.
  Corrections blend out with a 0.25 s time constant; errors over 40 studs snap instead.
- **Radar beam.** It is a corridor 30 studs each side of the car's axis, widening by 3° per side, out to
  600 studs (front) or 400 studs (rear). Cross traffic between 45° and 135° is ignored.
- **Speed and targets.** The radar measures closing speed with the moving-mode correction. TARGET is the
  nearest car and FAST is the fastest other car. Auto-lock fires at the player's `radarThreshold` (default
  +15 mph), and a lock is held for 4 s after the car leaves the beam.
- **Server check.** `RadarLock` is recomputed on the server with 1.2 × range and 14 studs of extra width;
  cars outside that are rejected. `RadarService.verify(player, carId, antenna)` returns
  `ok, speed, overLimit`; `getLock(player)` returns the evidence record.

## In-engine checklist (untested in engine)

1. Watch 70 cars on the Beltway at 200 mph:
   - spawn pop-in at 650–1,400 studs against `StreamingTargetRadius`;
   - despawns out of sight;
   - smooth lane changes and connector turns;
   - no jitter at 10 Hz with real latency and packet loss.
2. MicroProfiler: server `TrafficService.step` should stay under 1 ms; client render with 40 models under
   0.8 ms. Check `BulkMoveTo` cost.
3. Collisions with anchored traffic: does `AssemblyLinearVelocity` on an anchored body give a plausible push?
   Check ReportContact false positives and negatives.
4. Signals: queues line up with the TrafficLight models' lamps; check all-way stops and left-turn yielding by
   eye.
5. Emergency yielding at Code 3 on the highway and on streets; a pulled-over car on the shoulder; a suspect
   bolting from a stop.
6. Lamps once the art pass adds `BrakeLamp`, `IndicatorLeft`, `IndicatorRight` and `Headlamp` parts. The
   stub civilian model has none, and its plates are not re-applied to pooled models.
7. Radar against real moving traffic: the beam width on curves, the plate read, and auto-lock behaviour.
