"""Sentinel patrol sedan, original design. Builds the model procedurally to "Vehicle mesh contract v1".

    blender -b --factory-startup -P assets/blender/sentinel/build_sentinel.py

Units are studs. In Blender the car faces +Y, left is -X, up is +Z, so the standard
Y-up conversion (x, z, -y) gives Roblox forward -Z and left -X.
Writes sentinel.blend next to this file and sentinel.glb / sentinel.fbx to assets/export/sentinel/.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))

# --- dimensions (VehicleCatalog BODIES.sedan) -------------------------------------------------
L, W, H = 18.6, 6.8, 5.2
WB, TRACK = 10.6, 5.7
R, WW = 1.2, 0.9
HW = 3.36  # body half width at its widest (mirrors reach 3.5)
ARCH = R + 0.17

# --- colours (linear) -------------------------------------------------------------------------
PAINT = (1.0, 1.0, 1.0, 1)  # tinted by the part colour in game
BLACK = (0.014, 0.014, 0.017, 1)  # fixed black panels of the two-tone scheme
DARK = (0.012, 0.012, 0.014, 1)
CHROME = (0.55, 0.57, 0.60, 1)
GLASS = (0.015, 0.02, 0.025, 1)
TYRE = (0.02, 0.02, 0.02, 1)
RIM = (0.62, 0.64, 0.67, 1)
DISC = (0.22, 0.22, 0.23, 1)
SEAT = (0.035, 0.035, 0.04, 1)
DASH = (0.02, 0.02, 0.022, 1)
FLOOR = (0.012, 0.012, 0.012, 1)
LINER = (0.16, 0.16, 0.17, 1)
CARD = (0.045, 0.045, 0.05, 1)


def lerp(a, b, t):
    return a + (b - a) * t


def vlerp(a, b, t):
    return Vector(a).lerp(Vector(b), t)


class Builder:
    """One bmesh with a per-corner colour layer."""

    def __init__(self):
        self.bm = bmesh.new()
        self.col = self.bm.loops.layers.float_color.new("Col")

    def paint(self, faces, color):
        for f in faces:
            for loop in f.loops:
                loop[self.col] = color

    def quad_grid(self, rows, color, flip=False):
        verts = [[self.bm.verts.new(p) for p in row] for row in rows]
        faces = []
        for i in range(len(verts) - 1):
            for j in range(len(verts[i]) - 1):
                loop = (verts[i][j], verts[i][j + 1], verts[i + 1][j + 1], verts[i + 1][j])
                faces.append(self.bm.faces.new(tuple(reversed(loop)) if flip else loop))
        self.paint(faces, color)
        return faces

    def box(self, size, loc, color, bevel=0.0, rot=None, segments=2):
        mat = Matrix.Translation(loc) @ (rot or Matrix.Identity(4)) @ Matrix.Diagonal((*size, 1))
        geom = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        verts = geom["verts"]
        faces = list({f for v in verts for f in v.link_faces})
        if bevel > 0:
            edges = list({e for v in verts for e in v.link_edges})
            out = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=segments, affect="EDGES", profile=0.5)
            faces = list({f for f in out["faces"]} | {f for f in faces if f.is_valid})
            faces = list({f for v in {v for f in faces for v in f.verts} for f in v.link_faces})
        self.paint(faces, color)
        return faces

    def cylinder(self, radius, depth, loc, axis, color, segments=20, caps=True, radius2=None, flip=False):
        rot = {"X": Matrix.Rotation(math.pi / 2, 4, "Y"), "Y": Matrix.Rotation(-math.pi / 2, 4, "X"), "Z": Matrix.Identity(4)}[axis]
        geom = bmesh.ops.create_cone(self.bm, cap_ends=caps, cap_tris=False, segments=segments, radius1=radius, radius2=radius if radius2 is None else radius2, depth=depth, matrix=Matrix.Translation(loc) @ rot)
        faces = list({f for v in geom["verts"] for f in v.link_faces})
        if flip:
            bmesh.ops.reverse_faces(self.bm, faces=faces)
        self.paint(faces, color)
        return faces

    def revolve_x(self, profile, color_fn, segments=28):
        """profile: [(x, r)], revolved about the X axis."""
        rings = []
        for s in range(segments):
            a = 2 * math.pi * s / segments
            rings.append([self.bm.verts.new((x, r * math.cos(a), r * math.sin(a))) for x, r in profile])
        for s in range(segments):
            a, b = rings[s], rings[(s + 1) % segments]
            for k in range(len(profile) - 1):
                f = self.bm.faces.new((a[k], a[k + 1], b[k + 1], b[k]))
                self.paint([f], color_fn(k))

    def finish(self, name, sharp_angle=35.0):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        for f in bm.faces:
            f.smooth = True
        limit = math.radians(sharp_angle)
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > limit:
                e.smooth = False
        bmesh.ops.triangulate(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        return obj


def material(name, base=None, vertex=True, metallic=0.0, roughness=0.5, emission=None, alpha=1.0, coat=0.0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get("Principled BSDF")
    if vertex:
        attr = tree.nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Col"
        tree.links.new(attr.outputs["Color"], bsdf.inputs["Base Color"])
    if base:
        bsdf.inputs["Base Color"].default_value = base
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if coat and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat
        bsdf.inputs["Coat Roughness"].default_value = 0.05
    if emission:
        bsdf.inputs["Emission Color"].default_value = emission
        bsdf.inputs["Emission Strength"].default_value = 4.0
    if alpha < 1:
        bsdf.inputs["Alpha"].default_value = alpha
    return mat


# --- lower body -------------------------------------------------------------------------------
# (y, half width, bottom z, shoulder z, deck z, crown)
STATIONS = [
    (-9.30, 2.80, 1.05, 2.98, 2.98, 0.00),
    (-9.12, 3.16, 0.92, 3.18, 3.28, 0.03),
    (-8.55, 3.31, 0.82, 3.27, 3.42, 0.05),
    (-7.00, HW, 0.76, 3.30, 3.46, 0.07),
    (-5.60, HW, 0.75, 3.30, 3.46, 0.07),
    (-3.00, HW, 0.75, 3.28, 3.22, 0.00),
    (0.50, HW, 0.75, 3.24, 3.18, 0.00),
    (3.30, HW, 0.75, 3.20, 3.26, 0.07),
    (5.50, 3.34, 0.75, 3.06, 3.14, 0.09),
    (7.80, 3.28, 0.80, 2.86, 2.94, 0.08),
    (8.80, 3.12, 0.88, 2.70, 2.76, 0.05),
    (9.15, 2.92, 0.95, 2.58, 2.60, 0.02),
    (9.30, 2.58, 1.08, 2.46, 2.46, 0.00),
]


def half_section(w, zb, zs, zt, crown):
    zmid = zb + 0.45 * (zs - zb)
    return [(0.0, zb), (w * 0.86, zb), (w * 0.975, zb + 0.32), (w, zmid), (w * 0.99, zs - 0.28), (w * 0.93, zs), (w * 0.80, zt), (0.0, zt + crown)]


def build_lower():
    bm = bmesh.new()
    rings = []
    for y, w, zb, zs, zt, crown in STATIONS:
        half = half_section(w, zb, zs, zt, crown)
        pts = [(x, y, z) for x, z in half] + [(-x, y, z) for x, z in reversed(half[1:-1])]
        rings.append([bm.verts.new(p) for p in pts])
    n = len(rings[0])
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    crease = bm.edges.layers.float.new("crease_edge")
    for ring in (rings[0], rings[-1]):
        for k in range(n):
            edge = bm.edges.get((ring[k], ring[(k + 1) % n]))
            if edge:
                edge[crease] = 0.55
    for a, b in zip(rings, rings[1:]):  # shoulder character line
        for k in (3, n - 3):
            edge = bm.edges.get((a[k], b[k]))
            if edge:
                edge[crease] = 0.30
        for k in (5, n - 5):
            edge = bm.edges.get((a[k], b[k]))
            if edge:
                edge[crease] = 0.45
    mesh = bpy.data.meshes.new("LowerCage")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("LowerCage", mesh)
    bpy.context.collection.objects.link(obj)
    sub = obj.modifiers.new("Subsurf", "SUBSURF")
    sub.levels = 2
    sub.render_levels = 2

    cutters = []
    for y in (-WB / 2, WB / 2):
        cb = bmesh.new()
        bmesh.ops.create_cone(cb, cap_ends=True, segments=40, radius1=ARCH, radius2=ARCH, depth=W + 2, matrix=Matrix.Translation((0, y, R)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        cm = bpy.data.meshes.new("Cutter")
        cb.to_mesh(cm)
        cb.free()
        cutter = bpy.data.objects.new("Cutter", cm)
        bpy.context.collection.objects.link(cutter)
        cutters.append(cutter)
        mod = obj.modifiers.new("Arch", "BOOLEAN")
        mod.operation = "DIFFERENCE"
        mod.solver = "EXACT"
        mod.object = cutter
    dg = bpy.context.evaluated_depsgraph_get()
    result = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    for cutter in cutters:
        bpy.data.objects.remove(cutter)
    bpy.data.objects.remove(obj)
    return result


# --- greenhouse -------------------------------------------------------------------------------
BELT_X, ROOF_X, ROOF_Z = 2.97, 2.47, 5.08
LINES = {  # (belt y, roof y)
    "C_out": (-5.90, -3.30),
    "C_in": (-4.95, -2.62),
    "B_r": (-1.05, -1.05),
    "B_f": (-0.68, -0.68),
    "A_in": (3.52, 0.80),
    "A_out": (4.00, 1.00),
}
ORDER = ["C_out", "C_in", "B_r", "B_f", "A_in", "A_out"]
T_ROWS = [0.0, 0.035, 0.91, 1.0]
S_COLS = [0.0, 0.05, 0.25, 0.5, 0.75, 0.95, 1.0]


def belt_z(y):
    return lerp(3.36, 3.10, (y + 5.9) / 9.9)


def side_point(name, t, side):
    yb, yr = LINES[name]
    pb = Vector((side * BELT_X, yb, belt_z(yb)))
    pr = Vector((side * ROOF_X, yr, ROOF_Z))
    p = pb.lerp(pr, t)
    p.x += side * 0.10 * math.sin(math.pi * t)  # slight barrel shape to the side glass
    return p


def cross_point(name, s, t, bulge):
    left, right = side_point(name, t, -1), side_point(name, t, 1)
    p = left.lerp(right, s)
    k = 1 - (2 * s - 1) ** 2
    p.y += bulge * k
    p.z += 0.13 * k * t
    return p


def build_greenhouse():
    """Returns (frame builder -> Body colour, glass builder, inner shell builder)."""
    frame, glass, inner = Builder(), Builder(), Builder()
    cabin_centre = Vector((0, -1.0, 3.6))

    def emit(rows, is_glass, outward_hint, color=PAINT):
        target = glass if is_glass else frame
        faces = target.quad_grid(rows, GLASS if is_glass else color)
        for f in faces:
            f.normal_update()
            if f.normal.dot(outward_hint(f.calc_center_median())) < 0:
                f.normal_flip()
        if not is_glass:
            shrunk = [[cabin_centre + (Vector(p) - cabin_centre) * 0.985 for p in row] for row in rows]
            for f in inner.quad_grid(shrunk, LINER):
                f.normal_update()
                if f.normal.dot(outward_hint(f.calc_center_median())) > 0:
                    f.normal_flip()

    away = lambda c: c - cabin_centre  # noqa: E731
    for side in (-1, 1):
        for a, b in zip(ORDER, ORDER[1:]):
            window = (a, b) in (("C_in", "B_r"), ("B_f", "A_in"))
            for t0, t1 in zip(T_ROWS, T_ROWS[1:]):
                steps = 4 if (t0, t1) == (0.035, 0.91) else 1
                ts = [lerp(t0, t1, i / steps) for i in range(steps + 1)]
                rows = [[side_point(a, t, side), side_point(b, t, side)] for t in ts]
                dark = (a, b) == ("B_r", "B_f") or (window and steps != 4)
                emit(rows, window and steps == 4, away, BLACK if dark else PAINT)
    for name, bulge in (("A_out", 0.32), ("C_out", -0.26)):
        for t0, t1 in zip(T_ROWS, T_ROWS[1:]):
            steps = 4 if (t0, t1) == (0.035, 0.91) else 1
            ts = [lerp(t0, t1, i / steps) for i in range(steps + 1)]
            for s0, s1 in zip(S_COLS, S_COLS[1:]):
                rows = [[cross_point(name, s0, t, bulge), cross_point(name, s1, t, bulge)] for t in ts]
                emit(rows, steps == 4 and 0.05 <= s0 and s1 <= 0.95, away)
    # roof
    roof_lines = [("C_out", -0.26), ("B_r", 0.0), ("B_f", 0.0), ("A_out", 0.32)]
    rows = [[cross_point(name, s, 1.0, bulge) for s in S_COLS] for name, bulge in roof_lines]
    emit(rows, False, away)
    return frame, glass, inner


# --- projection helpers -----------------------------------------------------------------------
class Surface:
    def __init__(self, obj):
        dg = bpy.context.evaluated_depsgraph_get()
        self.tree = BVHTree.FromObject(obj, dg)

    def hit(self, origin, direction):
        loc, normal, _, _ = self.tree.ray_cast(Vector(origin), Vector(direction))
        return loc, normal

    def patch(self, builder, face, u_range, v_range, nu, nv, color, lift=0.012):
        """Project a grid onto the body. face: front/rear/left/right/top. Returns faces."""
        rows = []
        for j in range(nv + 1):
            v = lerp(v_range[0], v_range[1], j / nv)
            row = []
            for i in range(nu + 1):
                u = lerp(u_range[0], u_range[1], i / nu)
                if face == "front":
                    origin, direction = (u, 14, v), (0, -1, 0)
                elif face == "rear":
                    origin, direction = (u, -14, v), (0, 1, 0)
                elif face == "left":
                    origin, direction = (-8, u, v), (1, 0, 0)
                elif face == "right":
                    origin, direction = (8, u, v), (-1, 0, 0)
                else:
                    origin, direction = (u, v, 9), (0, 0, -1)
                loc, normal = self.hit(origin, direction)
                if loc is None:
                    return []
                row.append(loc + normal * lift)
            rows.append(row)
        faces = builder.quad_grid(rows, color)
        want = {"front": (0, 1, 0), "rear": (0, -1, 0), "left": (-1, 0, 0), "right": (1, 0, 0), "top": (0, 0, 1)}[face]
        for f in faces:
            f.normal_update()
            if f.normal.dot(Vector(want)) < 0:
                f.normal_flip()
        return faces


def single(name, build, sharp=35.0):
    b = Builder()
    build(b)
    return b.finish(name, sharp)


# --- build ------------------------------------------------------------------------------------
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "NONE"

    # Body = lower shell (with the cabin opening cut) + greenhouse frame
    lower_mesh = build_lower()
    frame, glass, inner = build_greenhouse()
    body = Builder()
    start = len(body.bm.faces)
    body.bm.from_mesh(lower_mesh)
    body.bm.faces.ensure_lookup_table()
    doomed = []
    for f in body.bm.faces:
        c = f.calc_center_median()
        if f.normal.z > 0.5 and -5.45 < c.y < 3.55 and abs(c.x) < 2.52 and c.z > 2.9:
            doomed.append(f)
    bmesh.ops.delete(body.bm, geom=doomed, context="FACES")
    for f in body.bm.faces:
        c = f.calc_center_median()
        door = -3.72 < c.y < 3.42 and c.z > 1.14
        body.paint([f], PAINT if door else BLACK)
    frame_mesh = bpy.data.meshes.new("tmp")
    frame.bm.to_mesh(frame_mesh)
    body.bm.from_mesh(frame_mesh)
    body_obj = body.finish("Body", 32.0)
    glass_obj = glass.finish("Glass", 40.0)
    surf = Surface(body_obj)

    # Trim: grille, intakes, seams, mirrors, handles, liners, exhausts, spotlights, skirts
    def trim(b):
        surf.patch(b, "front", (-2.48, 2.48), (2.00, 2.31), 14, 2, DARK)
        surf.patch(b, "front", (-2.30, 2.30), (1.14, 1.64), 12, 2, DARK)
        for z in (1.30, 1.47):
            surf.patch(b, "front", (-2.22, 2.22), (z - 0.022, z + 0.022), 12, 1, CHROME, 0.02)
        surf.patch(b, "front", (-0.20, 0.20), (2.08, 2.23), 2, 1, CHROME, 0.02)
        surf.patch(b, "rear", (-2.62, 2.62), (2.40, 2.78), 14, 2, DARK)
        surf.patch(b, "rear", (-2.30, 2.30), (1.12, 1.52), 12, 2, DARK)
        for face in ("left", "right"):
            for y, z0 in ((3.42, 1.02), (-0.86, 1.02), (-3.72, 2.46)):
                surf.patch(b, face, (y - 0.02, y + 0.02), (z0, 3.12), 1, 8, DARK, 0.008)
            surf.patch(b, face, (-3.70, 3.40), (0.80, 1.04), 6, 1, DARK, 0.010)
            for y in (-0.30, -3.20):
                loc, normal = surf.hit((-8 if face == "left" else 8, y, 2.92), (1 if face == "left" else -1, 0, 0))
                if loc:
                    b.box((0.06, 0.62, 0.11), loc + normal * 0.03, CHROME, 0.02)
        for x in (-2.58, 2.58):
            surf.patch(b, "top", (x - 0.018, x + 0.018), (3.95, 8.55), 1, 10, DARK, 0.008)
        surf.patch(b, "top", (-2.58, 2.58), (8.55, 8.59), 10, 1, DARK, 0.008)
        surf.patch(b, "top", (-2.70, 2.70), (-6.32, -6.28), 10, 1, DARK, 0.008)
        for side in (-1, 1):
            b.box((0.46, 0.40, 0.30), (side * 3.25, 3.30, 3.42), DARK, 0.08)
            b.box((0.34, 0.14, 0.09), (side * 3.02, 3.34, 3.30), DARK, 0.02)
            b.box((0.36, 0.02, 0.21), (side * 3.25, 3.095, 3.42), CHROME, 0.0)
            # A-pillar spotlight
            b.cylinder(0.17, 0.26, (side * 3.02, 3.62, 3.62), "Y", CHROME, 14)
            b.cylinder(0.035, 0.30, (side * 2.96, 3.60, 3.44), "Z", DARK, 8)
            for y in (-WB / 2, WB / 2):
                arc = [math.radians(-14 + 208 * i / 18) for i in range(19)]
                rr = ARCH - 0.015
                rows = [[(side * 1.95, y + rr * math.cos(a), R + rr * math.sin(a)), (side * 3.24, y + rr * math.cos(a), R + rr * math.sin(a))] for a in arc]
                for f in b.quad_grid(rows, DARK):
                    f.normal_update()
                    if f.normal.dot(Vector((0, y, R)) - f.calc_center_median()) < 0:
                        f.normal_flip()
                cap = b.bm.faces.new([b.bm.verts.new((side * 1.95, y + rr * math.cos(a), R + rr * math.sin(a))) for a in arc])
                cap.normal_update()
                if cap.normal.x * side < 0:
                    cap.normal_flip()
                b.paint([cap], DARK)
            b.cylinder(0.17, 0.34, (side * 1.55, -9.22, 1.22), "Y", CHROME, 14)
            b.cylinder(0.13, 0.36, (side * 1.55, -9.23, 1.22), "Y", DARK, 14)

    trim_obj = single("Trim", trim)

    # Lamps: thin LED strips that follow the body
    lamp_specs = {
        "Head": ("front", (1.22, 2.44), (2.08, 2.24), (1, 1, 0.96, 1)),
        "IndicatorF": ("front", (1.22, 2.44), (1.90, 1.965), (1, 0.55, 0.08, 1)),
        "Tail": ("rear", (0.14, 2.46), (2.63, 2.73), (0.75, 0.02, 0.02, 1)),
        "Brake": ("rear", (1.24, 2.46), (2.46, 2.56), (0.9, 0.03, 0.03, 1)),
        "Reverse": ("rear", (0.50, 0.84), (2.46, 2.56), (0.95, 0.95, 0.95, 1)),
        "IndicatorR": ("rear", (2.49, 2.61), (2.46, 2.73), (1, 0.5, 0.06, 1)),
    }
    lamps = []
    for base, (face, (x0, x1), zr, color) in lamp_specs.items():
        for suffix, sign in (("L", -1), ("R", 1)):
            name = {"IndicatorF": "IndicatorF" + suffix, "IndicatorR": "IndicatorR" + suffix}.get(base, base + suffix)
            xr = (x0 * sign, x1 * sign) if sign > 0 else (-x1, -x0)
            obj = single(name, lambda b, face=face, xr=xr, zr=zr, color=color: surf.patch(b, face, xr, zr, 8, 1, color, 0.024))
            lamps.append((obj, color))

    # Plates and screens (flat quads)
    def quad(name, centre, width, height, normal_y):
        def make(b):
            cx, cy, cz = centre
            rows = [[(cx - width / 2, cy, cz - height / 2), (cx + width / 2, cy, cz - height / 2)], [(cx - width / 2, cy, cz + height / 2), (cx + width / 2, cy, cz + height / 2)]]
            for f in b.quad_grid(rows, (0.9, 0.9, 0.9, 1)):
                f.normal_update()
                if f.normal.y * normal_y < 0:
                    f.normal_flip()
        return single(name, make)

    front_hit, _ = surf.hit((0, 14, 1.42), (0, -1, 0))
    rear_hit, _ = surf.hit((0, -14, 1.95), (0, 1, 0))
    plate_front = quad("PlateFront", (0, front_hit.y + 0.035, 1.42), 1.30, 0.62, 1)
    plate_rear = quad("PlateRear", (0, rear_hit.y - 0.035, 1.95), 1.30, 0.62, -1)
    cluster = quad("ClusterScreen", (-1.45, 2.98, 3.02), 0.92, 0.36, -1)
    dash = quad("DashScreen", (0.0, 2.96, 2.86), 1.05, 0.56, -1)

    # Interior
    def interior(b):
        inner_mesh = bpy.data.meshes.new("tmp2")
        inner.bm.to_mesh(inner_mesh)
        b.bm.from_mesh(inner_mesh)
        b.paint(b.bm.faces, LINER)
        # tub (inward facing): floor, sides, firewall, rear wall
        x, y0, y1, z0, z1 = 2.86, -5.55, 3.80, 0.98, 3.20
        b.quad_grid([[(-x, y0, z0), (x, y0, z0)], [(-x, y1, z0), (x, y1, z0)]], FLOOR)
        b.quad_grid([[(-x, y0, z0), (-x, y1, z0)], [(-x, y0, z1), (-x, y1, z1)]], CARD)
        b.quad_grid([[(x, y1, z0), (x, y0, z0)], [(x, y1, z1), (x, y0, z1)]], CARD)
        b.quad_grid([[(-x, y1, z0), (x, y1, z0)], [(-x, y1, z1), (x, y1, z1)]], DASH)
        b.quad_grid([[(x, y0, z0), (-x, y0, z0)], [(x, y0, z1), (-x, y0, z1)]], CARD)
        # rear shelf and dashboard
        b.box((5.7, 1.0, 0.10), (0, -5.0, 3.22), DASH, 0.03)
        b.box((5.72, 1.35, 0.95), (0, 3.20, 2.62), DASH, 0.16, segments=3)
        b.box((1.50, 0.70, 0.36), (-1.45, 3.05, 3.16), DASH, 0.12, segments=3)
        b.box((1.25, 0.14, 0.72), (0.0, 2.50, 2.86), DARK, 0.04)
        b.box((1.05, 4.6, 0.62), (0, 0.9, 1.50), CARD, 0.08)
        b.box((0.60, 1.3, 0.16), (0, 0.2, 1.90), DASH, 0.05)
        # steering wheel + column
        tilt = Matrix.Rotation(math.radians(-68), 4, "X")
        ring = bmesh.ops.create_circle(b.bm, segments=20, radius=0.62, matrix=Matrix.Translation((-1.45, 2.10, 2.78)) @ tilt)
        del ring
        wheel_centre = Vector((-1.45, 2.10, 2.78))
        normal = tilt.to_3x3() @ Vector((0, 0, 1))
        u = Vector((1, 0, 0))
        v = normal.cross(u).normalized()
        segs, minor = 20, 8
        grid = []
        for i in range(segs + 1):
            a = 2 * math.pi * i / segs
            centre = wheel_centre + (u * math.cos(a) + v * math.sin(a)) * 0.62
            radial = (u * math.cos(a) + v * math.sin(a))
            row = []
            for j in range(minor + 1):
                c = 2 * math.pi * j / minor
                row.append(centre + (radial * math.cos(c) + normal * math.sin(c)) * 0.075)
            grid.append(row)
        b.quad_grid(grid, DARK)
        b.box((1.20, 0.10, 0.14), wheel_centre, DARK, 0.03, rot=tilt)
        b.box((0.34, 0.14, 0.34), wheel_centre + normal * 0.02, CARD, 0.06, rot=tilt)
        b.cylinder(0.10, 0.95, wheel_centre + Vector((0, 0.42, 0.17)), "Y", DARK, 10)
        # seats
        recline = Matrix.Rotation(math.radians(-14), 4, "X")
        for sx in (-1.45, 1.45):
            b.box((1.75, 2.05, 0.42), (sx, 0.25, 1.52), SEAT, 0.14, segments=3)
            b.box((1.70, 0.44, 2.15), (sx, -1.02, 2.62), SEAT, 0.16, rot=recline, segments=3)
            b.box((0.86, 0.34, 0.50), (sx, -1.36, 3.98), SEAT, 0.13, rot=recline, segments=3)
        b.box((5.30, 1.95, 0.44), (0, -3.25, 1.52), SEAT, 0.14, segments=3)
        b.box((5.30, 0.46, 2.00), (0, -4.42, 2.52), SEAT, 0.16, rot=recline, segments=3)
        # partition bar (patrol car cage, simple)
        b.box((5.6, 0.08, 0.10), (0, -1.62, 3.55), DARK, 0.02)

    interior_obj = single("Interior", interior, 40.0)

    # Wheel (outer face toward +X)
    def wheel(b):
        tyre = [(-0.45, 0.88), (-0.45, 1.04), (-0.40, 1.14), (-0.28, 1.195), (0.28, 1.195), (0.40, 1.14), (0.45, 1.04), (0.45, 0.88)]
        b.revolve_x(tyre, lambda k: TYRE, 24)
        barrel = [(0.45, 0.88), (0.43, 0.82), (0.22, 0.79), (-0.40, 0.79), (-0.45, 0.88)]
        b.revolve_x(barrel, lambda k: RIM if k < 2 else DISC, 24)
        b.cylinder(0.66, 0.06, (0.10, 0, 0), "X", DISC, 20)
        b.cylinder(0.19, 0.16, (0.36, 0, 0), "X", RIM, 12)
        for i in range(5):
            a = 2 * math.pi * i / 5
            rot = Matrix.Rotation(a, 4, "X")
            for off in (-0.095, 0.095):
                b.box((0.10, 0.075, 0.70), rot @ Vector((0.35, off, 0.47)), RIM, 0.0, rot=rot)

    wheel_obj = single("Wheel", wheel, 30.0)

    # empties
    def empty(name, loc):
        obj = bpy.data.objects.new(name, None)
        obj.empty_display_type = "PLAIN_AXES"
        obj.empty_display_size = 0.3
        obj.location = loc
        bpy.context.collection.objects.link(obj)

    for name, (x, y) in {"WheelFL": (-TRACK / 2, WB / 2), "WheelFR": (TRACK / 2, WB / 2), "WheelRL": (-TRACK / 2, -WB / 2), "WheelRR": (TRACK / 2, -WB / 2)}.items():
        empty(name, (x, y, R))
    empty("SeatDriver", (-1.45, -0.15, 1.78))
    empty("LightbarMount", (0, -0.9, H + 0.02))

    # materials
    paint = material("Paint", metallic=0.0, roughness=0.22, coat=1.0)
    for obj, mat in (
        (body_obj, paint),
        (glass_obj, material("Glass", roughness=0.03, metallic=0.2)),
        (trim_obj, material("Trim", roughness=0.35, metallic=0.1)),
        (interior_obj, material("Interior", roughness=0.75)),
        (wheel_obj, material("Wheel", roughness=0.4, metallic=0.3)),
        (plate_front, material("Plate", roughness=0.5)),
        (plate_rear, bpy.data.materials["Plate"]),
        (cluster, material("Screen", roughness=0.2, emission=(0.2, 0.5, 1, 1))),
        (dash, bpy.data.materials["Screen"]),
    ):
        obj.data.materials.append(mat)
    for obj, color in lamps:
        key = "Lamp_%d_%d_%d" % tuple(int(c * 255) for c in color[:3])
        mat = bpy.data.materials.get(key) or material(key, roughness=0.15, emission=color)
        obj.data.materials.append(mat)
    for obj in scene.objects:
        if obj.type == "MESH" and obj.data.color_attributes:
            obj.data.color_attributes.active_color = obj.data.color_attributes[0]
            obj.data.color_attributes.render_color_index = 0

    # report
    report = {}
    lo, hi = Vector((1e9,) * 3), Vector((-1e9,) * 3)
    for obj in scene.objects:
        if obj.type != "MESH":
            continue
        report[obj.name] = len(obj.data.polygons)
        if obj.name == "Wheel":
            continue
        for vtx in obj.data.vertices:
            lo = Vector(map(min, lo, vtx.co))
            hi = Vector(map(max, hi, vtx.co))
    size = hi - lo
    print("SENTINEL tris", report, "total", sum(report.values()))
    print("SENTINEL body+trim", report["Body"] + report["Trim"], "interior", report["Interior"], "wheel", report["Wheel"])
    print("SENTINEL size x=%.2f y=%.2f z(top)=%.2f min z=%.2f  target %.1f x %.1f x %.1f" % (size.x, size.y, hi.z, lo.z, W, L, H))
    print("SENTINEL objects", len([o for o in scene.objects if o.type == "MESH"]), "meshes")

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(HERE, "sentinel.blend"))
    out = os.path.join(ROOT, "assets", "export", "sentinel")
    os.makedirs(out, exist_ok=True)
    try:
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, "sentinel.glb"), export_format="GLB", export_apply=True, export_yup=True, export_vertex_color="ACTIVE", export_all_vertex_colors=False)
    except TypeError:
        bpy.ops.export_scene.gltf(filepath=os.path.join(out, "sentinel.glb"), export_format="GLB", export_apply=True, export_yup=True)
    bpy.ops.export_scene.fbx(filepath=os.path.join(out, "sentinel.fbx"), apply_scale_options="FBX_SCALE_UNITS", use_mesh_modifiers=True, object_types={"MESH", "EMPTY"}, colors_type="LINEAR", axis_forward="-Z", axis_up="Y")
    print("SENTINEL saved and exported")


main()
