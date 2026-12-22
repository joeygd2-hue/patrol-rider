"""Model over photo: python overlay.py <id> <photo folder> <out folder> [shell | cache.pkl] [views] [--zoom u0,v0,u1,v1,k]
Photos are found by the `file` names in cars/<id>_fit.json. Top half: photo with the model's outline (magenta) and the cage
(green, shell only); bottom half: the model through the same camera."""
import argparse, importlib, json, os, pickle, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, os.path.join(HERE, 'cars')]
import quick  # noqa: E402
from photofit import cameras  # noqa: E402

p = argparse.ArgumentParser(); p.add_argument('car'); p.add_argument('photos'); p.add_argument('out'); p.add_argument('what', nargs='?', default='shell'); p.add_argument('views', nargs='?', default=''); p.add_argument('--zoom'); p.add_argument('--plain', action='store_true'); a = p.parse_args()
mod = importlib.import_module(a.car); base = getattr(mod, 'PHOTOS', a.car)     # two cars with one body may share photos and cameras
fit = json.load(open(f'{HERE}/cars/{base}_fit.json')); cam = cameras(f'{HERE}/cars/{base}_cams.json'); cage = None
if a.what == 'shell': cage = mod.cage(); P = {'Body': cage.surface(2, shape=mod.shape)}
else:
    raw, E, AX = pickle.load(open(a.what, 'rb')); P = {}
    for n, (m, s) in raw.items():
        if s != 'local': P[n] = m
        elif n in E: P[n] = m.moved(E[n][0])
        else: P[n] = m.moved(AX['F' if n.startswith('Wheel') else 'R'])
for v in a.views or cam:
    w, h = fit['photos'][v]['size']; z = [float(t) for t in a.zoom.split(',')] if a.zoom else None; k = z[4] if z else min(1.0, 1280 / w)
    im = Image.open(os.path.join(a.photos, fit['photos'][v]['file'])).convert('RGB').resize((round(w * k), round(h * k))); b = quick.draw(P, cam[v], (w, h), k=k)
    if not a.plain: im = quick.lines(im, cam[v], quick.silhouette([q for n, m in P.items() if n.startswith('Body') or n == 'Glass' for q in (m, m.mirrored())], cam[v], 60), k, (255, 0, 255), 2 if cage else 1)
    if cage and not a.plain: im = quick.lines(im, cam[v], [*cage.band, *cage.band.transpose(1, 0, 2), *cage.top, *cage.top.transpose(1, 0, 2)], k, (0, 190, 60), 1)
    if z: box = tuple(round(t * k) for t in z[:4]); im, b = im.crop(box), b.crop(box)
    W = Image.new('RGB', (im.size[0], im.size[1] * 2)); W.paste(im, (0, 0)); W.paste(b, (0, im.size[1])); W.save(f'{a.out}/{a.car}_{v}.jpg', quality=88)
