"""Builds a car and writes its mesh pack: python export.py <id> [--error <mm>] [--cache file.pkl]"""
import argparse, importlib, os, pickle, sys, time
from concurrent.futures import ProcessPoolExecutor
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.normpath(os.path.join(HERE, '..', '..', '..')); sys.path[:0] = [HERE, os.path.join(HERE, 'cars'), os.path.join(ROOT, 'tools', 'vehicle')]
from slim import slim  # noqa: E402
from surf import join  # noqa: E402

PLAIN = ('Body', 'Glass', 'Head', 'Tail', 'Brake', 'Indicator', 'Reverse', 'Plate', 'Cluster', 'DashScreen', 'WheelRim', 'RearRim')   # coloured by the game: no vertex colours
MM = 280.0


def collect(mod, B):
    """{name: (mesh, space)}: 'half' = right half to be mirrored, 'lamp' = right side with its own left twin, 'whole', 'local'."""
    out = {}; half = B.finish()
    for n, m in half.items(): out[n] = (m, 'lamp' if n[-1] in 'LR' and n.startswith(PLAIN[2:7]) else 'half')
    extra = {}
    for n, m in B.whole.items(): extra.setdefault(n.split('_')[0] if n.startswith(('Trim_', 'Metal_')) else n, []).append(m)
    for n, ms in extra.items():
        m = join(*ms)
        if n in out: a = out[n][0]; out[n] = (join(a, a.mirrored(), m), 'whole')
        else: out[n] = (m, 'local' if n in ('SteeringWheel', 'Shifter', 'PedalThrottle', 'PedalBrake', 'NeedleRpm', 'NeedleSpeed') else 'whole')
    for n, m in B.wheels.items(): out[n] = (m, 'local')
    return out


def _slim(job): n, m, s, e = job; return n, slim(m, **e) if isinstance(e, dict) else slim(m, e * (.45 if n in ('Interior', 'SteeringWheel', 'Shifter') else 1)), s


def build(car, error=None):
    """A car module may set ERROR = <mm> (allowed error of the reduction, 1.2 without it) and SLIM = {part: factor on it, or {argument of slim: value}}; pieces from B.keep are added after the reduction."""
    mod = importlib.import_module(car); B = mod.build(); P = collect(mod, B); own = getattr(mod, 'SLIM', {}) if error is None else {k: v for k, v in getattr(mod, 'SLIM', {}).items() if not isinstance(v, dict)}; error = getattr(mod, 'ERROR', 1.2) if error is None else error
    if error > 0:
        with ProcessPoolExecutor(3) as ex: P = {n: (m, s) for n, m, s in ex.map(_slim, [(n, m, s, own[n] if isinstance(own.get(n), dict) else error * own.get(n, 1)) for n, (m, s) in P.items()])}
    for n, ms in B.fixed.items(): a, s = P[n]; k = join(*ms); P[n] = (join(a, k, k.mirrored()) if s == 'whole' else join(a, k), s)
    E = {k: (np.asarray(p, float), a) for k, (p, a) in B.empties.items()}
    for ax, (x, y, z) in mod.AXLES.items():
        for s, sx in (('L', -1), ('R', 1)): E['Wheel' + ax + s] = (np.array([sx * x, y, z], float), (sx, 0, 0))
    if 'IndicatorRR' in P and getattr(mod, 'RED_SIGNALS', False): P['IndicatorRR'][0].red = True   # for preview.py
    return mod, P, E


def write(car, mod, P, E, out=None):
    import meshpack
    zc = mod.WB / 2; place = lambda V: (V - (0, 0, zc)) / MM; parts = []
    for n, (m, s) in P.items():
        C = None if n.startswith(PLAIN) or m.C is None else m.C; V = m.V / MM if s == 'local' else place(m.V)
        if s == 'half': parts.append(meshpack.right_half(n, V, m.F, m.N, C) if C is not None else meshpack.right_half(n, V, m.F, m.N))
        elif s == 'lamp':
            q = m.mirrored(); pair = [meshpack.part(n, V, m.F, m.N), meshpack.part(n[:-1] + 'L', place(q.V), q.F, q.N)]; parts += pair
            if n == 'IndicatorRR' and getattr(mod, 'RED_SIGNALS', False): pair[0]['red'] = pair[1]['red'] = True
        else: parts.append(meshpack.part(n, V, m.F, m.N, C) if C is not None else meshpack.part(n, V, m.F, m.N))
    emp = {k: (*np.round(place(p), 4).tolist(), *map(float, a)) for k, (p, a) in E.items()}
    return meshpack.write_pack(out or os.path.join(ROOT, 'src', 'shared', 'CarMeshes', car), parts, emp)


if __name__ == '__main__':
    a = argparse.ArgumentParser(); a.add_argument('car'); a.add_argument('--error', type=float, help='instead of ERROR in the car file'); a.add_argument('--cache'); a.add_argument('--no-pack', action='store_true'); a.add_argument('--raw', action='store_true', help='no triangle reduction, no pack: for looking at shapes'); o = a.parse_args(); t = time.time()
    mod, P, E = build(o.car, 0 if o.raw else o.error); drawn = {n: len(m) * (2 if s in ('half', 'lamp') or n.startswith(('Wheel', 'Rear')) else 1) for n, (m, s) in P.items()}
    print('built in', round(time.time() - t, 1), 's,', sum(drawn.values()), 'triangles drawn', drawn)
    if o.cache: pickle.dump((P, E, mod.AXLES), open(o.cache, 'wb'))
    if not (o.no_pack or o.raw): r = write(o.car, mod, P, E); print('pack:', r['triangles'], 'triangles, problems:', r['problems'])
