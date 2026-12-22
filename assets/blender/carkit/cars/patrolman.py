"""`patrolman`: police version of the `warden` body: V6 front with a black centre section, steel wheels, police cabin."""
import numpy as np
from warden_body import *
from warden_body import cage as body_cage, shape
from kit import brake, steel_wheel, tyre

SLIM = dict(SLIM, Interior=1.9, Body_hood=1.4, Trim=1.2)
PHOTOS = 'warden'   # shared photos and cameras
FRONT = [
    [(0, 212, -800), (240, 212, -790), (470, 205, -730), (650, 198, -640)],
    [(0, 226, -920), (240, 224, -908), (470, 214, -850), (690, 200, -740)],
    [(0, 250, -932), (240, 249, -918), (480, 241, -860), (706, 230, -750)],
    [(0, 270, -808), (240, 270, -798), (480, 282, -768), (704, 300, -700)],
    [(0, 402, -890), (240, 402, -877), (480, 402, -830), (712, 412, -742)],
    [(0, 572, -922), (240, 570, -908), (478, 565, -850), (705, 575, -745)],
    [(0, 628, -905), (240, 626, -892), (470, 615, -835), (690, 645, -735)],
    [(0, 752, -893), (240, 750, -868), (460, 748, -800), (665, 765, -712)],
    [(0, 805, -835), (235, 802, -812), (450, 798, -745), (640, 812, -665)],
]
CORNER = {0: {-600: (780, 192)}, 1: {-600: (820, 194), -490: (882, 196)}, 2: {-600: (838, 232), -490: (898, 236)}, 3: {-600: (838, 330), -490: (902, 350)}, 4: {-600: (842, 450), -490: (906, 480)}}
# photo outlines: B front right (blue car), N front right (police car)
FASCIA = [(586, 487), (587, 481), (594, 474), (605, 466), (615, 460), (625, 456), (639, 455), (655, 457), (695, 461), (735, 467), (775, 471), (811, 474), (836, 477), (880, 477.5), (940, 473.5), (1000, 466.5), (1050, 459), (1100, 450), (1150, 440), (1200, 430), (1200, 640), (1150, 642), (1120, 652), (1080, 662), (1040, 670), (1000, 677), (960, 684), (935, 686), (922, 684), (912, 678), (905, 665), (895, 646), (884, 636), (876, 622), (866, 600), (858, 582), (853, 575), (841, 566), (825, 562), (795, 559), (755, 554), (705, 547), (665, 540), (635, 531), (611, 520), (595, 505)]
GRILLE = [(833, 480), (836, 479), (880, 480), (940, 476), (1000, 469), (1050, 461.5), (1100, 452.5), (1150, 442.5), (1200, 432), (1200, 492), (1160, 507), (1120, 520), (1080, 532), (1040, 541), (1000, 547), (960, 552), (920, 556), (885, 558), (868, 556), (857, 551), (849, 540), (841, 520), (834, 500)]
BAR = [(843, 498), (858, 502.5), (880, 503), (940, 500), (1000, 493.5), (1035, 488), (1041, 484.5), (1043, 478), (1041, 455), (1054, 453), (1057, 478), (1058, 499), (1054, 503.5), (1000, 511), (940, 516), (880, 519.5), (868, 519.5), (850, 516)]
LOWER = [(895, 641), (960, 637), (1010, 631), (1060, 622), (1140, 603), (1200, 585), (1200, 645), (1150, 660), (1100, 672), (1040, 684), (1000, 690), (960, 696), (935, 698), (922, 695), (910, 685), (903, 668)]
VENT = [(932, 511), (938, 500), (945, 489), (954, 482), (966, 479.5), (1015, 479.5), (1023, 480.5), (1028, 487), (1031, 503), (1028, 509), (1015, 510.5), (960, 511.5)]


def cage(): return body_cage(front=FRONT, rows=CORNER, crease=[(2, 'F', 4, 3.0), (1, 'F', 4, 1.6), (3, 'F', 2, 1.2), (4, 'F', 1, 1.4)])


def front(B):
    """Lamps, barred grille and black centre section in one opening, mesh under it, slotted side vents."""
    fz = B.zone((.3, 0, -1), .0, (-1, 960, 250, 830, -1000, -330)); a, _ = B.opening(B.region('B', ref(FASCIA, 3)), fz, 30, size=24, wall_color=GLOSS)
    lamp, rest, _, em = cut(a.inset(4), B.region('B', ref(LAMP, 3)), size=26, where=B.zone(None, box=(330, 1000, 500, 900, -1000, -300))); headlamp(B, lamp); B.put('Trim', wall(rest, em, 30), color=GLOSS)
    low, rest, _, el = cut(rest, B.region('B', ref(LOWER, 4)), size=24, where=B.zone(None, box=(-1, 520, 240, 460, -1000, -700))); B.put('Trim', wall(rest, el, 95, direction=(0, 0, 1)), color=DARK)
    gr, rest, _, eg = cut(rest, B.region('B', ref(GRILLE, 5)), size=20); B.put('Trim', rest, color=GLOSS); inner, ring, _, er = cut(gr.inset(-3), B.region('B', ref(GRILLE, 5), -2.2), size=16); B.put('Trim', ring, wall(ring, er, 52), color=(17, 17, 19))
    bar, hole, eb, _ = cut(inner.inset(8), B.region('B', ref(BAR, 1.5)), size=16); inside, edge, _, e2 = cut(bar, B.region('B', ref(BAR, 1.5), -1.1), size=10); B.put('Trim', shaded(hole.inset(72)), color=(3, 3, 4)); B.keep('Trim', shaded(comb(hole.inset(38), 112, 5, 16, squash=.22, color=(17, 17, 19))))
    B.put('Trim', edge, color=(30, 31, 33)); B.put('Trim', shaded(inside.inset(6)), shaded(wall(edge, e2, 6)), color=(11, 11, 12)); B.put('Trim', wall(bar, eb, 46), color=(12, 12, 13))
    B.keep('Trim', shaded(comb(low.inset(28), 112, 5, 16, squash=.22, color=(19, 19, 21)))); B.put('Trim', shaded(low.inset(52)), color=(3, 3, 4))
    vz = B.zone((.3, 0, -1), -.3, (470, 880, 250, 430, -900, -540)); a, _ = B.opening(B.region('N', ref(VENT, 1.5)), vz, 50, size=18, wall_color=DARK); B.put('Trim', a.inset(48), color=(6, 6, 7))
    for y in (318, 350): slat, _, e, _ = cut(a.inset(14), lambda m, y=y: np.abs(m.V[:, 1] - y) - 7, size=18); B.put('Trim', slat, wall(slat, e, 20), color=(30, 31, 33))


def creases(x, z, fade):
    """Bonnet without scoop: narrow raised spine, wide plateau with a sharp shoulder, shallow scallop beside it."""
    xc = np.interp(z, [-640, -593, -477, -240, 200], [363, 365, 370, 400, 450]); xo = np.interp(z, [-610, -470, -86, 200], [530, 600, 700, 745])
    return (14 - 6 * (1 - step((x - 38) / 16)) + 10 * step((x - xc) / 22)) * (1 - step((x - xc - 34) / np.maximum(xo - xc - 34, 40))) * fade(x, z)


# photo outlines: Q rear left (police car)
VALANCE = [(727, 616), (745, 598), (760, 580), (775, 570), (790, 562), (810, 555), (840, 551), (880, 547), (960, 543), (1060, 536), (1180, 522), (1180, 660), (727, 660)]
PLATE = [(-30, 700), (205, 697), (262, 680), (298, 640), (333, 580), (360, 540), (366, 531), (-30, 531)]   # x, y


def rear(B):
    """Bumper with a pressed ledge and the plate hollow, dark valance with recessed pipes, plain boot."""
    zone = B.zone((0, 0, 1), .15, (-1, 800, 470, 700, 3880, 4300)); B.recess(B.region('rear', [(-30, 503), (720, 503), (720, 668), (-30, 668)]), zone, lambda V: 9 * step((V[:, 1] - 504) / 34) * (1 - step((V[:, 1] - 535) / 130)) * step((715 - np.abs(V[:, 0])) / 160), size=24, fine=8)
    o = np.array(ref([(-900, 702)] + PLATE[1:-1], 6) + [(480, 380), (-900, 380)]) if isinstance(ref(PLATE, 6), list) else np.concatenate([ref([(-900, 702)] + PLATE[1:-1], 6), [(480, 380), (-900, 380)]])
    def deep(V): p = np.stack([np.abs(V[:, 0]), V[:, 1]], 1); a, d = 42 / 166 * (p[:, 1] - 531), 1.5 + 1.35 * np.maximum(-sd_poly(p, o), 0); return np.clip(-6 * np.log(np.exp(-a / 6) + np.exp(-d / 6)), 0, 60)
    B.recess(B.region('rear', ref(PLATE, 10)), B.zone((0, 0, 1), .3, (-1, 420, 500, 720, 3900, 4300)), deep, size=20, fine=9)
    c = (553, 336); valance(B, 'Q', VALANCE, c, 62)
    tip = lathe([(200, 32), (4, 32), (0, 34), (0, 36), (200, 36)], 18); tip = facet(tip, 40).transform(rot('x', 6) @ rot('y', 90)); hol = lathe([(0, 33), (0, .5)], 18).transform(rot('y', -90)); hol = hol if hol.N[:, 2].mean() > 0 else hol.flipped()
    B.put('Metal', tip.moved((c[0], 334, 4010 - tip.V[:, 2].max())), color=(96, 95, 96)); B.put('Trim', hol.moved((c[0], 334, 3985 - hol.V[:, 2].max())), color=(4, 4, 4))


def spotlight(B, at=(-739, 1206, 744)):
    """Pillar spotlight on the driver's side with its handle shaft."""
    s = lathe([(-74, 26), (-66, 48), (-42, 64), (-8, 70), (26, 70), (32, 66), (32, 60)], 22).transform(rot('y', 90)); s = s if (s.N * s.V).sum() > 0 else s.flipped(); g = lathe([(24, 61), (30, 34), (32, .5)], 22).transform(rot('y', 90)); g = g if g.N[:, 2].mean() < 0 else g.flipped(); at = np.array(at, float)
    B.whole['Metal_spot'] = join(s.color(rgb((26, 26, 28))), g.color(rgb((206, 210, 216)))).moved(at); B.whole['Trim_spot'] = sweep([at + (0, -60, 0), at + (-8, -100, 16), at + (-34, -118, 60), at + (-48, -114, 104)], [(-9, -9), (9, -9), (9, 9), (-9, 9)]).color(rgb(DARK))


def build(levels=2):
    B = start(cage(), levels); base = B.shell.copy()
    sides(B); glassy = screens(B); rear_lamps(B); front(B); rear(B); B.put('Body_hood', press(*bonnet(B, creases))); shut_lines(B); mirrors(B); details(B); spotlight(B)
    furnish(B, base, glassy, ((0, 474, -934), 3), rear_plate(B, 612), (553, 334, 4010), layout='police', lever='column', partition=2050, screen=(250, 156), seat_color=(36, 37, 40), seat_mid=(44, 45, 49))
    B.wheels = wheels() if levels > 1 else {}; return B


def wheels():
    """Black steel wheels with a ring of round holes and large chrome centre caps."""
    ty = tyre(364, 225, 241); d, c = brake(241, color=(40, 40, 43), inset=112); s = 225 / 2; m = lambda x: x.moved((s, 0, 0))
    ri, _ = steel_wheel(241, 200, hole=(0, 0, .101), nuts=False, fine=10, profile=[(-34, 1), (-25, .94), (-19, .88), (-18, .72), (-13, .66), (-11, .625), (-16, .58), (-28, .50), (-34, .40), (-35, .1)])
    cap = lathe([(-38, 86), (-27, 86), (-23, 82), (-14, 73), (-6, 60), (-2, 48), (1, 44), (10, 42), (14, 36), (15, .5)], 28); cap = (cap if cap.N[:, 0].mean() > 0 else cap.flipped()).color(rgb((204, 206, 211)))
    return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}
