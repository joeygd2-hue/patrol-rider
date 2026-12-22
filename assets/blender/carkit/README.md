# Car kit

Builds a car from **measured photos** and writes the mesh pack the game loads (`src/shared/CarMeshes/<id>`). No upload needed.
Needs Python 3 with `numpy`, `scipy`, `pillow`. Only `render.py` / `preview.py` need Blender's Python (`bpy`).

The rule: a car is done when its outline, lamps, grille, windows and shut lines lie **on the photo** in the overlay, and it looks
right in the render. Never judge by numbers alone. `cars/stratos.py` is the finished example; copy its structure.

## Steps for one car

1. **Dimensions.** Published length, width, height, wheelbase, front overhang, tracks, tyre sizes. Tyre radius = rim inch x 12.7 + width x aspect.
2. **Photos.** Three from Wikimedia Commons of the *same* generation and trim: side, front three-quarter, rear three-quarter; sharp, far away
   rather than close. Keep them in a scratch folder. **Never commit photos.** Note name and focal length (Commons shows EXIF) in the fit file.
3. **Points.** `python photofit.py crop photo.jpg x0,y0,x1,y1 3 20 out.jpg` makes an enlarged crop with a pixel grid. Read 25 to 40 points that are
   visible in two photos, or on both sides of one photo (`F` and `F2`): wheel hubs, lamp tips, plate corners, window corners, grille corners,
   door gaps, exhausts. Write `cars/<id>_fit.json` (format in the header of `photofit.py`).
4. **Cameras.** `python photofit.py cars/<id>_fit.json`. Good: median error under 3 px and a nose at minus the published overhang. A point that is
   off by more than 10 px was read wrongly or is not the same point in both photos. A side photo is usually a telephoto from 15 to 40 m, a few
   degrees off broadside: give a far starting eye (z < 0 when you see the grille, z > 3000 when you see the tail).
5. **Cage** (`cage.py`, tables `STA`, `ROWS`, `FRONT`, `REAR`, `TOP`). Rows run from the underside to the belt line; put the first and last station
   on the real front and rear corners, and rows on real creases (`crease_rows`, `crease_vert`). The surface passes exactly through the numbers.
   `photofit.meet` gives the 3D point of two pixels, `Photo.at(u, v, axis, value)` the point of one pixel at a known x, y or z.
   Check with `quick.draw` and `quick.silhouette` over the photo (2 seconds) until the outline fits in all three photos.
6. **Details** (`kit.Builder`). Outlines are lists of photo pixels, cut into the surface through that camera:
   `opening` (hole with a wall), `recess` (panel pushed in, painted step), `groove` (closed shut line, returns the panel), `seam` (open shut line),
   `cut` + `wall` (raised or inset pieces), `bars` (grille), `blade` (aero), `mirror`, `mesh_wheel` / `multi_spoke`, `tyre`, `brake`.
7. **Cabin** (`interior.Cabin`): measurements of the car's own cabin; override what differs. Check the `eye` view: the cluster must be visible.
8. **Export.** `python export.py <id> --cache car.pkl` (about 45 s), then `python preview.py car.pkl out.jpg front` (`rear`, `side`, `nose`, `tail`, `high`,
   `eye`, `cabin`). Aim for 40,000 to 55,000 triangles in total; raise `--error` before removing details.

## Rules

- Millimetres; x right, y up, z to the rear; origin on the ground under the front axle. Model the right half (x >= 0); it is mirrored.
- Own names and emblems only: no brand badges, no script, no brand names in part names or files that ship with the game.
- Paint is `Body` / `Body_*`, without colours. `Trim`, `Metal`, `Interior`, tyres, discs and calipers carry vertex colours (0 to 255 through `rgb`).
- `B.whole` holds parts that are not mirrored, `B.empties` the pivots and mounts, `B.wheels` one right-hand wheel per axle, `AXLES` the hub positions.
- Part and empty names: `docs/briefs/round3-contracts.md`, section C3.
