"""Blender script: block-out meshes for the four priority vehicles that follow
"Vehicle mesh contract v1" (docs/LOCAL_SESSION.md) so VehicleBuilder loads them.

    NOT EXECUTED: written on the cloud build machine, which has no Blender.
    The local session should run it once and fix anything Blender rejects:

    blender --background --python assets/blender/build_vehicles.py -- sentinel outrider warden vantor

For each vehicle it builds, in studs (1 Blender unit = 1 stud), origin on the
ground at the centre of the wheelbase/track, forward -Y in Blender (= -Z in
Roblox after the importer's Y-up conversion; check the importer's axis
setting on the first import):
  Body (paintable shell, one material), Trim, Glass, Interior, Wheel (one,
  axle along X, centred on its origin), the twelve lamps, PlateFront/
  PlateRear/ClusterScreen/DashScreen quads, and empties WheelFL/FR/RL/RR,
  SeatDriver, LightbarMount. Shells are lofted from side profiles with a
  bevel modifier (specular highlights need bevels; graphics library note 17).
It exports assets/export/<id>/<id>.fbx and saves assets/blender/<id>/<id>.blend.
These are starting shapes for an artist, not final models.
"""

import math
import os
import sys

import bmesh  # type: ignore  # Blender module
import bpy  # type: ignore  # Blender module

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))

# Dimensions from docs/LOCAL_SESSION.md / VehicleCatalog (studs):
# length, width, height, wheelbase, track, wheel radius, wheel width, ride height,
# hood fraction, deck fraction, beltline fraction, windscreen rake, rear rake
VEHICLES = {
    "sentinel": dict(L=18.6, W=6.8, H=5.2, wb=10.6, track=5.7, r=1.2, ww=0.9, ride=0.75, hood=0.27, deck=0.2, belt=0.58, rake=1.55, rear=1.2),
    "outrider": dict(L=18.8, W=7.0, H=6.6, wb=10.6, track=5.95, r=1.4, ww=1.0, ride=1.1, hood=0.24, deck=0.03, belt=0.58, rake=1.15, rear=0.25),
    "warden": dict(L=18.4, W=6.8, H=5.0, wb=10.5, track=5.8, r=1.25, ww=0.95, ride=0.66, hood=0.29, deck=0.19, belt=0.6, rake=1.7, rear=1.4),
    "vantor": dict(L=16.6, W=7.2, H=4.1, wb=9.7, track=6.1, r=1.3, ww=1.2, ride=0.45, hood=0.21, deck=0.26, belt=0.62, rake=2.0, rear=2.2),
}

LAMPS = ["HeadL", "HeadR", "TailL", "TailR", "BrakeL", "BrakeR", "ReverseL", "ReverseR", "IndicatorFL", "IndicatorFR", "IndicatorRL", "IndicatorRR"]


def material(name, rgb, metallic=0.0, roughness=0.4, alpha=1.0):
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*rgb, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
        mat.blend_method = "BLEND"
    return mat


def new_object(name, mesh):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def box(name, size, location, mat):
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
    bm.to_mesh(mesh)
    bm.free()
    obj = new_object(name, mesh)
    obj.location = location
    obj.data.materials.append(mat)
    return obj


def loft_profile(name, profile, width_at, mat, bevel=0.08):
    """Extrude a closed side profile [(y, z), ...] across X, narrowing with width_at(z)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    left = [bm.verts.new((-width_at(z) / 2, y, z)) for y, z in profile]
    right = [bm.verts.new((width_at(z) / 2, y, z)) for y, z in profile]
    n = len(profile)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((left[i], left[j], right[j], right[i]))
    bm.faces.new(list(reversed(left)))
    bm.faces.new(right)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = new_object(name, mesh)
    obj.data.materials.append(mat)
    mod = obj.modifiers.new("Bevel", "BEVEL")
    mod.width = bevel
    mod.segments = 2
    return obj


def empty(name, location):
    obj = bpy.data.objects.new(name, None)
    obj.empty_display_type = "PLAIN_AXES"
    obj.empty_display_size = 0.3
    obj.location = location
    bpy.context.collection.objects.link(obj)
    return obj


def build(vehicle_id, v):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    paint = material("Paint", (0.9, 0.91, 0.93), 0.0, 0.18)
    trim = material("Trim", (0.03, 0.03, 0.035), 0.0, 0.6)
    glass = material("Glass", (0.02, 0.025, 0.03), 0.0, 0.05, alpha=0.7)
    interior = material("Interior", (0.025, 0.025, 0.03), 0.0, 0.7)
    rubber = material("Rubber", (0.02, 0.02, 0.02), 0.0, 0.9)
    rim = material("Rim", (0.7, 0.72, 0.75), 1.0, 0.25)
    lamp = material("Lamp", (0.9, 0.9, 0.9), 0.0, 0.1)
    screen = material("Screen", (0.0, 0.0, 0.0), 0.0, 0.2)

    L, W, H, r, ride = v["L"], v["W"], v["H"], v["r"], v["ride"]
    belt = v["belt"] * H
    gh = H - belt - 0.18
    front, rear = -L / 2, L / 2  # Blender -Y is forward
    ws_base = front + v["hood"] * L
    ws_top = ws_base + v["rake"] * gh
    rg_base = rear - v["deck"] * L
    rg_top = rg_base - v["rear"] * gh

    # lower body: side profile (y, z) clockwise from the front bumper bottom
    lower = [(front, ride + 0.3), (front + 0.15, belt - 0.15), (front + 0.6, belt), (rear - 0.5, belt), (rear, belt - 0.2), (rear - 0.1, ride + 0.3), (rear - 0.6, ride), (front + 0.6, ride)]
    loft_profile("Body", lower, lambda z: W, paint, 0.12)
    # greenhouse: glass trapezoid with roof
    gw = W * 0.88
    house = [(ws_base, belt), (ws_top, H - 0.18), (rg_top, H - 0.18), (rg_base, belt)]
    loft_profile("Glass", house, lambda z: gw - (z - belt) * 0.15, glass, 0.04)
    box("Trim", (W + 0.06, 0.3, 0.26), (0, front + 0.1, ride + 0.25), trim)
    box("Interior", (gw - 0.4, (rg_top - ws_top) + 1.0, 0.6), (0, (ws_top + rg_top) / 2, belt - 0.2), interior)

    # one wheel at the origin, axle along X
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=v["ww"], location=(0, 0, 0), rotation=(0, math.pi / 2, 0))
    wheel = bpy.context.active_object
    wheel.name = "Wheel"
    wheel.data.materials.append(rubber)
    wheel.data.materials.append(rim)

    for name in LAMPS:
        side = -1 if name.endswith("L") else 1
        y = front - 0.02 if name.startswith(("Head", "IndicatorF")) else rear + 0.02
        z = belt - 0.25 if not name.startswith("Reverse") else belt - 0.55
        x = side * (W / 2 - (0.9 if name.startswith(("Head", "Tail")) else 0.35))
        box(name, (0.9 if name.startswith(("Head", "Tail")) else 0.3, 0.06, 0.22), (x, y, z), lamp)
    box("PlateFront", (1.2, 0.01, 0.6), (0, front - 0.02, ride + 0.6), lamp)
    box("PlateRear", (1.2, 0.01, 0.6), (0, rear + 0.02, ride + 0.65), lamp)
    seat_y = ws_top + 0.6
    box("ClusterScreen", (1.0, 0.01, 0.4), (-gw * 0.24, seat_y - 2.2, belt + 0.05), screen)
    box("DashScreen", (0.8, 0.01, 0.5), (0.15, seat_y - 2.2, belt - 0.05), screen)

    half_wb, half_t = v["wb"] / 2, v["track"] / 2
    for name, (x, y) in {"WheelFL": (-half_t, -half_wb), "WheelFR": (half_t, -half_wb), "WheelRL": (-half_t, half_wb), "WheelRR": (half_t, half_wb)}.items():
        empty(name, (x, y, r))
    empty("SeatDriver", (-gw * 0.24, seat_y, min(ride + 0.9, H - 0.18 - 3.0)))
    empty("LightbarMount", (0, ws_top + (rg_top - ws_top) * 0.35, H))

    out_dir = os.path.join(ROOT, "assets", "export", vehicle_id)
    os.makedirs(out_dir, exist_ok=True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(out_dir, vehicle_id + ".fbx"), apply_scale_options="FBX_SCALE_UNITS", use_mesh_modifiers=True, object_types={"MESH", "EMPTY"})
    blend_dir = os.path.join(HERE, vehicle_id)
    os.makedirs(blend_dir, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(blend_dir, vehicle_id + ".blend"))


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else list(VEHICLES)
    for vid in args:
        build(vid, VEHICLES[vid])
