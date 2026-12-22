# Garage pictures

The garage list shows a rendered picture of every car instead of building the car for its card.

1. `tools/check.sh build && lune run tools/vehicle/pictures/dump.luau <out> [ids]` dresses each car with the real
   `CarRig` (black and white, light bar, wheels) and writes its triangles and colours.
2. `python tools/vehicle/pictures/render.py` (needs the `bpy` module) renders them, transparent, 768 x 336.
3. `python tools/vehicle/pictures/pack.py <png folder>` writes `src/shared/CarPictures/<id>.luau`
   (384 x 168, palette and run lengths, about 66 KB each).

`src/client/UI/CarPicture.luau` turns a pack into an `EditableImage`. A car without a mesh pack has no picture; the
garage shows it as "coming soon" and the server does not sell it (`PackLibrary.modelled`). Render again whenever a
car's meshes, livery or light bar change.
