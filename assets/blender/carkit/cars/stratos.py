"""`stratos`: shape of the BMW M4 Competition (G82). Numbers in mm, read from solved reference photos."""
import numpy as np
from cage import Cage  # noqa: E402

WB, LENGTH, WIDTH, HEIGHT = 2857, 4794, 1887, 1393
TYRE_F, TYRE_R, TW_F, TW_R = 338, 340, 275, 285

STA = [-560, -470, -370, -190, 0, 200, 390, 660, 920, 1250, 1650, 2050, 2420, 2640, 2857, 3070, 3290, 3500, 3700]
# rows from the underside to the belt line: (z, x, y[, dz]); the first and last station are the front and rear corners
ROWS = [
    [(-560, 740, 160), (-370, 780, 150), (0, 780, 150), (660, 780, 160), (2050, 780, 170), (2857, 780, 200), (3290, 760, 215), (3700, 660, 226)],
    [(-560, 880, 150, 20), (-470, 915, 150), (-370, 933, 148), (0, 938, 148), (390, 925, 150), (660, 915, 155), (2050, 915, 165), (2420, 925, 175), (2857, 935, 200), (3290, 915, 215), (3500, 868, 220), (3700, 770, 230, -30)],
    [(-560, 882, 225, 30), (-470, 912, 222), (-370, 933, 225), (0, 945, 285), (390, 930, 262), (660, 921, 262), (1250, 915, 264), (2050, 918, 285), (2420, 934, 300), (2857, 946, 320), (3290, 922, 310), (3500, 872, 300), (3700, 784, 290, -38)],
    [(-560, 878, 330, 4), (-470, 908, 330), (-370, 931, 335), (0, 946, 420), (390, 922, 380), (660, 908, 375), (1250, 901, 378), (2050, 907, 395), (2420, 932, 410), (2857, 947, 430), (3290, 914, 405), (3500, 864, 380), (3700, 789, 358, -36)],
    [(-560, 872, 440, -14), (-470, 904, 440), (-370, 929, 442), (0, 946, 520), (390, 913, 500), (660, 897, 495), (1250, 889, 500), (2050, 896, 515), (2420, 928, 530), (2857, 947, 545), (3290, 905, 520), (3500, 856, 500), (3700, 796, 485, 5)],
    [(-560, 864, 545, -46), (-470, 900, 550), (-370, 926, 560), (0, 943, 620), (390, 907, 608), (660, 893, 605), (1250, 889, 612), (2050, 896, 625), (2420, 921, 640), (2857, 943, 655), (3290, 888, 640), (3500, 846, 630), (3700, 802, 621, 50)],
    [(-560, 820, 612, -20), (-470, 878, 628), (-370, 914, 645), (0, 936, 710), (390, 902, 712), (660, 895, 715), (1250, 895, 722), (2050, 900, 738), (2420, 912, 755), (2857, 929, 765), (3290, 862, 755), (3500, 828, 750), (3700, 790, 745, 10)],
    [(-560, 742, 680, -5), (-470, 826, 694), (-370, 876, 718), (0, 908, 792), (390, 898, 805), (660, 893, 814), (1250, 894, 828), (2050, 892, 850), (2420, 892, 870), (2857, 898, 884), (3290, 826, 884), (3500, 782, 884), (3700, 712, 886, 25)],
    [(-560, 690, 716), (-470, 762, 740), (-370, 795, 780), (-190, 828, 838), (0, 843, 874), (200, 846, 898), (390, 836, 908), (660, 816, 910), (920, 806, 915), (1250, 804, 934), (1650, 797, 954), (2050, 784, 985), (2420, 752, 1022), (2640, 735, 1044), (2857, 728, 1046), (3070, 733, 1028), (3290, 733, 1010), (3500, 704, 1000), (3700, 645, 990, 60)],
]
# front: per row, columns from the centre outwards (x, y, z)
FRONT = [
    [(0, 165, -690), (180, 165, -685), (350, 163, -670), (600, 160, -620)],
    [(0, 148, -828), (190, 148, -816), (370, 147, -785), (655, 147, -690)],
    [(0, 215, -858), (190, 216, -846), (370, 218, -815), (662, 222, -724)],
    [(0, 320, -848), (190, 320, -836), (368, 322, -790), (668, 330, -706)],
    [(0, 435, -856), (190, 435, -843), (366, 438, -792), (662, 440, -712)],
    [(0, 540, -860), (190, 540, -846), (362, 540, -797), (650, 548, -728)],
    [(0, 620, -856), (188, 622, -842), (350, 622, -790), (545, 606, -712)],
    [(0, 700, -836), (184, 702, -818), (330, 698, -780), (490, 668, -702)],
    [(0, 768, -786), (175, 766, -772), (320, 750, -742), (500, 722, -676)],
]
REAR = [
    [(0, 225, 3700), (200, 225, 3700), (420, 225, 3700), (580, 225, 3690)],
    [(0, 235, 3850), (200, 235, 3846), (420, 235, 3832), (600, 232, 3790)],
    [(0, 300, 3878), (200, 300, 3875), (420, 300, 3865), (600, 300, 3838)],
    [(0, 380, 3902), (200, 380, 3900), (425, 380, 3890), (602, 378, 3860)],
    [(0, 455, 3925), (200, 455, 3922), (430, 456, 3910), (604, 460, 3884)],
    [(0, 542, 3934), (200, 541, 3931), (430, 538, 3918), (606, 540, 3893)],
    [(0, 700, 3892), (200, 700, 3888), (425, 702, 3868), (625, 722, 3800)],
    [(0, 885, 3862), (195, 885, 3858), (400, 885, 3838), (588, 888, 3782)],
    [(0, 1016, 3830), (185, 1015, 3826), (370, 1010, 3812), (530, 1003, 3788)],
]
# top: per station 1..n-2, rail / two inner points / centre
TOP = [
    [(600, 790, -545), (400, 812, -590), (200, 822, -618), (0, 818, -630)],
    [(640, 835, -430), (425, 862, -455), (212, 874, -468), (0, 870, -475)],
    [(680, 885, -215), (450, 912, -228), (225, 924, -236), (0, 922, -240)],
    [(705, 920, -10), (468, 944, -16), (234, 953, -20), (0, 953, -22)],
    [(725, 944, 190), (480, 965, 185), (240, 973, 180), (0, 973, 178)],
    [(745, 957, 405), (495, 979, 400), (248, 986, 395), (0, 987, 392)],
    [(752, 968, 690), (506, 975, 618), (253, 984, 575), (0, 986, 560)],
    [(668, 1135, 1010), (455, 1160, 925), (228, 1177, 890), (0, 1181, 880)],
    [(566, 1291, 1335), (392, 1315, 1258), (199, 1326, 1232), (0, 1329, 1222)],
    [(546, 1358, 1660), (380, 1380, 1650), (195, 1390, 1650), (0, 1393, 1650)],
    [(543, 1356, 2060), (376, 1378, 2050), (192, 1390, 2050), (0, 1393, 2050)],
    [(540, 1312, 2420), (372, 1344, 2400), (190, 1361, 2400), (0, 1366, 2400)],
    [(538, 1260, 2640), (372, 1307, 2600), (190, 1331, 2580), (0, 1339, 2572)],
    [(558, 1186, 2870), (384, 1234, 2885), (195, 1258, 2890), (0, 1266, 2893)],
    [(574, 1120, 3090), (396, 1160, 3120), (200, 1182, 3135), (0, 1189, 3140)],
    [(590, 1066, 3300), (404, 1078, 3385), (203, 1086, 3430), (0, 1089, 3445)],
    [(585, 1030, 3530), (395, 1032, 3600), (198, 1033, 3630), (0, 1033, 3640)],
]


def cage():
    return Cage(STA, ROWS, FRONT, REAR, TOP,
                crease_rows=[(1, 'F', 'R', 2.0), (5, 'F', 0, 1.2), (2, 'F', 0, .7), (8, 6, 14, .45), (2, 6, 12, .3), (5, 18, 'R', .5)],
                crease_cols=[(0, 7, 13, .35)], crease_vert=[('f', 1, 6, 1.0), ('r', 1, 5, 2.0), ('r', 5, 6, .8)],
                crease_sta=[(7, 0, 3, .9), (16, 0, 3, .55), (18, 0, 3, 1.3)])


# ---------------------------------------------------------------- details
import json, os
from kit import BLACK, DARK, GLOSS, Builder, Photo, bars, blade, brake, mesh_wheel, mirror, rgb, tyre
from surf import Mesh, box, cut, join, lathe, norm, pchip, rot, rounded, spline, sweep, wall

# outlines in photo pixels: S side, R rear quarter, F front quarter (see stratos_cams.json)
DLO = [(708, 299), (740, 270), (762, 250), (800, 222), (850, 190), (900, 164), (945, 150), (1000, 145.5), (1050, 146), (1100, 148.5), (1160, 155), (1220, 164.5), (1280, 177), (1340, 191.5), (1385, 206), (1406, 219), (1422, 239), (1400, 245), (1340, 253.5), (1280, 260), (1200, 267), (1100, 275), (1000, 281.5), (900, 288), (800, 294), (740, 298)]
DOOR = [(712, 285), (703, 302), (695, 326), (690, 360), (691, 429), (696, 500), (699, 531), (708, 536), (900, 533), (1040, 528.5), (1085, 524), (1112, 516), (1135, 500), (1155, 470), (1172, 430), (1184, 390), (1189, 350), (1185, 330), (1172, 300), (1158, 276), (1154, 262)]
SCREEN = [(297, 284), (420, 281), (560, 273), (700, 262), (900, 245), (760, 93), (530, 98), (420, 104), (322, 112), (302, 122)]
REARW = [(606, 93), (640, 111), (670, 130), (700, 149), (725, 165), (745, 172.5), (770, 175), (850, 173), (950, 168), (1062, 158), (1062, 60), (880, 79), (800, 80), (700, 84)]
HOOD = [(330, 270), (313, 281), (305, 297), (299, 310), (300, 330), (310, 342), (340, 363), (380, 393), (420, 428), (451, 463), (520, 480), (578, 488.5), (630, 484), (682, 474), (720, 463), (758, 456), (825, 453), (891, 454), (1200, 452), (1200, 230), (700, 240)]
BOOT = [(755, 172), (757, 181), (766, 189), (800, 201), (838, 211), (849, 220), (851, 251), (858, 270), (868, 290), (880, 315), (895, 336), (914, 351), (935, 355.5), (1062, 348.5), (1400, 325), (1400, 150), (1062, 164), (900, 172)]
LAMP = [(369, 461), (392, 455.5), (440, 466), (500, 479), (560, 491), (620, 502), (662, 510), (679, 520), (681, 528), (660, 541), (625, 551), (560, 549), (480, 541), (432, 530), (402, 506)]
TAIL = [(684, 251), (690, 245), (703, 242.5), (770, 245), (851, 251), (905, 254), (964, 258.5), (944, 274), (920, 279), (870, 283), (844, 292), (803, 303), (766, 303), (742, 291), (708, 270)]
KIDNEY = [(746, 505), (758, 499.5), (800, 497), (862, 496.5), (880, 506), (888.5, 530), (889, 600), (887, 685), (882, 704), (870, 722), (848, 727), (790, 729), (775, 722), (757, 692), (738, 652), (723, 603), (722, 574), (733, 538)]
INTAKE = [(543, 717), (577, 660), (722, 661.5), (738, 686), (767, 744), (700, 750), (620, 747.5), (572, 735)]
SLIT = [(425, 610), (435, 637), (436, 670), (430, 705), (424, 736), (411, 735), (414, 660)]


def shape(V, N):
    """Fine sculpting on the smooth body: hood ridges, fender flares, door hollow."""
    x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]; W = V.copy()
    s = lambda a, b, t: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1))
    hood = s(-720, -520, z) * (1 - s(300, 540, z)) * (N[:, 1] > .5)
    for x0, x1, h, w in ((70, 262, 9, 30), (300, 520, 12, 55)):
        r = x0 + (x1 - x0) * np.clip((z + 700) / 1200, 0, 1); d = x - r
        W[:, 1] += hood * h * np.where(d < 0, np.exp(-(d / (w * 3)) ** 2), np.exp(-(d / (w * .5)) ** 2))
    side = N[:, 0] * np.sign(V[:, 0]) > .5
    for zc, a in ((0, 9), (WB, 8)):   # rolled arch lips
        r = np.hypot(z - zc, y - 330); W[:, 0] += np.sign(V[:, 0]) * side * a * np.exp(-((r - 385) / 55) ** 2) * (y > 200)
    return W


def lookup(m, xy, axes, below=None):
    """Point of the surface nearest to the given pair of coordinates."""
    d = np.hypot(m.V[:, axes[0]] - xy[0], m.V[:, axes[1]] - xy[1]); return m.V[d.argmin()].copy()


def build(levels=2):
    B = Builder(cage().surface(levels, shape=shape)); base = B.shell.copy()
    sol = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'stratos_cams.json')))
    S, R, F = Photo(sol, 'S', -1), Photo(sol, 'R', -1), Photo(sol, 'F', 1); B.cam = {'S': S, 'R': R, 'F': F}
    side = B.zone((1, 0, 0), .25); ramp = lambda a, b, t: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1)); fs, ss = F.scale((300, 500, -780)), S.scale((900, 600, 1400))

    # sculpted steps: panel around the front intake, hollow between the rear fins
    fz = B.zone((0, 0, -1), .1, (-1, 960, 100, 900, -1000, -150))
    B.recess(B.region('F', rounded([(608, 594), (722, 590), (728, 630), (760, 730), (775, 752), (590, 757), (536, 726), (572, 657)], [2, 2, 8, 8, 4, 10, 8, 4])), fz, lambda V: 48 * ramp(548, 400, V[:, 1]) * ramp(205, 262, V[:, 1]), 40)
    hollow = rounded([(782, 377), (786, 357), (798, 338), (820, 325), (852, 318), (960, 322), (960, 474), (766, 474)], [2, 6, 8, 8, 6, 2, 2, 2])
    B.recess(B.region('R', hollow), B.zone((.2, 0, 1), .1, (560, 830, 250, 800, 3560, 4000)), lambda V: 26 * ramp(600, 790, V[:, 0]) * ramp(742, 640, V[:, 1]), 34)

    # wheel arches: painted lip, dark housing
    for name, zc, rx, top in (('f', 2, 389, 697), ('r', WB + 8, 387, 691)):
        a = np.linspace(-8, 188, 29); out = np.stack([zc + rx * np.cos(np.radians(a)), 330 + (top - 330) * np.sin(np.radians(a))], 1); f = B.region('side', np.concatenate([out, [(zc - rx, -200), (zc + rx, -200)]]))
        B.opening(f, B.zone(None, box=(480, 2000, -50, 900, zc - 520, zc + 520)), 420, size=50, paint_lip=16, direction=(-1, 0, 0))
        c = Mesh([(530, 178, zc - 395), (530, 720, zc - 395), (530, 720, zc + 395), (530, 178, zc + 395)], [(0, 1, 2), (0, 2, 3)]); c = c if c.N[0, 0] > 0 else c.flipped(); B.put('Trim', c, color=DARK)

    # side glass: black surround, glass, pillar
    dlo = rounded(np.array(DLO, float), [3] + [16] * 14 + [9, 7] + [14] * 9)
    a, _ = B.opening(B.region('S', dlo), B.zone((1, 0, 0), .12, (400, 2000, 850, 1400, 600, 2990)), 12, size=60, wall_color=GLOSS)
    glass, frame, _, ef = cut(a.inset(5), B.region('S', dlo, -6.5), size=60); B.put('Trim', frame, wall(frame, ef, 8), color=GLOSS)
    p, glass, ep, _ = cut(glass, B.region('S', [(1131, 292), (1146, 292), (1163, 135), (1151, 135)]), size=80); t = p.inset(-2); B.put('Trim', t, wall(t, ep, 6), color=GLOSS); B.put('Glass', glass.inset(3))

    # windscreen, rear window, black roof
    for view, poly, zone, r in (('F', SCREEN, (-1, 790, 930, 1400, 480, 1420), 5), ('R', REARW, (-1, 700, 1000, 1400, 2480, 3560), 6)):
        q = rounded(np.array(poly, float), r); a, _ = B.opening(B.region(view, q), B.zone((0, 1, 0), .12, zone), 14, size=70, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(6), B.region(view, q, -9 if view == 'F' else -7), size=70); B.put('Trim', frit, color=GLOSS); B.put('Glass', g)
    roof = B.groove(lambda m: np.maximum(np.abs(m.V[:, 0]) - 520, np.maximum(1150 - m.V[:, 2], m.V[:, 2] - 2760)), B.zone((0, 1, 0), .5, (-1, 700, 1180, 1450, 1150, 2760)), 6, 7, 90); B.put('Trim', roof, color=GLOSS)

    # grille
    kid = rounded(KIDNEY, 5); a, _ = B.opening(B.region('F', kid), fz, 74, size=30, wall_color=GLOSS, paint_lip=9); back = a.inset(72); B.put('Trim', back, color=DARK)
    B.put('Trim', bars(a.inset(26), 1, np.arange(282, 700, 41), [(-20, -5), (16, -7), (20, -1), (16, 4), (-20, 3)], step=130), color=(20, 20, 22))
    ring, _, er, _ = cut(a, lambda m, f=B.region('F', kid, -5): -f(m), size=30); r2 = ring.inset(8); B.put('Trim', r2, wall(r2, er, 40), color=GLOSS)

    # lower intakes and air slits
    q = rounded(INTAKE, 5); a, _ = B.opening(B.region('F', q), fz, 80, size=36, wall_color=(9, 9, 10)); B.put('Trim', a.inset(78), color=(9, 9, 10))
    q, _, eq, _ = cut(a.inset(26), B.region('F', [(618, 655), (630, 655), (672, 745), (655, 750)]), size=36); B.put('Trim', q, wall(q, eq, 50), color=GLOSS)
    a, _ = B.opening(B.region('F', rounded(SLIT, 3)), B.zone((.7, 0, -.7), -.1, (700, 960, 100, 700, -800, -300)), 60, size=26, wall_color=GLOSS); B.put('Trim', a.inset(58), color=DARK)

    # headlamp: dark bucket, two hooked light tubes, blades above, projector lenses
    lamp = rounded(LAMP, [2, 5, 8, 8, 8, 8, 6, 4, 4, 8, 8, 8, 8, 8, 8]); lz = B.zone((.5, .3, -.8), .0, (300, 960, 480, 900, -900, -100))
    a, _ = B.opening(B.region('F', lamp), lz, 46, size=30, wall_color=GLOSS); B.put('Trim', a.inset(44), color=(17, 18, 21))
    for hook in ([(456, 494), (474, 526), (522, 534), (546, 508)], [(562, 511), (577, 538), (628, 542), (654, 529)]):
        t, _, et, _ = cut(a.inset(18), B.line('F', spline(hook, 5), 7), size=18); B.put('HeadR', t, wall(t, et, 14))
    brow, _, eb, _ = cut(a.inset(14), B.line('F', spline([(402, 468), (440, 479), (540, 499), (650, 519)], 4), 3.4), size=26); B.put('IndicatorFR', brow, wall(brow, eb, 10))
    for u, v, r in ((500, 508, 12), (606, 525, 10)):
        l, _, el, _ = cut(a.inset(22), lambda m, u=u, v=v, r=r: np.linalg.norm(F(m.V) - [u, v], axis=1) - r, size=12); B.put('Metal', l, wall(l, el, 18), color=(96, 104, 120))

    # rear lamps (the boot line splits them) and corner reflectors
    rz = B.zone((.45, .1, 1), .0, (200, 960, 600, 1050, 3200, 4000)); tail = rounded(TAIL, [2, 4, 6, 8, 8, 8, 2, 6, 8, 8, 8, 10, 10, 10, 8])
    a, _ = B.opening(B.region('R', tail), rz, 34, size=28, wall_color=GLOSS); B.put('Trim', a.inset(32), color=(44, 8, 11))
    band, rest, ebd, _ = cut(a.inset(9), B.line('R', spline([(712, 251), (738, 262), (752, 285), (776, 293), (812, 289), (840, 274), (862, 267), (955, 261)], 5), 11), size=18)
    br, tl, _, _ = cut(band, B.region('R', [(864, 200), (1100, 200), (1100, 330), (864, 330)]), size=40); B.put('BrakeR', br); B.put('TailR', tl); B.put('Trim', wall(band, ebd, 18), color=(70, 8, 11))
    smoke, _, es, _ = cut(rest, B.region('R', rounded([(752, 249), (848, 254), (850, 262), (826, 276), (790, 283), (768, 277)], 3)), size=18); s2, ind, _, _ = cut(smoke, B.region('R', [(700, 240), (900, 240), (900, 258), (700, 256)]), size=20); B.put('Trim', s2, wall(smoke, es, 12), color=(52, 30, 30)); B.put('IndicatorRR', ind)
    rv, _, ev, _ = cut(rest, B.region('R', [(872, 275), (935, 271), (930, 276), (874, 280)]), size=16); B.put('ReverseR', rv, wall(rv, ev, 14))
    a, _ = B.opening(B.region('R', [(778.5, 383), (782, 381), (784, 388), (770, 472), (762.5, 472)]), B.zone((.6, 0, .8), -.2, (700, 960, 250, 760, 3500, 4000)), 8, size=24, wall_color=DARK); B.put('Trim', a.inset(3), color=(150, 12, 16))

    # black lower body: splitter, skirts, diffuser
    low = [(-1100, 197), (-850, 199), (-740, 207), (-600, 222), (-405, 230), (391, 210), (681, 222), (1250, 240), (1942, 254), (2263, 256), (2480, 240)]
    f = lambda m: m.V[:, 1] - np.interp(m.V[:, 2], [p[0] for p in low], [p[1] for p in low]); a, ea, b, eb = B.take(f, B.zone(None, box=(-1, 2000, 0, 420, -1200, 2700)), size=90)
    out = a.inset(np.where(a.V[:, 2] < -420, 14., -8.)); B.put('Trim', out, wall(out, ea, 24), wall(b, eb, 20), color=GLOSS)
    B.put('Trim', blade(B.on(214, [-560, -520, -470, -425, -392], 8), 50, 9), blade(B.on([165, 165, 170, 178, 184], [400, 600, 1400, 2250, 2470], [0, 12, 14, 14, 0]), 46, 14), color=GLOSS)
    dif = [(540, 487), (637, 483), (700, 476.5), (766, 473), (862, 473), (872, 455), (905, 437), (1062, 419), (1215, 396), (1300, 392), (1300, 720), (540, 720)]
    a, ea, b, eb = B.take(B.region('R', rounded(dif, 5)), B.zone((.2, 0, 1), -.7, (-1, 2000, 0, 480, 3200, 4100)), size=50)
    lipd = lambda V: 5 + 60 * ramp(640, 560, V[:, 0]) * ramp(3780, 3830, V[:, 2]) * ramp(452, 415, V[:, 1]); out = Mesh(a.V - a.N * lipd(a.V)[:, None], a.F); B.put('Trim', out, wall(b, eb, 14), color=GLOSS)
    B.put('Trim', blade(np.concatenate([B.on(290, [3268, 3400, 3520, 3630], [0, 8, 10, 10]), [(760, 294, 3742), (655, 298, 3812)]]), 44, 10), color=GLOSS)
    for x in (45, 135, 225): B.put('Trim', box((7, 130, 130), (x, 350, 3850), 2, rot('x', -14)), color=GLOSS)
    B.put('Trim', sweep([(0, 440, 3912), (200, 441, 3909), (430, 442, 3897), (570, 425, 3868)], [(-20, -5), (20, -5), (20, 5), (-20, 5)]), color=GLOSS)
    for x, y, z in ((386, 316, 3888), (268, 316, 3900)):
        tip = lathe([(150, 46), (6, 46), (0, 49), (0, 53), (6, 55), (150, 55)], 24).transform(rot('y', -90)); tip = tip.moved((0, 0, -tip.V[:, 2].max())); B.put('Metal', tip.moved((x, y, z)), color=(196, 198, 204)); d = lathe([(0, 1), (0, 47)], 20).transform(rot('y', -90)); d = d if d.N[:, 2].mean() > 0 else d.flipped(); B.put('Trim', d.moved((x, y, z - 70)), color=(4, 4, 4))

    # shut lines
    B.put('Body_door', B.groove(B.region('S', rounded(DOOR, [2, 3, 8, 8, 8, 6, 6, 6] + [14] * 10 + [2] * 3)), side, 6 * ss, 14, 90))
    B.put('Body_hood', B.groove(B.region('F', rounded(HOOD, 4)), B.zone((0, 1, -.15), .3, (-1, 900, 600, 1010, -900, 720)), 6 * fs, 14, 90))
    B.put('Body_trunk', B.groove(B.region('R', rounded(BOOT, 5)), B.zone((.1, .5, 1), .0, (-1, 800, 500, 1200, 3180, 4000)), 6 * R.scale((400, 900, 3800)), 14, 70))
    B.seam('S', [(1540, 399), (1601, 388), (1651, 372), (1673, 350)], 1.8, B.zone((1, 0, 0), .2, (600, 960, 560, 830, 3050, 3700)), size=50)
    B.seam('S', [(350, 367), (365, 376), (383, 392)], 1.8, B.zone((1, 0, 0), .1, (600, 960, 600, 830, -420, -100)), size=50)

    # fender vent, handle, lip spoiler, mirror, aerial
    vent = rounded([(633, 350), (640, 345), (677, 345), (621, 420), (612, 398), (618, 372)], 3); a, _ = B.opening(B.region('S', vent), side, 24, size=30, wall_color=GLOSS); B.put('Trim', a.inset(22), color=DARK)
    ring, _, er, _ = cut(a, lambda m, f=B.region('S', vent, -4): -f(m), size=30); B.put('Trim', ring, wall(ring, er, 18), color=GLOSS); bar, _, eb2, _ = cut(a, B.line('S', [(616, 392), (655, 366)], 6), size=26); B.put('Trim', bar, wall(bar, eb2, 18), color=GLOSS)
    hz, hy = 1858, 826; cup, dr, _, _ = cut(join(*B.parts['Body_door']), lambda m: (np.hypot((m.V[:, 2] - hz) / 112, (m.V[:, 1] - hy) / 38) - 1) * 38, size=34); k = np.clip(1 - np.hypot((cup.V[:, 2] - hz) / 112, (cup.V[:, 1] - hy) / 38), 0, 1); B.parts['Body_door'] = [dr, Mesh(cup.V - cup.N * (k ** .6 * 24)[:, None], cup.F)]
    xh = lookup(base, (hz, hy), (2, 1))[0]; B.put('Body_door', sweep(spline([(xh - 6, hy + 3, hz - 112), (xh + 10, hy + 4, hz - 66), (xh + 14, hy + 4, hz), (xh + 11, hy + 4, hz + 66), (xh - 6, hy + 3, hz + 112)], 3), rounded([(-15, -8), (15, -8), (15, 8), (-15, 8)], 5, 2), up=(1, 0, 0)))
    B.put('Trim', sweep(spline([(0, 1026, 3812), (185, 1024, 3808), (370, 1018, 3794), (530, 1008, 3772), (636, 996, 3738)], 3), [(-34, -10), (26, -8), (32, 14), (24, 16), (-34, -2)] if False else [(-30, -8), (28, -10), (33, 12), (26, 14), (-30, 0)], up=(0, 1, 0)), color=GLOSS)
    mb, mg = mirror((968, 1000, 925)); B.put('Trim', mb); B.put('Metal', mg)
    fin = sweep(spline([(0, 1352, 2380), (0, 1376, 2450), (0, 1402, 2530), (0, 1396, 2572)], 3), [(-26, -34), (26, -34), (5, 6), (-5, 6)]).keep(slice(None)); B.put('Trim', fin, color=GLOSS)
    for x, y, z in ((0, 724, -815),): d = lathe([(0, 41), (6, 40), (9, 34), (9, 1)], 28).transform(rot('y', 90)); d = d if d.N[:, 2].mean() < 0 else d.transform(np.diag([1., 1, -1])); B.put('Metal', d.transform(rot('x', 24)).moved((x, y + 6, z - 12)), color=(150, 156, 168))
    # plates, cabin
    from interior import Cabin, build as cabin, facing, quad, plate, rrect
    for name, at, M, k in (('PlateFront', (0, 462, -874), facing(4) @ rot('y', 180), .9), ('PlateRear', (0, 806, 3884), facing(8), 1.0)):
        M = rot('x', 4) @ rot('y', 180) if name == 'PlateFront' else rot('x', -8); n = M @ np.array([0, 0, 1.]); B.whole[name] = quad(300 * k, 150 * k, np.add(at, n * 1.5), M); B.whole['Trim_' + name] = plate(rrect(312 * k, 162 * k, 6, 2), 12, at, M, (22, 22, 24), 2)
    glassy = [(B.region('S', dlo, 4), B.zone((1, 0, 0), .0)), (B.region('F', rounded(np.array(SCREEN, float), 5), 3), B.zone((0, 1, 0), .1, (-1, 790, 930, 1400, 480, 1420))), (B.region('R', rounded(np.array(REARW, float), 6), 3), B.zone((0, 1, 0), .1, (-1, 700, 1000, 1400, 2480, 3560)))]
    c = Cabin(); parts, B.empties = cabin(c, base, glassy, header=(1300, 1240), doors=(720, 2010), end=2720); B.whole.update(parts); B.cabin = c
    under = Mesh([(-520, 172, -640), (520, 172, -640), (520, 172, 440), (780, 172, 440), (780, 180, 2420), (520, 190, 2420), (520, 215, 3700), (-520, 215, 3700), (-520, 190, 2420), (-780, 180, 2420), (-780, 172, 440), (-520, 172, 440)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); under = under if under.N[0, 1] < 0 else under.flipped(); B.whole['Trim_under'] = under.color(rgb(DARK))
    B.empties.update({'LightbarMount': ((0, 1394, 1700), (0, 1, 0)), 'ExhaustL': ((-327, 316, 3900), (0, 0, 1)), 'ExhaustR': ((327, 316, 3900), (0, 0, 1)), 'SpoilerMount': ((0, 1030, 3770), (0, 1, 0)), 'PushbarMount': ((0, 430, -865), (0, 0, -1))})
    B.wheels = wheels(); return B


def wheels():
    """One wheel per axle, modelled as the right-hand one: hub centre at the origin, outer face towards +x."""
    out = {}
    for n, r, w, rim in (('Wheel', TYRE_F, TW_F, 252), ('Rear', TYRE_R, TW_R, 264)):
        ty = tyre(r, w, rim); ri = mesh_wheel(rim, w * .9); d, c = brake(rim, angle=180 if n == 'Wheel' else 0); s = w / 2; out[n + 'Tire'], out[n + 'Rim'], out[n + 'Disc'], out[n + 'Caliper'] = [m.moved((s, 0, 0)) for m in (ty, ri, d, c)]
    return out


AXLES = {'F': ((1617) / 2, 338, 0), 'R': ((1605) / 2, 340, WB)}
