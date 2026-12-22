"""`warden`: Dodge Charger R/T Scat Pack (2015 to 2023)."""
import numpy as np
from warden_body import *
from warden_body import cage as body_cage, shape
from kit import brake, cast_wheel, tyre

FRONT = [
    [(0, 192, -780), (240, 192, -770), (470, 190, -720), (640, 188, -650)],
    [(0, 200, -925), (240, 200, -912), (475, 191, -868), (705, 187, -798)],
    [(0, 232, -930), (240, 232, -917), (482, 226, -872), (716, 222, -802)],
    [(0, 288, -872), (240, 288, -860), (480, 292, -808), (704, 298, -714)],
    [(0, 505, -906), (240, 505, -893), (480, 502, -852), (716, 500, -768)],
    [(0, 563, -922), (240, 561, -908), (478, 555, -858), (712, 552, -770)],
    [(0, 628, -905), (240, 623, -890), (470, 602, -845), (698, 600, -752)],
    [(0, 752, -893), (240, 750, -868), (460, 748, -800), (665, 765, -712)],
    [(0, 805, -835), (235, 802, -812), (450, 798, -745), (640, 812, -665)],
]
CORNER = {0: {-600: (760, 190)}, 1: {-600: (862, 192), -490: (892, 198)}, 2: {-600: (874, 227), -490: (905, 232)}, 3: {-600: (834, 310), -490: (898, 330)}, 4: {-600: (860, 510), -490: (910, 515)}, 5: {-600: (858, 585), -490: (910, 605)}, 6: {-600: (836, 662)}}
k3, n2, n3 = crop(770, 380, 3.1), crop(790, 385, 5), crop(860, 480, 3.8)
# photo outlines: F front right
MASK = n2([(55, 190), (55, 175), (75, 150), (120, 120), (180, 85), (250, 60), (350, 55), (500, 70), (700, 95), (900, 118), (1100, 143), (1200, 148), (1300, 153), (1450, 153)]) + k3([(1150, 93), (1300, 75), (1400, 52), (1400, 188), (1300, 208), (1200, 226), (1050, 245), (950, 256)]) + n2([(1350, 405), (1280, 450), (1220, 480), (1150, 485), (1000, 478), (800, 462), (600, 440), (400, 405), (250, 360), (150, 310), (100, 275), (60, 215)])
FRAME = n2([(72, 190), (75, 172), (95, 150), (140, 118), (190, 92), (255, 66), (350, 60), (500, 75), (700, 100), (900, 123), (1100, 147), (1200, 152), (1300, 157), (1450, 157)]) + k3([(1150, 96), (1300, 78), (1400, 55), (1400, 170), (1320, 185), (1200, 206), (1000, 233), (900, 242)]) + n2([(1300, 352), (1250, 385), (1200, 415), (1150, 425), (1000, 418), (800, 408), (600, 395), (400, 372), (300, 352), (200, 320), (150, 290), (105, 240)])
RING = n2([(1090, 165), (1110, 158), (1330, 168), (1365, 185), (1410, 240), (1380, 275), (1330, 310), (1280, 335), (1230, 350), (1160, 352), (1130, 320), (1105, 250)])
HOLE = n2([(1140, 180), (1320, 182), (1352, 205), (1372, 238), (1340, 262), (1300, 290), (1250, 312), (1175, 316), (1155, 290), (1142, 230)])
OPEN = n3([(800, 110), (830, 97), (900, 88), (1000, 72), (1150, 45), (1300, 18), (1300, 340), (1250, 362), (1100, 407), (950, 437), (750, 460), (582, 472), (575, 460), (585, 430), (610, 370), (650, 300), (700, 230), (750, 160)])
PANEL = n3([(840, 92), (900, 88), (1000, 72), (1150, 45), (1300, 18), (1300, 150), (1150, 190), (1000, 225), (850, 248), (680, 264), (700, 230), (750, 160), (800, 110)])
FOG = n3([(72, 445), (74, 420), (100, 380), (140, 330), (190, 297), (250, 288), (370, 290), (375, 305), (330, 360), (270, 420), (215, 455), (190, 465), (150, 480), (110, 482), (82, 472)])


def cage(): return body_cage(front=FRONT, rows=CORNER, crease=[(2, 'F', 4, 3.0), (1, 'F', 4, 2.0), (3, 'F', 3, .8)])


def front(B):
    """Lamps and grille in one grey surround, lower opening with panel, fog hollows."""
    fz = B.zone((.3, 0, -1), .0, (-1, 960, 530, 830, -1000, -330)); a, _ = B.opening(B.region('F', ref(MASK, 3)), fz, 60, size=30, wall_color=GLOSS); inner, rim, ei, er = cut(a.inset(1), B.region('F', ref(FRAME, 3)), size=26); B.put('Trim', rim, wall(rim, er, 40), color=(66, 69, 74))
    lamp, mesh, el, em = cut(inner.inset(4), B.region('B', ref(LAMP, 3)), size=26, where=B.zone(None, box=(330, 1000, 500, 900, -1000, -300))); headlamp(B, lamp); B.put('Trim', wall(mesh, em, 30), color=GLOSS)
    ring, mesh, e1, _ = cut(mesh, B.region('F', ref(RING, 3)), size=20); hole, ring, _, e2 = cut(ring.inset(2), B.region('F', ref(HOLE, 3)), size=18); B.put('Trim', ring, wall(ring, e2, 55, direction=(.05, 0, 1)), color=(62, 65, 70)); r2, _, e3, _ = cut(ring, lambda m: np.full(len(m.V), -1.0)); B.put('Trim', hole.inset(55), color=(5, 5, 6))
    B.keep('Trim', comb(mesh.inset(16), 60, 5.5, 18, where=lambda X: X[:, 0] < 505)); B.put('Trim', mesh.inset(42), color=(5, 5, 6))
    oz = B.zone((0, 0, -1), .05, (-1, 800, 230, 560, -1000, -560)); a, _ = B.opening(B.region('F', ref(OPEN, 4)), oz, 95, size=34, wall_color=GLOSS); pan, low, ep, _ = cut(a, B.region('F', ref(PANEL, 2)), size=34)
    B.put('Trim', pan.inset(22), wall(pan.inset(22), ep, 40), color=(58, 60, 63)); B.keep('Trim', comb(low.inset(38), 66, 6, 18)); B.put('Trim', low.inset(66), color=(5, 5, 6))
    gz = B.zone((.3, 0, -1), .0, (560, 960, 230, 460, -900, -480)); a, _ = B.opening(B.region('F', ref(FOG, 3)), gz, 40, size=22, wall_color=DARK); c = B.cam['F'].at(*n3([(200, 385)])[0], 2, -650); cup, rest, ec, er2 = cut(a.inset(26), B.region('F', ref(n3([(200 + 62 * np.cos(t), 385 + 52 * np.sin(t)) for t in np.linspace(0, 2 * np.pi, 20)[:-1]]), 1)), size=18); B.put('Trim', rest, color=(30, 31, 33)); B.put('Trim', wall(rest, er2, 40, direction=(-.2, 0, 1)), color=(18, 18, 20)); B.put('Trim', cup.inset(34), color=(5, 5, 6))


r0, r5 = crop(20, 320, 4), crop(310, 420, 4)
# photo outlines: R rear right
VALANCE = r0([(20, 650), (130, 700), (300, 760), (520, 820), (700, 865), (850, 895), (960, 915), (1050, 955), (1130, 1015), (1210, 1085), (1290, 1145), (1360, 1185), (1430, 1230), (1430, 1500), (0, 1500), (0, 640)])
SLOT = r5([(110, 205), (430, 185), (545, 180), (558, 195), (552, 260), (533, 350), (503, 430), (480, 472), (400, 497), (300, 505), (185, 498)])
VENT = r5([(512, 205), (551, 193), (549, 260), (528, 348), (500, 420), (486, 424), (500, 330)])
PLATE = [(-30, 697), (215, 694), (262, 680), (292, 645), (341, 578), (394, 501), (425, 455), (-30, 452)]   # x, y
DECK = [(0, 1095, 4070), (116, 1094, 4067), (230, 1092, 4060), (337, 1090, 4051), (400, 1088, 4042), (440, 1086, 4035), (540, 1079, 4008), (625, 1072, 3970), (669, 1067, 3931), (700, 1062, 3890), (714, 1059, 3863), (724, 1059, 3838), (731, 1062, 3815)]


def scoop(x, z, fade):
    """Dome with an air scoop: the plate beside the dome is lower, a ramp runs down into the mouth."""
    e = np.interp(z, [-690, -560, -465, -250, -100, 83, 200, 420], [120, 170, 228, 262, 292, 314, 305, 285]); a = np.where(z < mouth(x), step((z + 705) / 240), 1.); side = step((x - e) / 85)
    return 22 * (1 - a + a * side) * fade(x, z) + np.where(z < mouth(x), 36 * a * step((e - x) / 60), 0)


mouth = lambda x: -446 - 24 * (x / 228) ** 2


def bonnet_scoop(B):
    m, d = bonnet(B, scoop); ramp = [(-20, -446)] + [(x, mouth(x)) for x in np.linspace(0, 226, 14)] + [(170, -560), (120, -690), (-20, -700)]; lo, hi, _, eh = cut(m, B.region('top', ramp), size=17)
    top = press(hi, lambda V: d(np.where(np.abs(V[:, :1]) < 226, V + (0, 0, .5), V))); low = press(lo, lambda V: d(V - (0, 0, .5))); B.put('Body_hood', top, low)
    from scipy.interpolate import LinearNDInterpolator as I
    X = np.linspace(0, 224, 15); at = lambda M, dz: I(M.V[:, [0, 2]], M.V[:, 1])(X, mouth(X) + dz); y1, y0 = at(top, 6), at(low, -6); Z = mouth(X); L = lambda *q: np.stack([np.stack([X, y, Z + dz], 1) for y, dz in q], 1)
    B.put('Body_hood', grid(L((y1, 0), (y1 - 5, -2), (np.maximum(y1 - 9, y0), 1)), toward=(0, 950, -900))); B.put('Trim', grid(L((np.maximum(y1 - 9, y0), 1), (np.maximum(y1 - 12, y0), 60)), DARK, toward=(0, 900, -430)), grid(L((y0, 0), (y0 - 4, 60)), DARK, toward=(0, 1100, -430)), grid(L((y0 - 4, 48), (y1, 48)), (5, 5, 6), toward=(0, 950, -900)))
    B.keep('Trim', comb(grid(L((y0 - 3, 20), (y1 - 6, 20)), toward=(0, 950, -900)), 32, 4, 8, squash=.5))


def hollow(x, y):
    """Depth of the number plate hollow: a plane leaning in towards the top, sloping sides."""
    a, b = 50 * (y - 452) / 235, 2 + 1.15 * np.maximum(0, (425 - np.abs(x)) * .822 - (y - 455) * .57); return np.clip(-7 * np.log(np.exp(-a / 7) + np.exp(-b / 7)), 0, 60)


def rear(B):
    """Bumper with plate hollow and side slots, dark valance with two round tips, boot spoiler."""
    q = ref(PLATE, 10); f = lambda V: hollow(V[:, 0], V[:, 1]); B.recess(B.region('rear', q), B.zone((0, 0, 1), .3, (-1, 500, 430, 720, 3900, 4300)), f, size=20, fine=11)
    sz = B.zone((.8, 0, .6), .1, (560, 1000, 400, 720, 3700, 4110)); R = B.cam['R']; B.recess(B.region('R', ref(SLOT, 2)), sz, lambda V: 42 * step((R(V)[:, 0] - 337) / 108) ** .8, size=18, fine=13); a, _ = B.opening(B.region('R', ref(VENT, 1.5)), sz, 16, size=16, wall_color=DARK); B.keep('Trim', comb(a.inset(8), 28, 4, 8, axes=(2, 1), squash=.6)); B.put('Trim', a.inset(15), color=(5, 5, 6))
    v = ref(VALANCE, 3); a, ea, b, eb = B.take(B.region('R', v), B.zone((0, 0, 1), -.35, (-1, 860, 150, 480, 3840, 4300)), 26); B.put('Trim', wall(b, eb, 8), color=DARK)
    c = (531, 322); r = lambda V: np.hypot(V[:, 0] - c[0], np.minimum(V[:, 1] - c[1], 0) * .0 + np.maximum(V[:, 1] - c[1], 0)); a = refine(a, lambda m: np.maximum(r(m.V) - 105, 0) + 0, 14); a = press(a, lambda V: 7 * step(-sd_poly(R(V), v) / 2.4) + 34 * (1 - step((r(V) - 60) / 48)))
    hole, a, _, ea = cut(a, lambda m: np.where(m.V[:, 1] > c[1], np.hypot(m.V[:, 0] - c[0], m.V[:, 1] - c[1]), np.abs(m.V[:, 0] - c[0])) - 66, size=16); B.put('Trim', a, color=(50, 51, 54)); B.put('Trim', wall(a, ea, 150, direction=(0, 0, -1)), color=(20, 20, 21))
    M = rot('y', -90); tip = lathe([(230, 44), (10, 44), (2, 46), (0, 49), (3, 52), (12, 52), (230, 51)], 26); tip = facet(tip, 40).transform(rot('y', 90)); hol = lathe([(0, 45), (0, .5)], 26).transform(M); hol = hol if hol.N[:, 2].mean() > 0 else hol.flipped(); B.put('Metal', tip.moved((c[0], 316, 4050 - tip.V[:, 2].max())), color=(186, 188, 193)); B.put('Trim', hol.moved((c[0], 316, 3990 - hol.V[:, 2].max())), color=(4, 4, 4))
    x = np.array(DECK)[:, 0]; ducktail(B, DECK, np.interp(x, [0, 337, 410, 440, 540, 625, 669, 700, 714, 724, 731], [1154, 1149, 1151, 1158, 1146, 1130, 1118, 1105, 1094, 1081, 1066]), np.interp(x, [0, 230, 440, 540, 625, 669, 700, 714, 724, 731], [1112, 1110, 1102, 1093, 1081, 1068, 1061, 1059, 1060, 1063]))


def build(levels=2):
    B = start(cage(), levels); base = B.shell.copy()
    sides(B); glassy = screens(B); rear_lamps(B); front(B); rear(B); bonnet_scoop(B); shut_lines(B); mirrors(B); details(B); furnish(B, base, glassy, ((0, 455, -914), 5), rear_plate(B, 601), (531, 316, 4084))
    B.wheels = wheels() if levels > 1 else {}; return B


def wheels():
    sy = lambda c, P: [(r, c - t) for r, t in P[::-1]] + [(r, c + t) for r, t in P if t]
    W = [sy(180, [(.395, 0), (.40, 9), (.425, 12.4), (.50, 15.2), (.62, 18.3), (.78, 20.9), (.955, 22.8), (.957, 11)]) + [(.957, 180)], sy(0, [(.305, 0), (.315, 9), (.345, 16), (.40, 17.2), (.5, 14.6), (.62, 12.5), (.78, 10.8), (.955, 9.5)])]     # five U loops, open between them
    ri, cap = cast_wheel(280, 235, W, 5, profile=[(1, 6), (.9, 12), (.62, 36), (.38, 58), (.2, 66), (.01, 66)], lug=.225, cap=.145, bevel=(.009, 4), thick=46, turn=-10.5); ty = tyre(364, 245, 280); d, c = brake(280, color=(26, 26, 28), inset=108); s = 245 / 2; m = lambda x: x.moved((s, 0, 0)); return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}
