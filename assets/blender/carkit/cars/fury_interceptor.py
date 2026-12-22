"""`fury_interceptor`: shape of the Shelby GT500 (S550, 2020). Same body as `mustero` with its own nose, bonnet, front fenders, sills, wing, diffuser and
wheels. The cage starts from the fitted one of `mustero`; only the front is changed and fitted to photo A (front left). T is the rear left photo."""
import os
import numpy as np
import mustero as base
from kit import DARK, GLOSS, Builder, bars, blade, brake, hexes, rgb, rib, rim_barrel, strip, tyre
from mustero import px, soft
from photofit import cameras, hit
from surf import Mesh, box, cut, facet, join, lathe, norm, refine, rot, rounded, sd_line, sd_poly, spline, sweep, wall

WB, LENGTH, WIDTH, HEIGHT = 2720, 4813, 1946, 1379
TYRE_F, TYRE_R, TW_F, TW_R = 345, 348, 295, 315

# new surface points: front columns (x 0 .. 760) of the rows 0 to 7, then the rows 1 to 7 at the stations z -420 .. 400
NOSE = [
    [(0, 120, -760), (376, 122, -748), (554, 130, -690), (753, 150, -560)],
    [(0, 176, -962), (367, 178, -932), (540, 180, -890), (800, 188, -650)],
    [(0, 209, -940), (362, 205, -905), (540, 210, -885), (810, 215, -640)],
    [(0, 330, -935), (370, 335, -915), (530, 345, -885), (820, 340, -625)],
    [(0, 460, -945), (381, 465, -922), (556, 468, -865), (805, 470, -605)],
    [(0, 590, -945), (384, 585, -922), (592, 578, -845), (782, 600, -605)],
    [(0, 727, -922), (300, 722, -905), (505, 684, -880), (778, 690, -625)],
    [(0, 812, -833), (302, 795, -820), (505, 768, -805), (760, 736, -636)],
]
SIDE = [   # x of the rows 1 to 7 at the stations 0 to 5
    [905, 915, 925, 928, 932, 866, 786], [925, 932, 940, 945, 946, 876, 793], [932, 940, 956, 964, 957, 880, 803], [932, 942, 958, 970, 961, 882, 813], [904, 911, 928, 941, 940, 884, 830], [872, 877, 902, 905, 916, 879, 831]]   # wide over the wheel, back to the door's width behind it
HIGH = [(700, 836), (770, 878), (812, 906), (836, 921), (840, 928), (816, 902)]   # y of the rows 5 and 6 there: the fender crest stands above the bonnet line
CREST = [10, 8, 6, 5, 4, 2]
HOOD = [   # y and z at x 700, 480, 250 and 0 for the stations -300 .. 400
    None,
    [(700, 843, -412), (520, 866, -536), (270, 912, -580), (0, 912, -620)],
    [(705, 885, -212), (497, 928, -323), (268, 966, -350), (0, 970, -370)],
    [(700, 912, -29), (482, 966, -96), (270, 992, -142), (0, 1000, -154)],
    [(701, 940, 193), (471, 986, 140), (260, 1006, 107), (0, 1012, 100)],
    [(709, 966, 413), (480, 990, 348), (249, 1004, 306), (0, 1009, 302)],
]
# points seen in both front photos (fog lamp, headlamp, black blade, bonnet line, vent, fender crest)
SEEN = [(864, 520, -489), (841, 519, -554), (794, 510, -616), (715, 498, -694), (630, 484, -762), (577, 475, -824), (544, 398, -830), (601, 406, -811), (885, 753, -422), (818, 740, -525), (754, 733, -631), (679, 726, -705), (625, 721, -753),
    (862, 638, -467), (812, 627, -547), (756, 623, -627), (722, 623, -672), (685, 626, -713), (919, 681, -402), (908, 615, -469), (894, 538, -500), (864, 419, -547), (857, 341, -591), (848, 300, -610), (354, 788, -816), (421, 775, -803), (522, 762, -800), (585, 739, -788),
    (776, 782, -531), (790, 826, -418), (872, 936, 100), (872, 929, 0), (872, 921, -100), (872, 909, -200), (872, 892, -300), (872, 864, -400), (868, 840, -465),
    (500, 310, -901), (528, 380, -890), (563, 475, -878), (592, 556, -860), (592, 583, -857), (579, 612, -860), (543, 652, -873), (507, 681, -885), (446, 705, -888), (263, 725, -908)]
VENTED = [(487, 820, -683), (216, 803, -824), (216, 843, -744), (216, 882, -664), (216, 923, -557), (20, 930, -587), (20, 876, -710), (290, 946, -445), (302, 968, -335), (320, 985, -200), (300, 1001, 0), (300, 1003, 80)]


def cage(fitted=True):
    c = base.cage(); P = c.P.copy()
    for r in range(8):
        for p in range(4): P[c.vid(r, p)] = NOSE[r][p]
    for i, X in enumerate(SIDE):
        for r in range(1, 8): P[c.vid(r, c.nf + i), 0] = X[r - 1]
        P[c.vid(7, c.nf + i), 1] += CREST[i]; P[c.vid(5, c.nf + i), 1], P[c.vid(6, c.nf + i), 1] = HIGH[i]
    for i, H in enumerate(HOOD):
        if H:
            for k in range(4): P[c.T(i, k)] = H[k]
    P[np.abs(P[:, 0]) < 1, 0] = 0; c.P = P; n = c.band.shape[0] * c.band.shape[1]; c.band, c.top = P[:n].reshape(c.band.shape), P[n:].reshape(c.top.shape)
    return c.load('fury_interceptor') if fitted else c


shape = base.shape
SEAM = [(247, 284), (318, 291.5), (370, 302), (400, 310), (440, 320), (470, 334), (492, 343.5)]
SEAM2 = [(188, 288), (210, 300), (252, 325), (300, 357), (340, 390), (380, 430), (420, 475), (450, 511), (473, 538.5)]   # photo C; in photo A the fender hides this line
GRILLE_EDGE = [(207, 327), (282, 336), (300, 336), (345, 343), (375, 352), (400, 368), (420, 385), (440, 408), (447, 425), (446, 440), (428, 485), (410, 535), (395.5, 571.5)]
TRACE = [
    (None, ('near',), SEEN, 1.0), (None, ('near',), VENTED, 1.0),
    ('A', ('row', 7, 'F', -1), SEAM + [(545, 340)]), ('A', ('row', 7, 0, 5), [(598, 336.5), (620, 320), (640, 307), (660, 295.5), (680, 282)], .5), ('C', ('row', 7, 0, 5), SEAM2, .5),
    ('A', ('row', 6, 'F', -2), GRILLE_EDGE[:7]), ('A2', ('row', 6, 'F', -3), [(207, 327), (148, 321), (105, 325)]),
    ('A', ('limb',), [(84, 385), (87, 350), (92, 328), (100, 310), (108, 297), (125, 281), (165, 262), (190, 245), (215, 234), (260, 227), (290, 222), (340, 206), (360, 202), (400, 196), (440, 192), (480, 190), (510, 188.5)], 1.0),
    ('A', ('row', 2, 'F', -2), [(213, 582), (285.5, 600), (340, 610), (378, 619)]), ('A2', ('row', 2, 'F', -3), [(213, 582), (180, 569), (158.5, 560), (133, 541)]),
]


# outlines in pixels of photo A (front left); lamp details in pixels of photo C (front right, closer), brought over by `c2a`
GRILLE = [(207, 327), (282, 336), (300, 336), (345, 343), (375, 352), (400, 368), (420, 385), (440, 408), (447, 425), (446, 440), (428, 485), (410, 535), (395.5, 571.5), (377, 578), (369, 599), (340, 595), (291, 586), (210, 568), (160, 550), (118, 532), (95, 499), (84, 400), (105, 325), (148, 321)]
BEAM = [(95, 388), (110, 396), (150, 406), (240, 425), (330, 437), (420, 446), (480, 450), (480, 497), (430, 492), (330, 484), (222, 468), (180, 460), (140, 447), (95, 430)]
DARKS = [(484, 345), (500, 343.5), (540, 341), (598, 336.5), (660, 331), (720, 322), (755, 317), (767, 320), (740, 360), (716, 398), (700, 440), (686, 472), (677, 505), (660, 545), (650, 565), (643, 577), (635, 588), (622, 596), (600, 600), (570, 602), (520, 604), (470, 605), (420, 604),
    (489, 587), (500, 560), (533, 512), (515, 516.5), (470, 518.5), (439, 520), (444, 497), (450, 486), (457, 480.5), (500, 474), (560, 466), (620, 458), (660, 451), (684, 447.5), (693, 427), (699, 405), (695, 383.5), (650, 392), (600, 396), (570, 397.5), (540, 396.5), (530, 391), (520, 381), (505, 364)]
LAMP = [(465, 330), (600, 310), (748, 300), (745, 320), (738, 329), (716, 353), (700, 367), (692, 375), (690, 388), (650, 402), (530, 410), (490, 370)]
INTAKE = [(400, 625), (486, 590), (500, 560), (533, 511), (560, 509), (610, 505), (640, 502), (672, 497), (720, 490), (690, 625)]
LENS = [(503, 500), (515, 483), (525, 480), (560, 477.5), (600, 475.5), (625, 475), (633, 480), (636, 488), (633, 494), (625, 499), (570, 505), (512, 505)]
LOW = [(100, 536), (158, 563), (207, 582), (218, 585), (285, 600), (340, 610), (379, 619), (369, 599), (377, 578), (383, 567), (395.5, 571.5), (440, 565), (462, 562), (480, 558), (495, 545), (515, 516.5), (533, 512), (500, 560), (489, 587), (455, 597), (418, 604), (420, 612), (430, 619), (445, 622), (480, 623), (560, 622), (620, 619), (660, 610), (690, 600), (715, 583), (745, 570), (770, 640), (700, 700), (100, 700)]
PANEL = (SEAM + [(540, 341), (598, 336.5), (620, 350), (1000, 350), (1000, 100), (150, 100), (150, 284)], SEAM2 + [(500, 640), (1040, 700), (1275, 420), (1250, 100), (230, 100), (196, 262)])   # photo A: front, photo C: side
LAMP_SEAM = [(767, 320), (780, 318), (800, 341), (814, 362)]


def c2a():
    """Photo C to photo A within the lamp: the same five corners seen in both."""
    a, c = np.array([(484, 345), (764, 318), (598, 336.5), (531, 393), (697, 383)], float), np.array([(636, 557), (300, 491), (473, 538.5), (573, 618), (370, 585)], float); M = []
    for (x, y), (u, v) in zip(c, a): M += [(x, y, 1, 0, 0, 0, -u * x, -u * y, -u), (0, 0, 0, x, y, 1, -v * x, -v * y, -v)]
    H = np.linalg.svd(np.array(M) * np.tile([.01, .01, 1, .01, .01, 1, .01, .01, 1], (10, 1)))[2][-1] * [.01, .01, 1, .01, .01, 1, .01, .01, 1]; H = H.reshape(3, 3); return lambda P: (lambda q: q[:, :2] / q[:, 2:])(np.c_[np.atleast_2d(np.asarray(P, float)), np.ones(len(np.atleast_2d(P)))] @ H.T)


def deeper(w, way):
    """Second ring that carries on from the inner edge of a wall."""
    k = len(w.V) // 2; return Mesh(np.r_[w.V[k:], w.V[k:] + way], w.F, w.N)


def sheet(m, size=20, deg=3, grow=.12):
    """Fresh even grid on the smooth surface through a patch (polynomial along its mean normal): lamp parts and beams must not show the folds of the body."""
    n = norm(m.N.mean(0)); x = norm(np.cross((0, 1, 0), n)); y = np.cross(n, x); c = m.V.mean(0); M = np.stack([x, y, n]); P = (m.V - c) @ M.T; lo, hi = P[:, :2].min(0), P[:, :2].max(0); s = (hi - lo) / 2; o = (hi + lo) / 2
    T = lambda q: (lambda u, v: np.stack([u ** i * v ** j for i in range(deg + 1) for j in range(min(deg + 1 - i, 3))], 1))(*((q - o) / s).T); k = np.linalg.lstsq(T(P[:, :2]), P[:, 2], rcond=None)[0]; a, b = [np.linspace(lo[i] - grow * s[i], hi[i] + grow * s[i], int(np.ceil(s[i] * 2 / size)) + 1) for i in (0, 1)]
    g = np.stack(np.meshgrid(a, b, indexing='ij'), -1); w = g.shape[1]; q = g.reshape(-1, 2); V = np.c_[q, T(q) @ k] @ M + c; F = [f for i in range(len(a) - 1) for j in range(w - 1) for f in ((i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1), (i * w + j, (i + 1) * w + j + 1, i * w + j + 1))]; f = Mesh(V, F); return f if (f.N @ n).mean() > 0 else f.flipped()


# front wheel arch and the valley behind its flare (z, y): photo A at the half width `flank`(y) of the arch edge
ARCH_F = [(-388, -200)] + spline([(-387, 213), (-385, 382), (-361, 495), (-282, 630), (-200, 672), (-136, 698), (-68, 718), (3, 727), (66, 727), (132, 716), (216, 688), (277, 648), (328, 584), (360, 508), (384, 430), (394, 352), (396, 282)], 2).tolist() + [(396, -200)]
VALLEY = [(462, -200), (475, 272), (501, 332), (542, 417), (552, 481), (545, 546), (522, 606), (483, 672), (430, 737), (364, 789), (280, 822), (160, 838), (0, 842)]
flank = lambda y: np.interp(y, [180, 270, 355, 440, 510, 600, 735, 850], [929, 936, 952, 966, 974, 977, 976, 966])


def flare(B):
    """The fender keeps its width to the edge of the wheel arch and folds into a valley ahead of the door."""
    v = np.array(spline(VALLEY[1:], 4).tolist() + [(0, -200), (462, -200)]); a = np.array(ARCH_F, float); zone = B.zone((1, 0, 0), .2, (700, 2000, 150, 900, -60, 640))
    m = refine(B.shell, lambda m: sd_poly(m.V[:, [2, 1]], v), 24, reach=150, where=zone); m = refine(m, lambda m: sd_poly(m.V[:, [2, 1]], v), 13, reach=22, where=zone).copy(); q = m.V[:, [2, 1]]; di, da = -sd_poly(q, v), np.maximum(sd_poly(q, a), 0)
    on = (di > 0) & (m.V[:, 0] > 700) & (m.N[:, 0] > .2) & (q[:, 0] > -50); u = da / np.maximum(da + di, 1); ease = lambda v, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((v - a) / (b - a), 0, 1)); k = (1 - u ** 2.6) * (1 - .3 * u) * ease(q[:, 0], -50, 260) * ease(q[:, 1], 170, 215) * ease(q[:, 1], 850, 640); w = flank(q[:, 1]) - m.V[:, 0]; w = (w + np.hypot(w, 9)) / 2
    m.V[:, 0] += on * k * w; g = Mesh(m.V, m.F).N; near = (sd_poly(q, v) < 26) & (m.V[:, 0] > 700) & (m.N[:, 0] > .2) & (q[:, 0] > -60); m.N[near] = g[near]; B.shell = m; B.base = m.copy()


def cheek(B, depth=24):
    """Fold in the panel under the lamp: the face above the line leans out towards it, below it the panel falls back (photo C)."""
    C = B.cam['C']; line = spline([(340, 594), (362, 608), (383, 621), (420, 633), (460, 642), (500, 648.5), (540, 654), (580, 658), (620, 660.5), (650, 662)], 4); up = np.array([(340, 570), (370, 585), (403, 594), (437, 606), (483, 613), (523, 619), (563, 620), (578, 620), (650, 662)], float)
    zone = B.zone((.3, 0, -1), .1, (520, 960, 380, 760, -960, -380)); m = refine(B.shell, lambda q: sd_line(C(q.V), line) - 6, 22, reach=50, where=zone); a, b, _, _ = cut(m, lambda q: sd_poly(C(q.V), np.r_[line, up[::-1]]), size=20, where=zone)
    for q, inside in ((a, True), (b, False)):
        uv = C(q.V); k, u = sd_line(uv, line), sd_line(uv, up); w = np.clip((650 - uv[:, 0]) / 90, 0, 1) * np.clip((uv[:, 0] - 348) / 12, 0, 1); below = uv[:, 1] > np.interp(uv[:, 0], line[:, 0], line[:, 1]) - .2; ok = (q.V[:, 0] > 520) & (q.V[:, 2] < -300) & (q.N[:, 2] < .1) & (uv[:, 0] < 650)
        d = depth * w * (u / np.maximum(k + u, .01) if inside else np.where(below, np.clip(1 - k / 46, 0, 1), 0)) * ok; q.V = q.V + q.N * d[:, None]; n = Mesh(q.V, q.F).N; t = ok & (k < 60) & (inside | below); q.N[t] = n[t]
    B.shell = join(a, b); B.base = B.shell.copy()


def nose(B):
    """Tall grille with a gloss beam, lamps, fog band and side intake in one black shape, winglet, painted chin, splitter."""
    A = B.cam['A']; R = lambda P, r=0, tight=(): B.region('A', soft(P, r, tight) if r else np.array(P, float)); fz = B.zone((.25, 0, -1), -.05, (-1, 990, 100, 830, -1200, -250)); fine = lambda m, s: refine(m, lambda q: np.zeros(len(q.V)), s, reach=1e9)
    a, ea, b, eb = B.take(R(GRILLE, 5, (12, 13, 14)), fz, 34); w = wall(b, eb, 24, 13, (0, 0, 1)); low = w.centers()[:, 1] < np.interp(w.centers()[:, 0], [0, 440, 470, 600], [262, 285, 300, 300]); B.put('Body', w.keep(~low)); B.put('Trim', deeper(w, (0, 0, 100)), color=GLOSS); B.put('Trim', a.moved((0, 0, 118)), color=(7, 7, 8))
    m = a.moved((0, 0, 62)); f, _, eb1, _ = cut(sheet(cut(fine(a, 40), R(BEAM), size=40)[0], 34, 4), R(BEAM), size=24); top = np.clip(f.V[:, 1] - 497, 0, 60); f.V[:, 2] += 14 + top * 1.1 + 26 * np.clip((f.V[:, 0] - 430) / 130, 0, 1) ** 2; f = Mesh(f.V, f.F); f = f if f.N[:, 2].mean() < 0 else f.flipped(); B.put('Trim', f, wall(f, eb1, 80, 0, (0, 0, 1)), color=GLOSS)
    B.put('Trim', hexes(cut(m, lambda q: 508 - q.V[:, 1], size=60)[0], 47, 5, 9, flat=1.5, walls=False), color=(19, 19, 21)); B.put('Trim', hexes(cut(a.moved((0, 0, 86)), lambda q: np.maximum(q.V[:, 1] - 462, 250 - q.V[:, 1]), size=60)[0], 47, 5, 9, flat=1.5, walls=False), color=(19, 19, 21))
    # chin: from its front edge the painted top runs back into the grille
    C = B.base; e = hit(C, A, spline([(222, 571), (250, 577.5), (291, 586), (340, 595), (369, 599)], 3)); e = e[np.isfinite(e[:, 0])]; e = np.r_[[(0, *e[0, 1:])], e[e[:, 0] > 12]]; bk = np.array([A.at(u, v, 1, 252) for u, v in ((218, 544), (250, 554), (319, 569), (377, 578), (384, 580))]); q = np.stack([e[:, 0] * .985, np.full(len(e), 252.), np.interp(e[:, 0], bk[:, 0], bk[:, 2])], 1)
    n = len(e); t = Mesh(np.r_[e, q, q + (0, 0, 60)], [f for r in (0, n) for i in range(n - 1) for f in ((r + i, r + i + 1, r + n + i + 1), (r + i, r + n + i + 1, r + n + i))]); t = t if t.N[:, 1].mean() > 0 else t.flipped(); c = t.centers()[:, 2] > np.interp(t.centers()[:, 0], q[:, 0], q[:, 2]) + 4; B.put('Body', t.keep(~c)); B.put('Trim', t.keep(c), color=DARK)
    # black shape: lamp, strip down the blade, fog band, side intake
    a, ea, b, eb = B.take(R(DARKS, 3, (0, 7, 23, 24, 25)), fz, 24); w = wall(b, eb, 9); B.put('Body', w); w2 = deeper(w, 0 * w.V[:len(w.V) // 2] - np.r_[b.N[np.unique(eb)]] * 100); B.put('Trim', w2, color=GLOSS); a = fine(a, 24)
    lamp, rest, el, er = cut(a, R(LAMP), size=16); hole, band, eh, ebd = cut(rest, R(INTAKE), size=18)
    q = cut(sheet(band.keep(A(band.centers())[:, 1] > 446), 26), lambda m: np.maximum(R(DARKS)(m), -R(INTAKE)(m)), size=16)[0]; up = band.keep(A(band.centers())[:, 1] <= 446).inset(6); B.put('Trim', up, color=GLOSS); q = q.keep(A(q.centers())[:, 1] > 440); floor, frame, ef, er2 = cut(q, R([(450, 514), (457, 493), (500, 482), (560, 474), (640, 465.5), (685, 455), (677, 495), (640, 499), (560, 508), (500, 513)], 3), size=14); B.put('Trim', frame.inset(6), wall(frame.inset(6), er2, 34), color=GLOSS); B.put('Trim', floor.inset(34), color=(13, 13, 15))
    l, _, el, _ = cut(q.inset(14), R(LENS, 2), size=12); B.put('IndicatorFR', l, wall(l, el, 18))
    B.put('Trim', hole.moved((0, 0, 92)), color=(8, 8, 9)); s = hole.moved((0, 0, 58)); inner, outer, _, eo = cut(s, lambda m: m.V[:, 0] - 728, size=40); B.put('Trim', hexes(inner, 36, 4, 10, flat=1.5, walls=False), color=(24, 24, 26)); B.put('Trim', box((8, 190, 26), (730, 345, -640), 2), color=(96, 97, 101)); B.put('Trim', bars(outer, 1, np.arange(272, 440, 17), [(-6, -3), (4, -3), (4, 3), (-6, 3)]), color=(62, 63, 67))
    e = hit(C, A, spline([(420, 604), (470, 605), (520, 604), (570, 602), (600, 600), (622, 596), (635, 588), (643, 577), (650, 565)], 2)); n = len(e); i = np.stack([e[:, 0] - np.linspace(4, 34, n), e[:, 1] + np.linspace(26, 10, n), e[:, 2] + np.linspace(62, 74, n)], 1); t = Mesh(np.r_[e, i], [f for k in range(n - 1) for f in ((k, k + 1, n + k + 1), (k, n + k + 1, n + k))]); B.put('Body', t if t.N[:, 1].mean() > 0 else t.flipped())
    lamps(B, lamp)
    # winglet and everything below the paint
    a, ea, b, eb = B.take(R(LOW, 4, (0, 1, 2, 3, 4, 5, 6, 8, 10, 15, 16)), B.zone(None, box=(-1, 990, 0, 430, -1200, -330)), size=30); B.put('Trim', wall(b, eb, 12), color=DARK); wing, back, ew, _ = cut(a, R([(383, 560), (383, 590), (382, 600), (390, 615), (404, 628), (420, 634), (446, 634), (446, 622), (500, 600), (560, 500), (420, 540)]), size=24)
    t = wing.inset(-5); B.put('Trim', t, wall(t, ew, 26), color=(44, 45, 48)); B.put('Trim', back.inset(16), color=(16, 16, 18)); splitter(B)


def lamps(B, a):
    """Three slanted light bars, projector with a bright ring, amber side lamp behind a bright edge."""
    A, T = B.cam['A'], c2a(); a = sheet(a, 14); P = lambda q, r=1.0: B.region('A', rounded(T(q), r))
    B.put('Trim', cut(a, B.region('A', np.array([(484, 345), (598, 336.5), (755, 317), (738, 329), (716, 353), (700, 367), (697, 383), (650, 392), (570, 397.5), (540, 396.5), (520, 381)], float), 5), size=20)[0].inset(46), color=(17, 18, 21))
    for q in ([(515, 546), (537, 547.5), (503, 583), (492, 587), (485, 581)], [(547, 550), (568, 552.5), (532, 592), (520, 594), (513, 588)], [(582, 552.5), (603, 555), (560, 599), (548, 602), (541.5, 596)]):
        l, _, el, _ = cut(a.inset(12), P(q, 1.5), size=12); B.put('HeadR', l, wall(l, el, 22))
    l, _, el, _ = cut(a.inset(24), P([(487, 588), (520, 596), (553, 603), (540, 606), (500, 601)]), size=14); B.put('Metal', l, wall(l, el, 12), color=(120, 128, 140))
    c = np.array([429., 551]); ring = lambda r: (lambda k: c + r * np.stack([np.cos(k) * .98, np.sin(k)], 1))(np.arange(24) * np.pi / 12)
    for r, d, part, col in ((35, 26, 'Metal', (112, 115, 121)), (29, 20, 'Metal', (168, 171, 177)), (24, 14, 'Trim', (12, 13, 16)), (15.5, 11, 'HeadR', None)):
        l, _, el, _ = cut(a.inset(d), B.region('A', T(ring(r))), size=10); B.put(part, l, wall(l, el, 14), color=col)
    l, _, el, _ = cut(a.inset(14), P([(336, 507), (377, 519), (378, 540), (386, 560), (371, 558), (352, 540)]), size=12); B.put('Metal', l, wall(l, el, 14), color=(176, 92, 24))
    l, _, el, _ = cut(a.inset(9), P([(327, 503), (332, 504.5), (361, 551), (374, 564), (403, 580), (400, 584), (370, 569), (356, 553)], .5), size=10); B.put('Metal', l, wall(l, el, 12), color=(186, 188, 193))
    l, _, el, _ = cut(a.inset(20), P([(380, 519), (396, 523), (389, 545), (396, 566), (388, 561), (381, 541)]), size=12); B.put('Metal', l, wall(l, el, 14), color=(150, 153, 158))


def splitter(B):
    """Plate below the chin: one sloping face in the middle, a ledge with a lower blade at the sides, upright ends at the wheels."""
    A = B.cam['A']; C = B.base; H = lambda L: (lambda X: X[np.argsort(X[:, 0])])(hit(C, A, spline(L, 5))); G = lambda L, y: (lambda X: X[np.argsort(X[:, 0])])(np.array([A.at(u, v, 1, h) for (u, v), h in zip(spline(L, 5), np.interp(np.linspace(0, 1, 5 * (len(L) - 1) + 1), np.linspace(0, 1, len(y)), y))]))
    body = np.r_[H([(212, 584), (285, 600), (340, 610), (379, 619)]), H([(430, 621), (480, 623), (560, 622), (620, 619), (660, 610), (690, 600), (715, 583), (735, 575)])]
    ledge = np.r_[[(0, 196, -972)], G([(300, 611), (340, 620), (379, 629), (410, 632), (440, 633.5), (500, 634.5), (560, 634), (620, 633), (660, 625), (690, 618), (702, 610), (715, 592), (725, 584), (745, 577)], [196, 196, 196, 196, 198, 200, 200, 200, 202, 205, 214, 236, 246, 252])]
    low = np.r_[[(0, 146, -985)], G([(230, 620), (250, 627), (330, 645), (355, 649), (430, 652), (500, 654), (560, 654), (620, 653.5), (680, 641), (735, 624)], [146] * 10)]
    xs = np.r_[0, 70, 140, 210, 280, 340, 385, 425, 470, 530, 590, 650, 705, 755, 800, 835, 862, 882, 896, 906]; at = lambda P: (lambda K: np.stack([xs, np.interp(xs, P[K, 0], P[K, 1]), np.interp(xs, P[K, 0], P[K, 2])], 1))(np.unique(np.round(P[:, 0], 2), return_index=True)[1])
    u, m, l = at(body), at(ledge), at(low); n = norm(np.gradient(l, axis=0)); o = np.stack([-n[:, 2], 0 * n[:, 0], n[:, 0]], 1); o = o if o[0, 2] < 0 else -o
    Rw = [u - o * 26, m - o * 10, m - o * 1 + (0, 1, 0), m + o * 1 + (0, -5, 0), l + (0, 12, 0) - o * 2, l + (0, 7, 0), l + (0, -2, 0), l - o * 90]; k = len(xs); V = np.concatenate(Rw); m = Mesh(V, [f for r in range(len(Rw) - 1) for i in range(k - 1) for f in ((r * k + i, r * k + i + 1, (r + 1) * k + i + 1), (r * k + i, (r + 1) * k + i + 1, (r + 1) * k + i))])
    m = m if m.N[4 * k:5 * k, 2].mean() < 0 else m.flipped(); B.put('Trim', facet(m, 26), color=(46, 47, 50))


def bonnet(B):
    """Large louvred vent in the middle, two locking pins, shut lines."""
    hz = B.zone((0, 1, -.1), .2, (-1, 900, 560, 1040, -960, 720)); L = rounded(np.array([(-300, -588), (0, -587), (120, -579), (216, -557), (268, -520), (283, -428), (288, -316), (291, -152), (294, 0), (298, 100), (130, 160), (0, 172), (-300, 172)], float), [2, 2, 2, 20, 40, 20, 5, 5, 5, 14, 5, 5, 2])
    a, ea, b, eb = B.take(B.region('top', L), B.zone((0, 1, 0), .3, (-1, 420, 800, 1060, -700, 300)), 34); B.put('Trim', wall(b, eb, 46), color=GLOSS); B.put('Trim', a.inset(44), color=(6, 6, 7)); g = Mesh(a.V, a.F, a.N); r = np.linspace(-570, 150, 8)
    for z0, z1 in zip(r[:-1], r[1:]):   # every louvre rises to its rear edge and drops to the next one
        p, _, ep, _ = cut(g, lambda m: np.maximum(z0 + 6 - m.V[:, 2], m.V[:, 2] - z1), size=44)
        d = 30 * np.clip((z1 - p.V[:, 2]) / (z1 - z0), 0, 1); q = Mesh(p.V - p.N * d[:, None], p.F); q = q if q.N[:, 1].mean() > 0 else q.flipped(); B.put('Trim', q, wall(q, ep, 9), color=(24, 24, 26))
    rim, _, er, _ = cut(a, lambda m: -sd_poly(m.V[:, [0, 2]], L) - 11, size=30); B.put('Trim', rim.inset(3), wall(rim.inset(3), er, 14), color=GLOSS)
    c = hit(B.base, B.cam['A'], [(470, 286)])[0]; j = np.linalg.norm(B.base.V - c, axis=1).argmin(); n = B.base.N[j]; cap = lathe([(-6, 37), (2.5, 36.5), (4, 34), (4, 22), (2, 20), (2, 14), (6, 13), (6.5, 1)], 26); x = np.cross((0, 0, 1), n); M = np.stack([n, norm(x), norm(np.cross(n, x))], 1); B.put('Trim', facet(Mesh(cap.V @ M.T, cap.F, cap.N @ M.T), 40).moved(c), color=(34, 35, 38))
    B.put('Body_hood', B.groove(lambda m, a=B.region('A', np.array(PANEL[0], float)), c=B.region('C', np.array(PANEL[1], float)): np.maximum(a(m), c(m) * .95), hz, 5.5 * B.cam['A'].scale((300, 780, -500)), 14, 90))


def skirts(B):
    """Black sill: slopes out from the paint edge to a sharp lower edge; a fin with its own lower blade at the front end."""
    z = np.array([400, 446, 470, 520, 600, 720, 860, 1020, 1200, 1380, 1560, 1740, 1900, 2060, 2160, 2230, 2286]); e = np.interp(z, [400, 520, 1100, 1560, 2286], [206, 200, 197, 207, 216]); x = np.interp(z, [400, 500, 1200, 2000, 2286], [948, 948, 946, 938, 918]); t = np.interp(z, [400, 1100, 1900, 2060, 2286], [252, 249, 250, 232, 206]) + 6; top = np.array([B.on(h, [w], [6])[0] for h, w in zip(t, z)])
    R = [top, np.c_[x - 3, e + 4, z], np.c_[x, e, z], np.c_[x - 3, e - 5, z], np.c_[np.full(len(z), 860.), e - 10, z]]; n = len(z); m = Mesh(np.concatenate(R), [f for r in range(4) for i in range(n - 1) for f in ((r * n + i, r * n + i + 1, (r + 1) * n + i + 1), (r * n + i, (r + 1) * n + i + 1, (r + 1) * n + i))]); m = m if m.N[:n, 0].mean() > 0 else m.flipped(); B.put('Trim', facet(m, 24), color=(40, 41, 44))
    P = np.array([(950, 236, 404), (950, 214, 470), (950, 190, 540), (950, 193, 1080), (950, 146, 1090), (952, 140, 600), (952, 134, 410)], float); Q = P - (14, 0, 0); k = len(P); f = [(0, 1, 6), (1, 5, 6), (1, 2, 5), (2, 3, 5), (3, 4, 5)]; m = Mesh(np.r_[P, Q], f + [(c + k, b + k, a + k) for a, b, c in f] + [q for i in range(k) for q in ((i, (i + 1) % k, (i + 1) % k + k), (i, (i + 1) % k + k, i + k))]); m = m if m.N[1, 0] > 0 else m.flipped(); B.put('Trim', facet(m, 24), color=(34, 35, 38))
    B.put('Trim', sweep([(962, 134, 406), (960, 140, 600), (957, 146, 1092)], [(-20, -3), (12, -3), (12, 3), (-20, 3)], up=(0, 1, 0)), color=(40, 41, 44))


def black_foot(B):
    """What is left of the painted arch lip below the sill belongs to the black skirt."""
    foot = lambda m: (lambda c: (c[:, 1] < 246) & (c[:, 0] > 640) & (c[:, 2] > 340) & (c[:, 2] < 470))(m.centers())
    for m in [B.shell] + B.parts['Body']: B.put('Trim', m.keep(foot(m)), color=(40, 41, 44))
    B.shell = B.shell.keep(~foot(B.shell)); B.parts['Body'] = [m.keep(~foot(m)) for m in B.parts['Body']]


def wing(B):
    """Blade across the boot lid whose ends come down to the rear corners; open in the middle."""
    from scipy.interpolate import LinearNDInterpolator
    s = B.base; k = (s.N[:, 1] > .3) & (s.V[:, 2] > 3100); Y = LinearNDInterpolator(s.V[k][:, [0, 2]], s.V[k][:, 1]); edge = lambda x: np.interp(x, [0, 297, 547, 697, 772, 800], [3620, 3618, 3588, 3556, 3508, 3440]) - 10; ground = lambda x, z: float(np.nan_to_num(Y(x, min(z, edge(x)))[()], nan=976.))
    T = np.array([(0, 1097, 3745), (200, 1095, 3743), (340, 1091, 3740), (430, 1087, 3735), (480, 1084, 3730), (540, 1079, 3721), (610, 1069, 3703), (680, 1054, 3676), (735, 1037, 3638), (778, 1012, 3580), (806, 984, 3500)], float); chord = [235, 235, 233, 231, 230, 228, 224, 214, 196, 160, 90]; free = [1, 1, 1, 1, .5, 0, 0, 0, 0, 0, 0]; Rw = []
    for (x, y, z), c, o in zip(T, chord, free):
        g, e = ground(x, z - c), edge(x); h = o * 50 + (1 - o) * (y - g - 3); q = [(z, y - 3), (z - 6, y), (z - c * .35, y - h * .28), (z - c * .75, y - h * .72), (z - c * .95, y - h * .98)]; a = [(z - c, y - h - 8), (z - c * .9, y - h - 16), (z - c * .4, y - h * .5 - 22), (z - 14, y - 24), (z - 2, y - 16)]
        m = max(min(e, z - 10), z - c * .85); b = [(z - c, g - 5), (z - c * .9, ground(x, z - c * .9) - 6), (m, ground(x, m) - 6), (m * .4 + z * .6, (ground(x, m) - 6) * .4 + (y - 20) * .6), (z - 2, y - min(16, (y - ground(x, m)) * .5))]; Rw.append([(x, v, w) for w, v in q + [tuple(o * np.array(p) + (1 - o) * np.array(t)) for p, t in zip(a, b)]])
    V = np.array(Rw, float); r, n = V.shape[:2]; m = Mesh(np.r_[V.reshape(-1, 3), [V[-1].mean(0) + (8, -6, -20)]], [f for i in range(r - 1) for j in range(n) for f in ((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n), (i * n + j, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))] + [((r - 1) * n + j, (r - 1) * n + (j + 1) % n, r * n) for j in range(n)]); m = m if m.N[2, 1] > 0 else m.flipped(); B.put('Trim', facet(m, 30), color=(17, 17, 19))


def diffuser(B, t):
    """Black insert with two pairs of large pipes in cut-outs, reflectors, wide reversing lamp in the middle, fins."""
    R, T = B.cam['R'], B.cam['T']; hole, t, eh, et = cut(t, B.region('T', soft([(690, 660), (700, 602), (718, 578), (745, 562), (800, 553), (838, 562), (850, 590), (862, 660)], 8)), size=28); B.put('Trim', wall(t, et, 150), color=DARK); B.put('Trim', hole.inset(148), color=(4, 4, 5))
    m, t, em, _ = cut(t, B.region('R', soft([(311, 488.5), (355, 493.5), (400, 500.5), (414, 506), (404, 507.5), (360, 500), (319, 495.5)], 1.5)), size=20); B.put('Trim', m.inset(-2), wall(m.inset(-2), em, 5), color=(150, 12, 16))
    f = t; zc = 3775; B.put('ReverseR', Mesh([(0, 314, zc + 18), (112, 318, zc + 14), (122, 341, zc + 10), (0, 345, zc + 14)], [(0, 1, 2), (0, 2, 3)])); B.put('Trim', box((254, 42, 40), (0, 330, zc - 14), 3), color=(12, 12, 13))
    side, mid, _, _ = cut(t, lambda m: 640 - m.V[:, 0], size=40); B.put('Trim', side, color=(50, 51, 55)); B.put('Trim', mid, color=(22, 22, 24))
    # keel: a raised middle panel, its edges run from the paint notch down and out; a fin stands behind it on both sides
    Q = np.array([(0, 374, 3772), (130, 364, 3764), (168, 356, 3758), (292, 302, 3750), (372, 256, 3738), (366, 244, 3734), (120, 258, 3762), (0, 260, 3768)], float); c = np.array([(0, 300, 3778)]); k = len(Q); p = Mesh(np.r_[Q, c, Q[1:6] - (0, 0, 70)], [(k, i + 1, i) for i in range(k - 1)] + [f for i in range(1, 5) for f in ((i, i + 1, k + i + 1), (i, k + i + 1, k + i))]); p = p if p.N[k, 2] > 0 else p.flipped(); B.put('Trim', facet(p, 25), color=(24, 24, 26))
    B.put('Trim', sweep(Q[1:5] + (0, 0, 1), [(-6, -6), (6, -6), (3, 5), (-3, 5)], up=(0, 1, .2)), color=(62, 63, 67)); B.put('Trim', box((12, 84, 190), (322, 240, 3630), 2, rot('z', -12) @ rot('x', -14)), color=(15, 15, 17))
    for c, w in (((708, 288, 3692), 24), ((597, 288, 3744), 16)):
        a, d = base.tip(np.zeros(3), 57, 210, .3); M = rot('y', w); B.put('Metal', a.transform(M).moved(c), color=(158, 158, 162)); B.put('Trim', d.transform(M).moved(c), color=(5, 5, 6))


def fork_wheel(rim, width, dish=20, w=(25, 27, 22)):
    """Five pairs of parallel spokes that bend towards each other near the hub, 20 inch."""
    R = rim - 10; out = [rim_barrel(rim, width)]
    def pt(r, t, a, x=0): q = np.hypot(r, t); return np.array([-dish * (1 - min(q / R, 1) ** 2) - 3 + x, r * np.cos(a) - t * np.sin(a), r * np.sin(a) + t * np.cos(a)])
    for k in range(5):
        a = k * 2 * np.pi / 5
        for s in (-1, 1): P = [pt(.14 * R, s * 13, a, -4), pt(.43 * R, s * 43, a), pt(.985 * R, s * 50, a)]; out += [rib(P[0], P[1] + (P[1] - P[0]) * .04, w[0], w[1], 0, 34, 6), rib(P[1] - (P[2] - P[1]) * .03, P[2], w[1], w[2], 0, 34, 6)]
        out.append(rib(pt(.13 * R, 0, a, -9), pt(.36 * R, 0, a, -9), 30, 64, 0, 24, 3))
    out.append(lathe([(-dish - 38, .31 * R), (-dish - 6, .295 * R), (-dish - 1, .26 * R), (-dish - 1, .14 * R), (-dish + 7, .135 * R), (-dish + 9, .11 * R), (-dish + 8, 1)], 30))
    for k in range(5): t = (2 * k + 1) * np.pi / 5; c = .205 * R; out.append(lathe([(-dish - 3, 11.5), (-dish + 12, 11), (-dish + 15, 7), (-dish + 15, .5)], 6).moved((0, c * np.cos(t), c * np.sin(t))))
    m = join(*out); m.C = None; return m


def wheels():
    """Modelled as right-hand wheels: hub centre at the origin, outer face towards +x."""
    out = {}
    for n, r, w in (('Wheel', TYRE_F, TW_F), ('Rear', TYRE_R, TW_R)):
        ty = tyre(r, w, 270, 40); ri = fork_wheel(270, w * .9); d, c = brake(270, disc=.80, color=(168, 18, 22), angle=180 if n == 'Wheel' else 0); s = w / 2; out[n + 'Tire'], out[n + 'Rim'], out[n + 'Disc'], out[n + 'Caliper'] = [m.moved((s, 0, 0)) for m in (ty, ri, d, c)]
    return out


def build(levels=2):
    B = Builder(cage().surface(levels, shape=shape)); D = os.path.dirname(os.path.abspath(__file__)); B.cam = {**cameras(D + '/mustero_cams.json'), **cameras(D + '/fury_interceptor_cams.json')}
    base.undercut(B); base.door_line(B); flare(B); base.arches(B, ((ARCH_F, 5, 392, 532), (base.ARCH_R, 2712, 400, 520))); glassy = base.glasshouse(B); cheek(B); nose(B); bonnet(B); base.sides(B, ('A', LAMP_SEAM)); skirts(B); black_foot(B); glassy.append(base.tail(B, diffuser)); wing(B); base.plates(B, (0, 482, -952), rot('x', 2) @ rot('y', 180), (0, 604, 3772), rot('x', 11))
    h, low, g = base.wing_mirror(); B.put('Trim', join(h, low), color=GLOSS); B.put('Metal', g); base.cabin(B, glassy)
    under = Mesh([(-520, 180, -760), (520, 180, -760), (560, 190, 440), (800, 190, 440), (800, 200, 2290), (560, 210, 2290), (560, 250, 3620), (-560, 250, 3620), (-560, 210, 2290), (-800, 200, 2290), (-800, 190, 440), (-560, 190, 440)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); under = under if under.N[0, 1] < 0 else under.flipped(); B.whole['Trim_under'] = under.color(rgb(DARK))
    B.empties.update({'LightbarMount': ((0, 1384, 1700), (0, 1, 0)), 'ExhaustL': ((-652, 300, 3720), (0, 0, 1)), 'ExhaustR': ((652, 300, 3720), (0, 0, 1)), 'SpoilerMount': ((0, 1036, 3560), (0, 1, 0)), 'PushbarMount': ((0, 420, -955), (0, 0, -1))})
    B.wheels = wheels(); return B


RED_SIGNALS = True
SLIM = {**{n: dict(error=1.7, bend=4) for n in ('Body', 'Body_hood', 'Body_door')}, 'Trim': dict(error=5, angle=26), 'Interior': dict(error=.9), 'Metal': dict(error=2.0)}
AXLES = {'F': (1615 / 2, 345, 0), 'R': (1622 / 2, 348, WB)}
