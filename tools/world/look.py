"""Driver's-seat pictures of the city from tools/world/scene.luau (Cycles, needs bpy). An approximation for judging shapes,
density and colour balance offline: Roblox's own renderer (materials, bloom, haze) looks different.

    python tools/world/look.py scene.csv out.jpg --eye=x,y,z --at=x,y,z [--fov 70] [--day] [--samples 16] [--size 960,600]"""
import argparse, math
import numpy as np
import bpy
from mathutils import Matrix, Vector

p = argparse.ArgumentParser(); p.add_argument('csv'); p.add_argument('out'); p.add_argument('--eye', required=True); p.add_argument('--at', required=True); p.add_argument('--fov', type=float, default=70)
p.add_argument('--day', action='store_true'); p.add_argument('--samples', type=int, default=16); p.add_argument('--size', default='960,600'); p.add_argument('--threads', type=int, default=2)
p.add_argument('--far', type=float, default=5000); p.add_argument('--car', action='store_true', help='head and tail lamp light of a car 26 studs ahead of the camera'); p.add_argument('--mesh', action='append', default=[], help='carkit part cache (pickle) to stand there; repeat with --stand for more cars'); p.add_argument('--gap', type=float, default=26)
p.add_argument('--stand', action='append', default=[], help='x,y,z,fx,fz: ground point and heading of the --mesh car, instead of --gap studs ahead'); p.add_argument('--lights', help='lamps written by scene.luau (<csv>.lights)'); p.add_argument('--texts', action='append', default=[], help='words on signs written by scene.luau (<csv>.texts)'); p.add_argument('--font', help='font file for them'); p.add_argument('--power', type=float, default=5, help='strength of those lamps')
a = p.parse_args(); eye, at = (np.array(list(map(float, v.split(',')))) for v in (a.eye, a.at)); fwd = at - eye; fwd /= np.linalg.norm(fwd)

# --- geometry: unit shapes placed by each row's matrix, merged by look
box_v = np.array([[x, y, z] for x in (-.5, .5) for y in (-.5, .5) for z in (-.5, .5)]); box_f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
wed_v = np.array([[-.5, -.5, -.5], [.5, -.5, -.5], [.5, -.5, .5], [-.5, -.5, .5], [.5, .5, .5], [-.5, .5, .5]]); wed_f = [(0, 1, 2, 3), (2, 4, 5, 3), (0, 5, 4, 1), (0, 3, 5), (1, 4, 2)]
n = 32; t = np.arange(n) * 2 * math.pi / n; ring = np.stack([np.cos(t) / 2, np.sin(t) / 2], 1)
cyl_v = np.concatenate([np.c_[np.full(n, -.5), ring], np.c_[np.full(n, .5), ring]]); cyl_f = [tuple(range(n))[::-1], tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
m = 7; ball_v = np.array([[math.sin(math.pi * i / m) * math.cos(u) / 2, math.cos(math.pi * i / m) / 2, math.sin(math.pi * i / m) * math.sin(u) / 2] for i in range(m + 1) for u in t])
ball_f = [(i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j) for i in range(m) for j in range(n)]
SHAPE = {'Block': (box_v, box_f), 'Wedge': (wed_v, wed_f), 'CornerWedge': (wed_v, wed_f), 'Cylinder': (cyl_v, cyl_f), 'Ball': (ball_v, ball_f)}
ROUGH = {'Glass': .08, 'Metal': .4, 'SmoothPlastic': .55, 'DiamondPlate': .4}
rows = {}; lamps = []
for line in open(a.csv):
    r = line.rstrip('\n').split(','); c = np.array(list(map(float, r[9:12]))); size = np.array(list(map(float, r[6:9]))); d = c - eye; dist = np.linalg.norm(d)
    if dist - size.max() > a.far or (d @ fwd < -size.max() - 60 and dist > 150): continue
    look = 'Neon' if r[1] == 'Neon' else 'Clear' if float(r[2]) > .3 else r[1] if r[1] in ROUGH else 'Matte'
    c = c + [0, 1e-4 * (len(rows) + sum(map(len, rows.values())) % 97), 0]; rot = np.array(list(map(float, r[12:21]))).reshape(3, 3); rows.setdefault((look, r[0]), []).append((c, size, rot, np.array(list(map(float, r[3:6]))) / 255))
    if r[1] == 'Neon' and 'amp' in r[21] and dist < 450: lamps.append((c, np.array(list(map(float, r[3:6]))) / 255, dist))
bpy.ops.wm.read_factory_settings(use_empty=True); s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.use_denoising = True; s.cycles.max_bounces = 3
s.view_settings.view_transform = 'Standard'; s.render.threads_mode = 'FIXED'; s.render.threads = a.threads
HAZE = (.62, .7, .8) if a.day else tuple((np.array([24, 30, 46]) / 255) ** 2.2); HALF = 2600 if a.day else 1500


def material(look):
    mat = bpy.data.materials.new(look); mat.use_nodes = True; N, L = mat.node_tree.nodes, mat.node_tree.links; b = N['Principled BSDF']; col = N.new('ShaderNodeVertexColor'); col.layer_name = 'Col'
    L.new(col.outputs[0], b.inputs['Base Color']); b.inputs['Roughness'].default_value = ROUGH.get(look, .85); b.inputs['Metallic'].default_value = .3 if look in ('Metal', 'DiamondPlate') else 0
    if look == 'Neon': L.new(col.outputs[0], b.inputs['Emission Color']); b.inputs['Emission Strength'].default_value = 1.3
    if look == 'Clear': b.inputs['Alpha'].default_value = .55
    cam = N.new('ShaderNodeCameraData'); f = N.new('ShaderNodeMath'); f.operation = 'DIVIDE'; f.inputs[1].default_value = -HALF; L.new(cam.outputs['View Distance'], f.inputs[0])
    e = N.new('ShaderNodeMath'); e.operation = 'EXPONENT'; L.new(f.outputs[0], e.inputs[0]); em = N.new('ShaderNodeEmission'); em.inputs[0].default_value = (*HAZE, 1)
    mix = N.new('ShaderNodeMixShader'); L.new(e.outputs[0], mix.inputs[0]); L.new(em.outputs[0], mix.inputs[1]); L.new(b.outputs[0], mix.inputs[2]); L.new(mix.outputs[0], N['Material Output'].inputs['Surface']); return mat


mats = {}
for (look, shape), items in rows.items():
    V, F = SHAPE[shape]; C, S, R, K = (np.array(v) for v in zip(*items))
    if shape in ('Ball', 'Cylinder'): pass
    P = np.einsum('nij,nvj->nvi', R, V[None] * S[:, None]) + C[:, None]; P = np.stack([P[..., 0], -P[..., 2], P[..., 1]], -1).reshape(-1, 3); k = len(V)
    me = bpy.data.meshes.new(look + shape); lens = np.array([len(f) for f in F]); flat = np.concatenate([np.array(f) for f in F]); q = len(items)
    me.vertices.add(len(P)); me.vertices.foreach_set('co', P.ravel()); loops = (flat[None] + np.arange(q)[:, None] * k).ravel(); me.loops.add(len(loops)); me.loops.foreach_set('vertex_index', loops)
    tot = np.tile(lens, q); me.polygons.add(len(tot)); me.polygons.foreach_set('loop_start', np.concatenate([[0], np.cumsum(tot)[:-1]])); me.polygons.foreach_set('loop_total', tot); me.polygons.foreach_set('use_smooth', [shape in ('Ball', 'Cylinder')] * len(tot)); me.update(calc_edges=True)
    col = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); col.data.foreach_set('color', np.repeat(np.c_[K ** 2.2, np.ones(q)], k, 0).ravel())
    o = bpy.data.objects.new(look + shape, me); bpy.context.collection.objects.link(o); mats.setdefault(look, None); mats[look] = mats[look] or material(look); me.materials.append(mats[look])
# --- modelled pieces (<csv>.pieces, <csv>.shapes): baked colours times the piece's own
import os
if os.path.exists(a.csv + '.pieces'):
    shapes = {}
    for line in open(a.csv + '.shapes'):
        kind, *v = line.split()
        if kind == 'p': cur = shapes[v[0]] = ([], [], [])
        elif kind == 'v': cur[0].append(tuple(map(float, v[:3]))); cur[1].append(tuple(map(float, v[3:])))
        else: cur[2].append([int(q) - 1 for q in v])
    made = {}  # one mesh per piece and tint, placed many times
    for line in open(a.csv + '.pieces'):
        r = line.rstrip('\n').split(','); v = np.array(list(map(float, r[2:]))); pos, rot, scale = v[7:10], v[10:19].reshape(3, 3), v[4:7]
        d = pos - eye; dist = np.linalg.norm(d)
        if r[0] not in shapes or dist > a.far or (d @ fwd < -120 and dist > 250): continue
        key = (r[0], r[1], *v[1:4])
        if key not in made:
            V, C, F = (np.array(q) for q in shapes[r[0]]); look = 'Neon' if r[1] == 'Neon' else 'Clear' if v[0] > .3 else r[1] if r[1] in ROUGH else 'Matte'
            me = made[key] = bpy.data.meshes.new(r[0]); me.from_pydata(np.stack([V[:, 0], -V[:, 2], V[:, 1]], 1).tolist(), [], F.tolist()); me.update()
            me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', np.c_[(C * v[1:4]) ** 2.2, np.ones(len(V))].ravel()); mats[look] = mats.get(look) or material(look); me.materials.append(mats[look])
        # the same turn in Blender's axes: (x, y, z) -> (x, -z, y)
        R = rot * scale; B3 = np.stack([R[0], -R[2], R[1]]); B3 = np.stack([B3[:, 0], -B3[:, 2], B3[:, 1]], 1)
        o = bpy.data.objects.new(r[0], made[key]); o.matrix_world = Matrix([[*B3[k], c] for k, c in enumerate((pos[0], -pos[2], pos[1]))] + [[0, 0, 0, 1]]); bpy.context.collection.objects.link(o)
# --- light: Roblox's flat outdoor ambient as a sky that only lights, a navy sky the camera sees, the nearest lamps
w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; N, L = w.node_tree.nodes, w.node_tree.links; bg = N['Background']; sky = N.new('ShaderNodeBackground'); path = N.new('ShaderNodeLightPath'); mix = N.new('ShaderNodeMixShader')
bg.inputs[0].default_value = (.62, .72, .9, 1) if a.day else (*((np.array([165, 140, 80]) / 255) ** 2.2), 1); bg.inputs[1].default_value = 1 if a.day else .62
sky.inputs[0].default_value = (.36, .55, .85, 1) if a.day else (*((np.array([11, 15, 29]) / 255) ** 2.2), 1); L.new(path.outputs['Is Camera Ray'], mix.inputs[0]); L.new(bg.outputs[0], mix.inputs[1]); L.new(sky.outputs[0], mix.inputs[2])
L.new(mix.outputs[0], N['World Output'].inputs['Surface'])
B = lambda v: Vector((v[0], -v[2], v[1]))


def light(kind, at, to, power, color, **kw):
    l = bpy.data.lights.new('l', kind); l.energy = power; l.color = color
    for key, v in kw.items(): setattr(l, key, v)
    o = bpy.data.objects.new('l', l); o.location = B(at); o.rotation_euler = (B(to) - B(at)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)


if a.day: light('SUN', (0, 0, 0), (-.5, -1, .35), 3.2, (1, .95, .86), angle=.01)
else:
    for c, col, _ in sorted(lamps, key=lambda v: v[2])[:32]: light('SPOT', c - [0, 1, 0], c - [0, 9, 0], 9000, tuple(col ** 2.2), spot_size=math.radians(120), spot_blend=.9, shadow_soft_size=1)
    if a.car:
        flat = np.array([fwd[0], 0, fwd[2]]); flat /= np.linalg.norm(flat); g = eye + flat * a.gap; side = np.array([-flat[2], 0, flat[0]])
        for k in (-2.6, 2.6): light('SPOT', g + side * k + flat * 8 - [0, 7, 0], g + side * k * 2 + flat * 90 - [0, 10, 0], 60000, (1, .97, .9), spot_size=math.radians(70), spot_blend=.8, shadow_soft_size=.3)
        light('AREA', g - flat * 9 - [0, 6, 0], g - flat * 22 - [0, 11, 0], 5000, (1, .02, .01), size=5)
for r in [q.rstrip('\n').split(',') for q in open(a.lights)] if a.lights else []:
    v = list(map(float, r[1:15])); pos, to = np.array(v[6:9]), np.array(v[6:9]) + v[9:12]; tint = tuple(np.array(v[3:6]) ** 2.2); e = v[0] * v[1] ** 2 * a.power
    if np.linalg.norm(pos - eye) > 260: continue
    if r[0] == 'SurfaceLight': light('AREA', pos, to, e, tint, shape='RECTANGLE', size=max(v[12], .2), size_y=max(v[13], .2))
    elif r[0] == 'SpotLight': light('SPOT', pos, to, e, tint, spot_size=math.radians(min(v[2], 175)), spot_blend=.6, shadow_soft_size=.4)
    else: light('POINT', pos, to, e, tint, shadow_soft_size=.6)
if a.mesh:
    import os, pickle, sys
    sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../assets/blender/carkit')); import render
for r in [q.rstrip('\n').split(',') for path in a.texts for q in open(path)]:
    v = np.array(list(map(float, r[:17]))); pos, R, (w, h), col = v[:3], v[3:12].reshape(3, 3), v[12:14], v[14:17]
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = r[17]; cu.align_x = cu.align_y = 'CENTER'; cu.extrude = .02
    if a.font: cu.font = bpy.data.fonts.load(a.font)
    o = bpy.data.objects.new('t', cu); bpy.context.collection.objects.link(o); bpy.context.view_layer.update(); k = min(w / max(o.dimensions.x, .01), h * .8 / max(o.dimensions.y, .01))
    # letters read from the front: their x runs against the part's, their z out of the face (-z)
    M = np.stack([-R[:, 0], R[:, 1], -R[:, 2]], 1); B3 = np.stack([M[0], -M[2], M[1]]); o.matrix_world = Matrix([[*(B3[i] * k), c] for i, c in enumerate((pos[0], -pos[2], pos[1]))] + [[0, 0, 0, 1]])
    m = bpy.data.materials.new('t'); m.use_nodes = True; e = m.node_tree.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (*(col ** 2.2), 1); m.node_tree.links.new(e.outputs[0], m.node_tree.nodes['Material Output'].inputs['Surface']); cu.materials.append(m)
for order, cache in enumerate(a.mesh):
    flat = np.array([fwd[0], 0, fwd[2]]); flat /= np.linalg.norm(flat); side = np.array([-flat[2], 0, flat[0]]); spot = eye + flat * a.gap; spot[1] = 1.02
    if order < len(a.stand): q = list(map(float, a.stand[order].split(','))); flat = np.array([q[3], 0, q[4]]); flat /= np.linalg.norm(flat); side = np.array([-flat[2], 0, flat[0]]); spot = np.array(q[:3])
    parts, empties, *_ = pickle.load(open(cache, 'rb'))
    placed = []
    for name, (mesh, kind) in parts.items():
        both = (mesh, mesh.mirrored()) if kind in ('half', 'lamp') else (mesh,); zero = np.zeros(3)
        axles = ('R',) if name.startswith('Rear') else ('F',) if any(n.startswith('Rear') for n in parts) else ('F', 'R')  # one wheel model for both axles unless the car has its own rear one
        if name.startswith(('Wheel', 'Rear')): placed += [(name, half, np.asarray(empties['Wheel' + axle + e][0])) for axle in axles for half, e in ((mesh, 'R'), (mesh.mirrored(), 'L'))]
        elif kind != 'local': placed += [(name, half, zero) for half in both]
    KIND = (('Body_door', 'doors'), ('Body', 'paint'), ('Glass', 'glass'), ('Head', 'lamp'), ('Tail', 'redlamp'), ('Brake', 'red'), ('Indicator', 'amber'), ('Reverse', 'lamp'), ('Plate', 'white')); looks = {}
    for name, mesh, offset in placed:
        mv = mesh.V + offset; kind = next((k for n, k in KIND if name.startswith(n)), None) or ('trim' if mesh.C is not None else 'tyre' if 'Tire' in name else 'rim' if 'Rim' in name else 'black')
        if kind not in looks: looks[kind] = render.material(kind, ((0, 0, 0), .35, 0, .4, 0), True) if kind == 'trim' else render.material(kind, ((.8, .8, .8), .28, 0, 1, 0) if kind == 'doors' else ((.012, .012, .014), .25, .1, 1, 0) if kind == 'paint' else (*render.LOOK[kind][:4], 6) if kind == 'redlamp' else render.LOOK[kind])
        w = spot + np.outer(mv[:, 0], side) / 280 + np.outer(mv[:, 1], [0, 1, 0]) / 280 - np.outer(mv[:, 2] - 1350, flat) / 280; nrm = np.outer(mesh.N[:, 0], side) + np.outer(mesh.N[:, 1], [0, 1, 0]) - np.outer(mesh.N[:, 2], flat)
        me = bpy.data.meshes.new(name); me.from_pydata(np.stack([w[:, 0], -w[:, 2], w[:, 1]], 1).tolist(), [], mesh.F.tolist()); me.polygons.foreach_set('use_smooth', [True] * len(me.polygons)); me.update()
        if len(me.polygons) == len(mesh.F): me.normals_split_custom_set(np.stack([nrm[:, 0], -nrm[:, 2], nrm[:, 1]], 1)[mesh.F.ravel()].tolist())
        if mesh.C is not None: me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT').data.foreach_set('color', np.c_[np.asarray(mesh.C) ** 2.2, np.ones(len(mesh.V))].ravel())
        o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); me.materials.append(looks[kind])
c = bpy.data.cameras.new('c'); c.angle = math.radians(a.fov); c.clip_end = 20000; o = bpy.data.objects.new('c', c); o.location = B(eye); o.rotation_euler = (B(at) - B(eye)).to_track_quat('-Z', 'Y').to_euler(); bpy.context.collection.objects.link(o)
s.camera = o; s.render.resolution_x, s.render.resolution_y = map(int, a.size.split(',')); s.cycles.samples = a.samples; s.render.image_settings.file_format = 'JPEG'; s.render.filepath = a.out; bpy.ops.render.render(write_still=True)
