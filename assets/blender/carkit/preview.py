"""Cycles pictures of a built car: python preview.py <cache.pkl> <out.jpg> <view> [--paint r,g,b] [--samples n] [--size w,h] (needs bpy)."""
import argparse, os, pickle, sys
import numpy as np
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__))]
import bpy, render  # noqa: E402
from surf import join  # noqa: E402

VIEWS = {'front': ((3700, 1250, -5200), (0, 560, 700), 60), 'rear': ((-4200, 1500, 8200), (0, 600, 2300), 60), 'side': ((-9500, 1000, 1450), (0, 650, 1450), 62), 'nose': ((1750, 850, -2700), (520, 480, -560), 50), 'tail': ((-2300, 1150, 5700), (-450, 640, 3500), 50), 'high': ((3400, 3100, -3300), (0, 500, 1300), 48)}
p = argparse.ArgumentParser(); p.add_argument('cache'); p.add_argument('out'); p.add_argument('view'); p.add_argument('--paint', default='.55,.56,.58'); p.add_argument('--eye', help='own camera: x,y,z of the eye, x,y,z of the target, lens (view `free`)'); p.add_argument('--samples', type=int, default=16); p.add_argument('--size', default='1100,620'); p.add_argument('--threads', type=int, default=2); p.add_argument('--night', action='store_true'); p.add_argument('--equip', help='police equipment to show, e.g. led,guard: a cache of equipment.py, a colon, item names'); p.add_argument('--red-signals', action='store_true'); p.add_argument('--doors', help='colour of the doors, for two-colour police paint'); p.add_argument('--crop', help='render only u0,v0,u1,v1 (0 to 1) of the picture, for close looks'); a = p.parse_args()
P, E, AX = pickle.load(open(a.cache, 'rb')); s = render.reset(); s.render.threads_mode = 'FIXED'; s.render.threads = a.threads; L = render.LOOK; s.cycles.max_bounces = 7; s.cycles.transparent_max_bounces = 10
M = {k: render.material(k, L[k]) for k in ('glass', 'amber', 'tyre', 'rim')}; M['paint'] = render.material('paint', (tuple(map(float, a.paint.split(','))), .25, .1, 1, 0)); M['doors'] = render.material('doors', (tuple(map(float, (a.doors or a.paint).split(','))), .25, .1, 1, 0)); M['lamp'] = render.material('lamp', ((.9, .92, .95), .2, 0, 0, 3.0 if a.night else 1.5)); M['red'] = render.material('red', ((.8, .01, .01), .2, 0, 1, 3.0 if a.night else .5))
M['trim'] = render.material('trim', ((0, 0, 0), .3, 0, .6, 0), True); M['cabin'] = render.material('cabin', ((0, 0, 0), .55, 0, .1, 0), True); M['metal'] = render.material('metal', ((0, 0, 0), .22, 1, 0, 0), True); M['screen'] = render.material('screen', ((.03, .10, .22), .2, 0, 0, 1.2)); M['plate'] = render.material('plate', ((.75, .76, .78), .4, 0, 0, 0))
g = M['glass']; t = g.node_tree; tr = t.nodes.new('ShaderNodeBsdfTransparent'); tr.inputs[0].default_value = (.42, .45, .48, 1); mix = t.nodes.new('ShaderNodeMixShader'); fr = t.nodes.new('ShaderNodeFresnel'); fr.inputs[0].default_value = 1.45; gl = t.nodes.new('ShaderNodeBsdfGlossy'); gl.inputs['Roughness'].default_value = .02
geo = t.nodes.new('ShaderNodeNewGeometry'); mul = t.nodes.new('ShaderNodeMath'); mul.operation = 'MULTIPLY'; inv = t.nodes.new('ShaderNodeMath'); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1; t.links.new(geo.outputs['Backfacing'], inv.inputs[1]); t.links.new(fr.outputs[0], mul.inputs[0]); t.links.new(inv.outputs[0], mul.inputs[1]); t.links.new(mul.outputs[0], mix.inputs[0]); t.links.new(tr.outputs[0], mix.inputs[1]); t.links.new(gl.outputs[0], mix.inputs[2]); t.links.new(mix.outputs[0], t.nodes['Material Output'].inputs[0])


def look(n):
    if n == 'Body_door': return 'doors'
    if n == 'IndicatorRR' and (a.red_signals or getattr(P[n][0], 'red', False)): return 'red'
    for k, v in (('Body', 'paint'), ('Glass', 'glass'), ('Trim', 'trim'), ('Metal', 'metal'), ('Head', 'lamp'), ('Reverse', 'lamp'), ('Tail', 'red'), ('Brake', 'red'), ('Indicator', 'amber'), ('Plate', 'plate'), ('Cluster', 'screen'), ('Dash', 'screen')):
        if n.startswith(k): return v
    if n.startswith(('Wheel', 'Rear')): return 'tyre' if 'Tire' in n else 'rim' if 'Rim' in n else 'metal' if 'Disc' in n else 'trim'
    return 'cabin'


if a.equip:   # as src/client/CarMesh/Equipment.luau places it
    path, names = a.equip.split(':'); I = pickle.load(open(path, 'rb')); M['blue'] = render.material('blue', ((.02, .06, .95), .2, 0, 1, 2.5)); M['flash'] = render.material('flash', ((.9, .01, .01), .2, 0, 1, 2.5))
    V = np.concatenate([m.V for n, (m, sp) in P.items() if n.startswith('Body') and sp != 'local']); nose = V[(V[:, 0] < 500) & (V[:, 1] > 330), 2].min(); tall = float(np.clip(V[(np.abs(V[:, 0]) < 300) & (V[:, 2] > nose + 70) & (V[:, 2] < nose + 240), 1].max(initial=602) / 860, .7, 1.4))
    for n in names.split(','):
        at = np.asarray(E['LightbarMount'][0]) if n in ('led', 'classic', 'beacon') else np.asarray(E['SpoilerMount'][0]) if n in ('lip', 'ducktail', 'wing') else np.array([0, 0, nose - 28]); k = (1.12, 1, 1) if n in ('led', 'classic') else (1, tall, 1) if n in ('bar', 'guard', 'ram') else (1, 1, 1)
        for q, m in I[n].items():
            if q != 'Lens': render.add(n + q, m.transform(np.diag(k)).moved(at), M['paint' if q == 'Paint' else 'trim' if q == 'Base' else 'lamp' if q == 'W1' else 'flash' if q[0] in 'LB' else 'blue'])
for n, (m, sp) in P.items():
    if n.startswith(('Wheel', 'Rear')) or sp == 'local' and n not in E:
        ax = 'F' if n.startswith('Wheel') else 'R'; q = m.moved(AX[ax]); render.add(n, join(q, q.mirrored()), M[look(n)])
        if ax == 'F' and 'Rear' + n[5:] not in P: q = m.moved(AX['R']); render.add(n + 'r', join(q, q.mirrored()), M[look(n)])
    elif sp == 'local': render.add(n, m.moved(E[n][0]), M[look(n)])
    else: render.add(n, join(m, m.mirrored()) if sp in ('half', 'lamp') else m, M[look(n)])
render.studio(night=a.night)
if a.view in ('eye', 'cabin'):
    e = np.asarray(E['EyeDriver'][0]); c = render.camera(e, e + (30, -150, -760), 20) if a.view == 'eye' else render.camera((0, e[1] + 55, e[2] + 190), (-10, e[1] - 290, e[2] - 860), 20); c.data.clip_start = .02; l = bpy.data.lights.new('i', 'POINT'); l.energy = 9; l.shadow_soft_size = .3; o = bpy.data.objects.new('i', l); o.location = (0, -1.5, 1.2); bpy.context.collection.objects.link(o); s.world.node_tree.nodes['Background'].inputs[1].default_value = 1.0
elif a.view.startswith('photo:'):   # photo:<car>:<letter> = through the solved camera of a reference photo, to compare the two pictures
    from mathutils import Matrix, Vector
    from photofit import cameras
    _, car, k = a.view.split(':'); q = cameras(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cars', car + '_cams.json'))[k]; q.bend = 0.; w, h = 2 * q.pp[0], 2 * q.pp[1]; g = lambda v: Vector((v[0] * q.side, -v[2], v[1])); e, d = q.ray(q.pp[0], q.pp[1] + q.dy); r, u = q.ray(q.pp[0] + q.f, q.pp[1] + q.dy)[1] - d, q.ray(q.pp[0], q.pp[1] + q.dy - q.f)[1] - d
    c = render.camera((0, 0, 0), (0, 0, -1)); c.matrix_world = Matrix.Translation(g(e) / 1000) @ Matrix((g(r), g(u), -g(d))).transposed().to_4x4(); c.data.sensor_width = 36; c.data.sensor_fit = 'HORIZONTAL'; c.data.lens = q.f / w * 36; c.data.shift_x = .5 - q.pp[0] / w; c.data.shift_y = q.dy / w; a.size = '%d,%d' % (int(a.size.split(',')[0]), round(int(a.size.split(',')[0]) * h / w))
elif ':' in a.view: q = [[float(k) for k in t.split(',')] for t in a.view.split(':')]; render.camera(tuple(q[0]), tuple(q[1]), q[2][0])   # eye:target:focal length, in car mm
elif a.view == 'free': q = [float(x) for x in a.eye.split(',')]; render.camera(q[:3], q[3:6], q[6])
else: render.camera(*VIEWS[a.view])
if a.crop: u0, v0, u1, v1 = map(float, a.crop.split(',')); R = s.render; R.use_border = R.use_crop_to_border = True; R.border_min_x, R.border_max_x, R.border_min_y, R.border_max_y = u0, u1, 1 - v1, 1 - v0
render.shoot(os.path.abspath(a.out), tuple(map(int, a.size.split(','))), a.samples)
