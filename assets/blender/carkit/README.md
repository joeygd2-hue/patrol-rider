# Car kit

Builds a car from **measured photos** and writes the mesh pack the game loads (`src/shared/CarMeshes/<id>`). No upload needed.
Needs Python 3 with `numpy`, `scipy`, `pillow`. Only `render.py` / `preview.py` need Blender's Python (`bpy`).

The rule: a car is done when its outline, lamps, grille, windows and shut lines lie **on the photo** in the overlay, and it looks
right in the render. Never judge by numbers alone. Three finished examples, copy the structure of the closest one: `cars/vantor.py` (mid-engine wedge, own
cockpit module, **the newest and fastest method, read it first**), `cars/stratos.py` (sports coupe,
digital cabin) and `cars/sentinel.py` (saloon in police trim, analogue cabin with equipment console, computer and partition).
Three cars on one body: `cars/warden.py` (muscle saloon), `cars/patrolman.py` and `cars/warden_srx.py` (widebody) share `cars/warden_body.py`, `muscle.py` (cabin) and the photo set (`PHOTOS`).
Three-row utility: `cars/outrider_hp.py`, with a dash laid out from one interior photo through its solved camera (`muscle_suv.py`), a flat step behind the tailgate (`shelf`) and pressed shapes whose normals follow the shape (`push`).

## Steps for one car

1. **Dimensions.** Published length, width, height, wheelbase, front overhang, tracks, tyre sizes. Tyre radius = rim inch x 12.7 + width x aspect.
2. **Photos.** `python refs.py list "<Commons category>"`, then `python refs.py get <scratch folder> 1280 "<File name.jpg>"` (slow on purpose: the site
   limits requests; one download at a time). Three from Wikimedia Commons of the *same* generation and trim: side, front three-quarter, rear three-quarter; sharp, far away
   rather than close. Keep them in a scratch folder. **Never commit photos.** Note name and focal length (Commons shows EXIF) in the fit file.
3. **Points.** `python photofit.py crop photo.jpg x0,y0,x1,y1 3 20 out.jpg` makes an enlarged crop with a pixel grid. Read 25 to 40 points that are
   visible in two photos, or on both sides of one photo (`F` and `F2`): wheel hubs, lamp tips, plate corners, window corners, grille corners,
   door gaps, exhausts. Write `cars/<id>_fit.json` (format in the header of `photofit.py`).
4. **Cameras.** `python photofit.py cars/<id>_fit.json`. Good: median error under 3 px and a nose at minus the published overhang. A point that is
   off by more than 10 px was read wrongly or is not the same point in both photos. A side photo is usually a telephoto from 15 to 40 m, a few
   degrees off broadside: give a far starting eye (z < 0 when you see the grille, z > 3000 when you see the tail).
   What usually goes wrong here, and the remedy:
   - Wheels are the scale of the car. Trace the **rims** (clean circles of known radius), not the tyre bottoms, and give those points `"weight": 4` and a `"fix"`.
   - In a slanted view the highest pixel of a wheel is **not** the top of the rim. Give 6 to 10 pixels all round the rim edge as `circles` instead (header of `photofit.py`); leave steered front wheels out.
     Leave wheels out of photos where they are steered. A lowered car gets `"drop": <mm>` in its photo entry.
   - A point seen in one photo only does not measure anything. Points on **both** sides of the same photo (`O` and `O2`) do; every photo needs a few.
   - Fix the nose and the tail on the centre line at the published length (`"fix": [0, null, z]`), and give a focal length only if you know it from EXIF.
   - The points agree, but a line that crosses the car lies differently on its left and right half: trace whole lines as `lines` in the fit file and run
     `python linefit.py cars/<id>_fit.json` (15 seconds, after `photofit.py`). It bends the cameras until every line is one symmetric curve in all photos (`fury`: under 1 px).
5. **Cage** (`cage.py`, tables `STA`, `ROWS`, `FRONT`, `REAR`, `TOP`). Rows run from the underside to the belt line; put the first and last station
   on the real front and rear corners, and rows on real creases (`crease_rows`, `crease_vert`). The surface passes exactly through the numbers.
   `photofit.meet` gives the 3D point of two pixels, `Photo.at(u, v, axis, value)` the point of one pixel at a known x, y or z.
   A curved line seen in two photos (chrome strip, crease) can be triangulated the same way, level by level; put the points into `TRACE` as `('F', ('pts',), [(x, y, z), ...])` and the cage goes through them (`monarch`: the C-line).
   Check with `quick.draw` and `quick.silhouette` over the photo (2 seconds) until the outline fits in all three photos.
   **Do not tune the numbers by hand.** Get the tables right to about 60 mm, trace outline, window line, roof rail, sill, bumper edges in all photos as `TRACE`
   and run `python cagefit.py <id>`: it pulls the cage onto the lines in all photos at once (8 seconds, typical error 4 mm) and prints which line does not
   fit; that line was traced wrongly or belongs to another row. Put cage columns on real kinks of the bumpers. `cage()` then ends with `return c.load('<id>')`.
   Rows may also end on the inner columns of the nose and tail (`('row', 4, 'f2', 1)`, `'r2'`), `('post', p, a, b)` follows a vertical edge, and
   `('at', (row, station or 'F' / 'R' / 'f2'), (x, None, z))` holds a place whose size is published (half width at the doors, nose and tail). `FAIR = 4` in the car
   file keeps long panels free of dents between the lines; use it when the reflections are restless (`sentinel_pi`).
   A crease of `3.0` or more is also a hard line in the shading: use it for real body edges, or the car looks like soap.
6. **Details** (`kit.Builder`). Outlines are lists of photo pixels, cut into the surface through that camera:
   `opening` (hole with a wall), `recess` (panel pushed in, painted step), `groove` (closed shut line, returns the panel), `seam` (open shut line),
   `lattice` (diamond mesh for grilles and intakes), `Builder.rim` (outer edge of a patch, for `wall`), `police_wheel` / `oval_wheel` (steel wheels), `clean` (drops slivers, call it last),
   `cut` + `wall` (raised or inset pieces), `bars` (grille), `hexes` (honeycomb from 8 to 16 triangles a cell; the older `honeycomb` needs ten times that), `blade` (aero), `mirror`, `mesh_wheel` / `multi_spoke`, `tyre`, `brake`.
   `B.arch_lip` raises a lip around a wheel arch and turns the body in to the opening; do it before anything is cut. `recess(..., raised=True)` with a negative depth raises a region: the sharp
   step around such a lip, a badge plate. `bricks` in `cars/fury.py` is a running-bond mesh for `B.keep`.
   Pressings (domes, scoops, vents): triangulate their corners first (`photofit.meet` over two or three photos). When the surface itself is wrong there, press it down to a
   table of measured heights (`HOOD_Y` in `cars/fury.py`), and cut the mesh along every sharp edge before pressing, otherwise the edge comes out serrated.
   `cars/stingray.py` has two more: `fold` presses a sharp crease along a traced line and keeps it as a hard line in the shading (with `band` also the narrow face under it, bounded by a second
   hard line: the pressed lines of a bonnet, the edge over a grille), `basin` makes a hollow with sloping painted sides (plate, corner outlets) without the slivers that a `recess` of zero depth at its outline leaves.
   A cage row that runs along the same line must stay under 3.0 there, or both edges fray. Limb traces of one photo can stand 40 mm off at the roof: check the height against two others before trusting it.
   Surfaces that no photo shows square on (bonnet, upper edge of a lamp, haunch) can be 50 mm wrong while every outline fits: solve a line there from three photos, or from both sides of one
   (find x and y at a given z so that all pixels agree), and give the points to the cage as `near`. A lamp that one camera only grazes is cut by two outlines together (`lamps` in `cars/stingray.py`).
7. **Cabin** (`interior.Cabin`): measurements of the car's own cabin; override what differs. Check the `eye` view: the cluster must be visible. A cockpit with
   its own architecture gets a module like `exotic.py` (functions `dashboard`, `screens`, `console`, `shifter`, `steering_wheel`), used through `Cabin(kit=exotic)`.
   `pony.py` is the one of the American sports coupes (double-brow dash, round vents, toggle row, ball lever), `brawler.py` the one of the big muscle coupe (two round dials
   behind one figure-of-eight bezel, centre stack turned to the driver, climate pad on the slope of the console), `manta.py` the one of the low mid-engine coupe (hooded
   digital cluster, screen on a bright ledge, wall with the row of climate keys between the seats, squared wheel; its `Shifter` part are the gear toggles), `samurai.py` the one of
   the Japanese all-wheel-drive coupe (black dash over a leather band, round end vents, arched dial housing with switch pods, screen between key columns, T-lever). Low tail: `line_to` ends the inside lining and
   `shelf` sets the corner of the parcel shelf, or both show through the boot lid.
8. **Look.** `./look.sh <id> <scratch folder> <python with bpy> .02,.02,.025 front rear` builds without triangle reduction and renders small pictures;
   `python overlay.py <id> <photo folder> <scratch folder> <car.pkl>` draws the outlines and shut lines over the photos. Do this after every group of details.
9. **Export.** `python export.py <id> --cache car.pkl` (about 45 s), then `python preview.py car.pkl out.jpg front` (`rear`, `side`, `nose`, `tail`, `high`,
   `eye`, `cabin`, or `photo:<id>:<letter>` = through the camera of a reference photo; `--crop u0,v0,u1,v1` renders a part of the picture for close looks). `--equip <equipment cache>:led,guard` adds police equipment, `--doors r,g,b` paints the doors. Aim for 40,000 to 55,000 triangles in total; raise the allowed error before removing details. Write the
   value into the car file (`ERROR = 2.4` in the warden, default 1.2; `SLIM` for single parts, below), so that a plain `python export.py <id>` always gives the same pack.
   `SLIM = {part: value}`: a number is a factor on the allowed error (`'Trim': 1.1`), a dict sets the reduction directly
   (`'Body': dict(error=1.35, bend=4)`, `'Trim': dict(error=3, angle=26)`). `bend` keeps highlights on tight folds straight for a few triangles
   more. Always look at a render of the reduced car (the `--cache` of `export.py`): zigzag highlights only show there.

## Before a car is called done

Look at `front`, `rear`, `eye` and `cabin` renders **and** both overlays, next to the photos, and go through this list. All of it went wrong once.

- Outline, arches, windows, lamps and grille lie on the photo in the overlay (a few pixels at 1280 px width).
- Nothing hangs out below the body: wheel housing plates end above the sill, the underbody plane stays inside the bumpers, exhaust pipes sit where the photo has them.
- No broken lines: narrow lines are cut with `seam`, `strip` or `groove`, never with `cut(B.line(...))` (that one skips places where the mesh is coarse).
  Pressed lines in body colour: `seam(..., paint=True)`.
  `strip` (and `seam`, which uses it) makes long triangles beside the line shorter by itself, so a line also stays whole where the mesh is coarse; no `refine` before it is needed.
- No splinters: `cut` returns one edge list per piece, and a piece that is cut again gets new vertex numbers. `wall(piece, edges, ...)` with the list of another piece, or of an earlier cut, weaves triangles across the opening. Make the wall before the next cut.
- The **far side** of a slanted photo fits too, not only the near one. Lines traced on the near side leave the corners of nose and tail free to slide along the line of sight:
  they lie on the photo from that side and are still 60 mm too narrow (`regent`). Trace the far outline as `('R', ('limb',), [...])`, and triangulate corners seen on both sides
  by mirroring the second ray. Then compare with the side photo.
- Outlines traced in a slanted photo also hit the far side of the car. Limit them with a tight `B.zone(box=...)`, then look at the rear window and the roof.
- Small shapes (under about 30 mm) need `size=` near a quarter of their width, long ones do not: fine cuts in a lamp cost several hundred triangles.
- Reflections are calm: no dents or kinks beside lamps, arches and pillars. If there are, a cage number is off; fix the number, do not smooth it over.
- Grille pattern is whole to the edge, with a dark plate behind it; lamps have depth and inner detail; plate and handles sit on the surface.
- Lamp colours: most American cars have a red rear turn signal, then set `RED_SIGNALS = True` in the car file.
  The cache remembers it, so `preview.py` shows them red without `--red-signals`.
- Lamp insides: `dish` (kit) makes a reflector bowl with light and dark facets as vertex colours. Do not use `Metal` in small bowls, it mirrors the bowl's own walls and looks shattered.
- From the driver's eye: cluster fully visible above the wheel hub, no daylight or engine parts between dash and windscreen, pillars and mirror in place.
- `python export.py` ends with `problems: []`, 40,000 to 60,000 triangles.

Cabin options for police cars: `layout='police'` (equipment console, computer on a mount), `partition=<z>` (cage behind the front seats), `lever='column'`,
`style='classic'` (saloon dash with round dials), `wheel_style='classic'`, `bright=`, `bolster=`, `upper=`, `lower=`.
Sun visors in the driver's view (low roofs)? `visor=(up, back, depth, tilt, thickness)` lays them flat against the lining (`stingray`).
Dials hidden from the driver (`eye` view)? `cluster_at=(up, back)` moves them, `hood_rise` lifts the hood of the classic dash, `hood_out` (58) is its overhang; a high eye point needs a short one.
`dash=<function(cabin) -> parts>` in the car file gives a car its own dashboard and keeps everything else (`sentinel_pi`); `bulkhead=True` closes the gap below the parcel shelf
(needed when lamps show through the rear side windows); `lining_error=2.0` saves about 1,000 triangles on the inside skin.

Folds in a `recess` (creases along the doors): `lines=[field, ...]` makes the zero lines of the fields edges of the mesh. Crisper than `fine=`, with half the triangles (`regent`: doors 6,700 to 3,300).
`recess(..., sharp=True)` and `arch_lip(..., sharp=True)` keep the outline as a clear edge in the paint instead of a soft bend (`avanti_rs`: bumper around the intakes, flared arches). `Camera.scale` is pixels per mm: divide a pixel distance by it to get mm.

Two-tone wheels: the turned bright faces go into `WheelDisc` (it keeps its colours), the painted rest into `WheelRim`. Faces in the disc do not grow with another rim size.

Points that are visible in only one photo: `photofit.hit(mesh, camera, pixels)` puts them on the finished surface, `photofit.match(a, pixel, b, line)` finds
the place on a line of the second photo that belongs to a pixel of the first.

An edge seen in two photos gives real 3D points (`match`, then `meet`). Put them into `TRACE` as `(None, ('near',), [[x, y, z], ...], weight)`: the surface is pulled
through them, also where no row or station of the cage runs (bonnet vents, fender crests).

**A sister car** (same body, other nose or wing) starts from the finished one: `cars/fury_interceptor.py` takes the fitted cage, cameras and functions of `cars/mustero.py`
(`sides(B, lamp=...)`, `tail(B, own=...)`, `diffuser`) and only models what is different. Lamp parts on a patch that folds over an edge come out ragged when they are cut
from the body mesh; its `sheet()` lays an even, smooth grid through the patch first.

A photo cropped to a wide strip (side views often are) has its optical centre off the middle: give it `"centre": 1` in the fit file, else the camera height comes out wrong.
Straight body lines that come out bowed near the photo's edge are lens distortion: give that photo `"bend": -.03` (try -.06 to .03, keep what lowers its median error).
No photo of the right-hand side? A mirrored copy of a left-hand photo is a full extra view (`dart`, photo I); ignore everything that differs between the sides.

## Rules

- Millimetres; x right, y up, z to the rear; origin on the ground under the front axle. Model the right half (x >= 0); it is mirrored.
- Own names and emblems only: no brand badges, no script, no brand names in part names or files that ship with the game.
- Paint is `Body` / `Body_*`, without colours. `Trim`, `Metal`, `Interior`, tyres, discs and calipers carry vertex colours (0 to 255 through `rgb`).
- `B.whole` holds parts that are not mirrored, `B.empties` the pivots and mounts, `B.wheels` one right-hand wheel per axle, `AXLES` the hub positions.
- Part and empty names: `docs/briefs/round3-contracts.md`, section C3.

## Traffic versions

`python civ.py <body id>` makes the light traffic version of a finished car (about 15 s) and writes `src/shared/CarMeshes/civ_<body id>`. The table
`CIVS` at the top says which police car a body comes from, which wheels it gets and which police parts are left out; `--parts` lists the loose pieces
with their places. Run it again after the police car changed. A new body type also needs an entry in `src/shared/Config/CivilianVehicles.luau` with the
size of the car. The loader merges a pack into ten parts at most and draws the windows opaque.

## Vans, trucks and buses

`python big.py <van | boxtruck | bus | semi>` builds the large traffic vehicles without photos on the desk: `solid.py` makes a solid from the side, top and
front outline (`both` cuts them with one edge radius, `either` melts two solids together, `lean` slopes a curved windscreen), `nets` turns it into a mesh
with smooth normals, and the usual cuts of the kit add windows, doors, lamps and grilles. Sizes are the published ones, in the comment of each function.
`--raw --cache x.pkl` gives a quick look without reduction; look at it with `preview.py x.pkl out.jpg free --eye=<eye x,y,z>,<target x,y,z>,<lens>`.
The left side of the van and the bus is built separately, their doors are only on the right.
Two things to know: faces of two boxes must not lie in the same plane (they flicker), and a cut takes the surface away, so cut doors before a window band that crosses them.

`python3 driver.py` writes the driver's arms for the cockpit view (pack `kit_driver`: two gloves closed round the rim, forearm and
upper arm sleeve). Origins and axes are in its header; `src/client/Cockpit/Arms.luau` holds the same lengths.
