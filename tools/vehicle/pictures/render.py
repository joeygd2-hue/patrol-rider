"""Step 2 of the garage pictures (README.md here): one three-quarter view per dumped car, transparent ground
with a soft contact shadow.

    <python with bpy> render.py <dump folder> <out folder> [--size 768,336] [--samples 48] [car ids...]
"""
import argparse, json, math
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

ap = argparse.ArgumentParser()
ap.add_argument("dump"), ap.add_argument("out"), ap.add_argument("ids", nargs="*")
ap.add_argument("--size", default="768,336"), ap.add_argument("--samples", type=int, default=48)
ap.add_argument("--yaw", type=float, default=42), ap.add_argument("--rise", type=float, default=10)
A = ap.parse_args()
WIDTH, HEIGHT = map(int, A.size.split(","))
Y2Z = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # Roblox (Y up, nose -Z) -> Blender
SURFACE = {  # Roblox material: roughness, metallic, coat
    "SmoothPlastic": (0.32, 0.0, 0.6), "Plastic": (0.5, 0, 0.1), "Glass": (0.05, 0.0, 1.0), "Metal": (0.28, 0.75, 0.0),
    "Rubber": (0.85, 0, 0), "Neon": (0.4, 0, 0), "Fabric": (0.95, 0, 0),
}
LAMPS = {"HeadL": 5, "HeadR": 5}  # emission: the car is parked with its lights on


def linear(c):
    c = np.asarray(c, float)
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def material(part, vertex):
    m = bpy.data.materials.new(part["name"])
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    b = nodes["Principled BSDF"]
    rough, metal, coat = SURFACE.get(part["material"], (0.5, 0, 0))
    b.inputs["Roughness"].default_value, b.inputs["Metallic"].default_value = rough, metal
    b.inputs["Coat Weight"].default_value, b.inputs["Coat Roughness"].default_value = coat, 0.05
    rgb = (*linear(part["color"]), 1)
    b.inputs["Base Color"].default_value = rgb
    if vertex:
        a = nodes.new("ShaderNodeVertexColor")
        a.layer_name = "Col"
        mix = nodes.new("ShaderNodeMix")
        mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
        mix.inputs[0].default_value, mix.inputs[7].default_value = 1, rgb
        links.new(a.outputs[0], mix.inputs[6])
        links.new(mix.outputs[2], b.inputs["Base Color"])
    if part["name"] in LAMPS:
        b.inputs["Emission Color"].default_value = (1, 0.93, 0.82, 1)
        b.inputs["Emission Strength"].default_value = LAMPS[part["name"]]
    if part["transparency"] > 0:
        b.inputs["Alpha"].default_value = 1 - part["transparency"]
    return m


def geometry(entry, blob):
    at, n, t = entry["at"], entry["verts"], entry["tris"]
    v = np.frombuffer(blob, "<f4", n * 3, at).reshape(-1, 3)
    normal = np.frombuffer(blob, "<f4", n * 3, at + n * 12).reshape(-1, 3)
    at += n * 24
    color = None
    if entry["colors"]:
        color = np.frombuffer(blob, "<f4", n * 3, at).reshape(-1, 3)
        at += n * 12
    faces = np.frombuffer(blob, "<u4", t * 3, at).reshape(-1, 3)
    middle = (v.min(0) + v.max(0)) / 2
    return v - middle, normal, color, faces


def shape(part, meshes, blob):
    """Vertices of a part in its own frame, normals, colours, faces."""
    size = np.array(part["size"])
    if part.get("mesh"):
        entry = meshes[part["mesh"] - 1]
        v, normal, color, faces = geometry(entry, blob)
        return v * size / np.array(entry["size"]), normal, color, faces
    corners = np.array([(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)]) * size
    quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    return corners, None, None, np.array([(q[0], q[a], q[a + 1]) for q in quads for a in (1, 2)])


def add(part, meshes, blob):
    v, normal, color, faces = shape(part, meshes, blob)
    faces = faces[(faces[:, 0] != faces[:, 1]) & (faces[:, 1] != faces[:, 2]) & (faces[:, 0] != faces[:, 2])]
    x, y, z, *r = part["cframe"]
    turn = np.array(r).reshape(3, 3)
    me = bpy.data.meshes.new(part["name"])
    me.from_pydata((v @ turn.T + (x, y, z)).tolist(), [], faces.tolist())
    if normal is not None and len(me.polygons) == len(faces):
        me.polygons.foreach_set("use_smooth", [True] * len(faces))
        me.update()
        me.normals_split_custom_set((normal @ turn.T)[faces.ravel()].tolist())
    if color is not None:
        layer = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        layer.data.foreach_set("color", np.concatenate([linear(color), np.ones((len(v), 1))], 1).ravel())
    o = bpy.data.objects.new(part["name"], me)
    o.matrix_world = Y2Z
    me.materials.append(material(part, color is not None))
    bpy.context.collection.objects.link(o)
    return np.array([Y2Z @ Vector(c) for c in (v @ turn.T + (x, y, z))[:: max(1, len(v) // 400)]])


def area(at, target, size, power, color=(1, 1, 1)):
    light = bpy.data.lights.new("area", "AREA")
    light.shape, light.size, light.size_y, light.energy, light.color = "RECTANGLE", *size, power, color
    o = bpy.data.objects.new("area", light)
    o.location = at
    o.rotation_euler = (Vector(target) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)


def render(car):
    d = json.loads((Path(A.dump) / f"{car}.json").read_text())
    blob = (Path(A.dump) / f"{car}.bin").read_bytes()
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine, s.cycles.device, s.cycles.samples, s.cycles.max_bounces = "CYCLES", "CPU", A.samples, 5
    s.cycles.use_denoising = s.cycles.use_adaptive_sampling = True
    s.view_settings.view_transform, s.view_settings.look = "AgX", "AgX - Medium High Contrast"
    s.render.film_transparent = True
    s.render.resolution_x, s.render.resolution_y = WIDTH, HEIGHT
    cloud = np.concatenate([add(p, d["meshes"], blob) for p in d["parts"]])
    low, high = cloud.min(0), cloud.max(0)
    middle = (low + high) / 2
    bpy.ops.mesh.primitive_plane_add(size=400, location=(middle[0], middle[1], low[2]))
    floor = bpy.context.object
    floor.is_shadow_catcher = True
    # the studio in studs (1 stud = 0.28 m): a long soft box over the roof, one each side, a rim behind
    w = bpy.data.worlds.new("w")
    s.world, w.use_nodes = w, True
    back = w.node_tree.nodes["Background"]
    back.inputs[0].default_value, back.inputs[1].default_value = (0.55, 0.62, 0.75, 1), 0.28
    m = Vector(middle)
    area(m + Vector((0, 0, 17)), m, (3.5, 24), 4200)
    area(m + Vector((24, 8, 9)), m, (5, 20), 4600, (1, 0.96, 0.9))
    area(m + Vector((-22, 0, 9)), m, (5, 20), 1800, (0.85, 0.92, 1))
    area(m + Vector((8, 34, 8)), m, (16, 5), 4200)
    # the camera: from the front right corner, as far as the car needs to fill the frame
    yaw, rise = math.radians(A.yaw), math.radians(A.rise)
    toward = Vector((math.sin(yaw) * math.cos(rise), math.cos(yaw) * math.cos(rise), math.sin(rise)))
    c = bpy.data.cameras.new("c")
    c.sensor_fit, c.angle = "HORIZONTAL", math.radians(24)
    o = bpy.data.objects.new("c", c)
    o.rotation_euler = (-toward).to_track_quat("-Z", "Y").to_euler()
    bpy.context.collection.objects.link(o)
    s.camera = o
    view = np.array(o.rotation_euler.to_matrix())  # columns: right, up, back
    q = (cloud - middle) @ view
    tan = math.tan(c.angle / 2) * 0.95
    tall = tan * HEIGHT / WIDTH
    # shift the aim so both sides (and top and bottom) keep the same margin
    aim, distance = np.zeros(2), 0
    for _ in range(12):
        x, y = q[:, 0] - aim[0], q[:, 1] - aim[1]
        distance = max((np.abs(x) / tan + q[:, 2]).max(), (np.abs(y) / tall + q[:, 2]).max())
        k = distance - q[:, 2]
        aim += [((x / k).max() + (x / k).min()) / 2 * distance, ((y / k).max() + (y / k).min()) / 2 * distance]
    o.location = Vector(middle + view @ np.array([aim[0], aim[1], distance]))
    s.render.image_settings.file_format, s.render.image_settings.color_mode = "PNG", "RGBA"
    s.render.filepath = str(Path(A.out).resolve() / f"{car}.png")
    bpy.ops.render.render(write_still=True)
    print("PICTURE", car, d["name"])


Path(A.out).mkdir(parents=True, exist_ok=True)
for car in A.ids or sorted(p.stem for p in Path(A.dump).glob("*.json")):
    render(car)
