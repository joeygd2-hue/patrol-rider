"""`sentinel`: shape of the Ford Crown Victoria (2003 to 2011). Numbers in mm, read from two solved reference photos."""
import numpy as np
from cage import Cage

WB, LENGTH, WIDTH, HEIGHT = 2912, 5385, 1989, 1481
RED_SIGNALS = True   # rear turn signals sit behind the red lens
TYRE, TW = 343, 235

STA = [-800, -680, -560, -380, 0, 250, 420, 660, 900, 1250, 1720, 2200, 2520, 2720, 2912, 3180, 3450, 3750, 4030]
ROWS = [
    [(-800, 760, 285), (-380, 800, 262), (0, 800, 235), (2912, 800, 240), (3180, 800, 290), (4030, 740, 330)],
    [(-800, 868, 312), (-680, 903, 305), (-560, 918, 298), (-380, 925, 290), (0, 925, 290), (420, 900, 300), (660, 893, 305), (1720, 897, 306), (2520, 895, 307), (2912, 920, 300), (3180, 925, 310), (3450, 915, 330), (3750, 890, 345), (4030, 840, 352)],
    [(-800, 888, 350), (-680, 918, 348), (-560, 932, 346), (-380, 935, 350), (0, 940, 380), (420, 920, 365), (660, 920, 368), (2520, 922, 372), (2912, 940, 385), (3180, 940, 378), (3750, 908, 398), (4030, 874, 402)],
    [(-800, 895, 440), (-680, 928, 440), (-560, 940, 440), (-380, 942, 440), (0, 948, 480), (420, 945, 445), (660, 952, 440), (1720, 960, 440), (2520, 956, 445), (2912, 952, 490), (3180, 952, 460), (3750, 925, 460), (4030, 894, 474)],
    [(-800, 903, 532), (-680, 935, 530), (-560, 945, 530), (-380, 945, 535), (0, 950, 585), (420, 955, 560), (660, 960, 560), (1720, 967, 565), (2520, 962, 570), (2912, 958, 600), (3180, 956, 575), (3750, 930, 570), (4030, 902, 570)],
    [(-800, 886, 604), (-680, 920, 602), (-560, 930, 600), (-380, 922, 597), (0, 944, 690), (420, 957, 680), (660, 961, 680), (1720, 968, 690), (2520, 962, 695), (2912, 955, 710), (3180, 956, 665), (3450, 948, 675), (3750, 923, 682), (4030, 893, 688)],
    [(-800, 800, 638, 40), (-680, 868, 642), (-560, 897, 645), (-380, 915, 650), (0, 935, 770), (420, 948, 780), (660, 955, 785), (1720, 962, 800), (2520, 956, 800), (2912, 945, 800), (3180, 942, 730), (3450, 930, 722), (3750, 905, 722), (4030, 830, 722)],
    [(-800, 775, 765, 75), (-680, 845, 768), (-560, 880, 772), (-380, 895, 795), (0, 915, 855), (420, 925, 880), (660, 932, 890), (1720, 940, 905), (2520, 930, 915), (2912, 918, 920), (3180, 905, 920), (3450, 885, 915), (3750, 850, 905), (4030, 785, 890)],
    [(-800, 755, 778, 90), (-680, 800, 800), (-560, 830, 815), (-380, 845, 838), (0, 860, 885), (420, 868, 925), (660, 870, 950), (1720, 888, 973), (2520, 870, 985), (2912, 835, 1000), (3180, 820, 1010), (3450, 815, 1005), (3750, 790, 995), (4030, 705, 985)],
]
FRONT = [
    [(0, 290, -880), (200, 290, -880), (400, 290, -865), (620, 288, -830)],
    [(0, 312, -995), (210, 312, -991), (420, 312, -973), (680, 312, -910)],
    [(0, 360, -1018), (210, 360, -1014), (422, 360, -996), (690, 356, -930)],
    [(0, 430, -1030), (210, 430, -1026), (424, 430, -1008), (698, 430, -942)],
    [(0, 530, -1046), (210, 530, -1041), (424, 530, -1021), (700, 530, -950)],
    [(0, 612, -1038), (208, 612, -1033), (420, 611, -1010), (690, 609, -935)],
    [(0, 634, -955), (195, 634, -950), (400, 635, -915), (620, 636, -842)],
    [(0, 765, -912), (195, 765, -906), (400, 765, -868), (600, 764, -800)],
    [(0, 832, -870), (190, 828, -865), (385, 808, -850), (585, 785, -785)],
]
REAR = [
    [(0, 340, 4180), (200, 340, 4180), (420, 340, 4175), (620, 336, 4140)],
    [(0, 356, 4290), (210, 356, 4286), (430, 356, 4268), (680, 355, 4196)],
    [(0, 406, 4318), (210, 406, 4314), (432, 406, 4296), (688, 405, 4222)],
    [(0, 480, 4334), (210, 480, 4330), (436, 480, 4318), (708, 474, 4248)],
    [(0, 570, 4346), (210, 570, 4342), (438, 570, 4326), (712, 570, 4254)],
    [(0, 688, 4322), (208, 688, 4317), (434, 688, 4300), (704, 688, 4224)],
    [(0, 714, 4188), (205, 714, 4184), (425, 714, 4168), (660, 716, 4108)],
    [(0, 890, 4196), (200, 890, 4191), (410, 890, 4166), (630, 890, 4092)],
    [(0, 1012, 4165), (190, 1010, 4160), (380, 1005, 4135), (560, 996, 4080)],
]
TOP = [
    [(640, 812, -690), (420, 838, -730), (210, 850, -745), (0, 853, -750)],
    [(660, 838, -575), (440, 864, -600), (220, 876, -610), (0, 879, -613)],
    [(690, 868, -390), (460, 893, -400), (230, 905, -405), (0, 908, -407)],
    [(720, 918, 0), (480, 940, 0), (240, 951, 0), (0, 954, 0)],
    [(735, 945, 250), (490, 966, 250), (245, 976, 250), (0, 979, 250)],
    [(742, 960, 415), (495, 980, 405), (248, 990, 398), (0, 993, 395)],
    [(800, 983, 655), (535, 1000, 575), (268, 1008, 528), (0, 1010, 512)],
    [(716, 1160, 900), (480, 1185, 822), (240, 1200, 782), (0, 1205, 770)],
    [(610, 1378, 1240), (415, 1417, 1195), (208, 1436, 1175), (0, 1442, 1170)],
    [(612, 1420, 1720), (415, 1458, 1720), (208, 1476, 1720), (0, 1481, 1720)],
    [(612, 1419, 2200), (415, 1457, 2200), (208, 1475, 2200), (0, 1480, 2200)],
    [(608, 1406, 2520), (412, 1442, 2520), (206, 1460, 2520), (0, 1465, 2520)],
    [(605, 1383, 2745), (410, 1416, 2768), (205, 1432, 2778), (0, 1437, 2782)],
    [(690, 1210, 2955), (462, 1235, 2995), (232, 1250, 3018), (0, 1254, 3026)],
    [(775, 1036, 3155), (520, 1048, 3240), (260, 1055, 3285), (0, 1057, 3300)],
    [(730, 1030, 3480), (485, 1040, 3520), (242, 1044, 3540), (0, 1045, 3545)],
    [(705, 1020, 3780), (470, 1030, 3810), (235, 1034, 3825), (0, 1035, 3830)],
]


def cage():
    return Cage(STA, ROWS, FRONT, REAR, TOP,
                crease_rows=[(1, 'F', 'R', 1.5), (5, 'F', 3, 1.3), (6, 'F', 3, 2.0), (5, 15, 'R', 1.3), (6, 15, 'R', 2.0), (8, 'F', 1, 1.2), (3, 5, 13, .8), (8, 6, 15, .5), (8, 17, 'R', .8)],
                crease_cols=[(0, 7, 14, .5)], crease_sta=[(7, 0, 3, 1.4), (15, 0, 3, 1.2), (9, 0, 3, .4), (13, 0, 3, .4)])


def shape(V, N):
    """Curved side glass: the greenhouse bulges between the belt and the roof rail."""
    W = V.copy(); x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]; s = lambda a, b, t: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1))
    k = np.sin(np.pi * np.clip((y - 985) / 420, 0, 1)) * s(.35, .7, np.abs(N[:, 0])) * s(820, 1200, z) * s(2820, 2600, z); W[:, 0] += np.sign(V[:, 0]) * 27 * k
    return W


# ---------------------------------------------------------------- details
import json, os
from kit import BLACK, DARK, GLOSS, Builder, Photo, bars, blade, brake, honeycomb, mirror, rgb, steel_wheel, strip, tyre
from surf import Mesh, box, cut, join, lathe, norm, rot, rounded, spline, sweep, wall

CHROME, SILVER, LENS = (206, 208, 212), (176, 180, 186), (188, 194, 200)
# side outlines (z, y) in mm, triangulated from both photos
WINDOWS = [(728, 958), (909, 1061), (1067, 1169), (1243, 1296), (1335, 1342), (1466, 1381), (1651, 1404), (1781, 1410), (1907, 1410), (2104, 1405), (2270, 1396), (2400, 1382), (2474, 1360), (2528, 1327), (2602, 1248), (2663, 1154), (2694, 1058), (2703, 1016), (2690, 994), (2650, 986), (2220, 981), (1750, 972), (1250, 966), (918, 958), (771, 953)]
GLASS_F = [(600, 900), (1672, 900), (1681, 992), (1700, 1138), (1727, 1285), (1768, 1396), (1780, 1500), (600, 1500)]
GLASS_R = [(1836, 900), (1844, 997), (1855, 1137), (1872, 1270), (1911, 1398), (1920, 1500), (3000, 1500), (3000, 900)]
DOORS = [(618, 308), (603, 400), (584, 470), (575, 560), (580, 690), (590, 816), (612, 900), (640, 955), (674, 990), (772, 1052), (963, 1173), (1144, 1299), (1276, 1386), (1365, 1416), (1508, 1438), (1670, 1447), (1874, 1449), (2112, 1445), (2446, 1424), (2512, 1398), (2582, 1330), (2656, 1238), (2712, 1145), (2745, 1052), (2768, 985), (2786, 938), (2767, 844), (2698, 751), (2575, 660), (2486, 552), (2456, 417), (2462, 308)]
GAP = [(1727, 300), (1721, 428), (1719, 534), (1720, 684), (1726, 803), (1731, 934), (1746, 990), (1766, 1138), (1789, 1285), (1826, 1396), (1846, 1460)]
ARCH_F = [(404, 200), (406, 338), (390, 420), (330, 535), (268, 610), (196, 687), (90, 735), (5, 750), (-78, 749), (-193, 722), (-305, 663), (-384, 592), (-443, 538), (-490, 440), (-507, 384), (-529, 335), (-560, 200)]
ARCH_R = [(2478, 200), (2488, 324), (2496, 395), (2526, 470), (2560, 556), (2600, 628), (2690, 684), (2800, 717), (2945, 726), (3048, 705), (3128, 685), (3166, 668), (3207, 628), (3246, 548), (3258, 465), (3262, 408), (3285, 369), (3340, 310), (3390, 200)]
f1 = lambda L: [(640 + x / 2.4, 300 + y / 2.4) for x, y in L]
r1 = lambda L: [(30 + x / 2, 300 + y / 2) for x, y in L]
# photo outlines: F front right, R rear right
SCREEN = [(442, 155), (491, 146), (563, 140), (634, 138), (688, 139), (723, 141), (750, 145), (908, 262), (830, 261), (741, 263), (670, 269), (600, 274), (510, 285), (476, 286), (466, 245), (455, 200)]
REARW = [(720, 162), (717, 225), (712, 285), (644, 283), (509, 281), (367, 284), (268, 291), (382, 171), (455, 161), (571, 155), (663, 158), (702, 160)]
HOOD = [(500, 287), (570, 303.5), (646, 321), (700, 336), (762, 358), (800, 353), (865, 342), (900, 337), (973, 327), (1036, 324), (1110, 327), (1190, 343), (1190, 240), (908, 262), (830, 261), (741, 264), (670, 270), (600, 275.5), (510, 286.5)]
BOOT = [(717, 288), (640, 294), (590, 304), (560, 312), (537, 319), (505, 340), (480, 375), (462, 416), (450, 433.5), (278, 431), (30, 425), (30, 240), (268, 292), (367, 285.5), (509, 282.5), (644, 284.5)]
LAMP = f1([(97, 181), (130, 176), (343, 183), (420, 176), (580, 170), (610, 185), (635, 235), (650, 290), (600, 296), (500, 303), (403, 313), (240, 308), (100, 297), (68, 290), (72, 245), (82, 205)])
SPLIT = f1([(330, 150), (343, 183), (366, 228), (394, 290), (406, 330)])
AMBER = f1([(98, 222), (116, 211), (225, 212), (238, 235), (238, 283), (225, 286), (100, 268)])
BEAM = f1([(372, 196), (430, 189), (572, 184), (600, 200), (620, 240), (632, 279), (598, 285), (500, 291), (416, 299), (398, 260)])
GRILLE = f1([(625, 152), (660, 130), (750, 110), (850, 95), (950, 87), (1050, 85), (1130, 90), (1165, 100), (1180, 125), (1192, 190), (1195, 240), (1175, 260), (1130, 275), (1000, 292), (850, 306), (760, 315), (715, 312), (690, 298), (670, 265), (645, 215), (630, 180)])
INTAKE = f1([(522, 558), (530, 540), (560, 528), (700, 519), (840, 507), (980, 498), (1100, 487), (1200, 474), (1300, 460), (1365, 443), (1382, 450), (1370, 475), (1340, 495), (1240, 516), (1000, 545), (720, 575), (600, 581), (545, 575), (525, 566)])
TAIL = r1([(1005, 40), (1040, 45), (1080, 70), (1110, 110), (1130, 160), (1143, 210), (1147, 221), (1000, 230), (869, 232), (880, 195), (900, 150), (930, 105), (960, 65), (985, 45)])
PANEL = r1([(-300, 112), (450, 112), (600, 111), (750, 112), (912, 116), (893, 150), (872, 193), (858, 233), (842, 267), (500, 262), (200, 255), (-300, 255)])
REVERSE = r1([(612, 125), (700, 122), (690, 160), (670, 205), (645, 235), (622, 246), (614, 244)])


def build(levels=2):
    B = Builder(cage().surface(levels, shape=shape)); base = B.shell.copy(); sol = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sentinel_cams.json')))
    F, R = Photo(sol, 'F', 1), Photo(sol, 'R', 1); B.cam = {'F': F, 'R': R}; side = B.zone((1, 0, 0), .15); fs, rs = F.scale((400, 700, -900)), R.scale((400, 800, 4200)); ref = lambda P, r=6: rounded(np.array(P, float), r)

    # wheel openings, dark housings
    for poly, zc in ((ARCH_F, -60), (ARCH_R, 2905)):
        B.opening(B.region('side', ref(poly, 25)), B.zone(None, box=(480, 2000, -50, 900, zc - 620, zc + 620)), 400, size=50, paint_lip=14, direction=(-1, 0, 0))
        c = Mesh([(545, 232, zc - 480), (545, 760, zc - 480), (545, 760, zc + 480), (545, 232, zc + 480)], [(0, 1, 2), (0, 2, 3)]); c = c if c.N[0, 0] > 0 else c.flipped(); B.put('Trim', c, color=DARK)

    # doors as one panel with the gap between them; windows are cut into the panel
    D = B.groove(B.region('side', ref(DOORS, 12)), B.zone((1, 0, 0), .05, (400, 2000, 250, 1470, 400, 2900)), 6, 14, 70); D = B.seam('side', GAP, 6, side, 14, 70, target=D); shell, B.shell = B.shell, D
    win = ref(WINDOWS, 14); gz = B.zone((1, 0, 0), .1, (400, 2000, 900, 1470, 600, 2800)); a, ea = B.opening(B.region('side', win), gz, 16, size=60, wall_color=GLOSS)
    ring, inner, er, ei = cut(a, lambda m, f=B.region('side', win, -10): -f(m), size=60); B.put('Metal', ring.inset(-3), color=CHROME); B.put('Metal', wall(ring.inset(-3), er, 14), color=CHROME)
    pane = B.region('side', ref(WINDOWS, 14), -10); g1, rest, _, _ = cut(inner, B.region('side', GLASS_F), size=60); g2, post, _, _ = cut(rest, B.region('side', GLASS_R), size=60); B.put('Body_door', post.inset(4))
    for g, poly in ((g1, GLASS_F), (g2, GLASS_R)):
        f = lambda m, q=B.region('side', poly): np.maximum(pane(m), q(m)) + 13; clear, seal, ec, _ = cut(g.inset(7), f, size=60); B.put('Trim', seal, color=GLOSS)
        if poly is GLASS_R: bar, clear, eb, _ = strip(clear, B.project('side'), [(2350, 960), (2355, 1138), (2359, 1285), (2361, 1420)], 26, 70); B.put('Trim', bar.inset(-2), wall(bar.inset(-2), eb, 8), color=GLOSS)
        B.put('Glass', clear.inset(2))
    # handles: black lever over a painted hollow
    for hz, hy in ((1590, 868), (2536, 877)):
        cup, dr, _, _ = cut(B.shell, lambda m: (np.hypot((m.V[:, 2] - hz) / 88, (m.V[:, 1] - hy + 22) / 44) - 1) * 44, size=30, where=side); k = np.clip(1 - np.hypot((cup.V[:, 2] - hz) / 88, (cup.V[:, 1] - hy + 22) / 44), 0, 1); B.shell = join(dr, Mesh(cup.V - cup.N * (k ** .6 * 26)[:, None], cup.F))
        xh = B.on(hy, [hz])[0][0]; L = spline([(xh - 4, hy + 2, hz - 94), (xh + 9, hy + 3, hz - 78), (xh + 15, hy + 3, hz), (xh + 9, hy + 3, hz + 78), (xh - 4, hy + 2, hz + 94)], 3); B.put('Trim', sweep(L, rounded([(-14, -19), (13, -16), (17, 0), (13, 17), (-14, 20)], 6, 2), up=(0, 1, 0)), color=(20, 20, 22))
    B.put('Body_door', B.shell); B.shell = shell

    # windscreen and rear window with their black borders
    glassy = [(B.region('side', win, 4), B.zone((1, 0, 0), .0, (300, 2000, 900, 1470, 600, 2800)))]
    for v, poly, zone in (('F', SCREEN, (-1, 860, 955, 1450, 440, 1300)), ('R', REARW, (-1, 820, 1000, 1440, 2700, 3400))):
        q = ref(poly); z = B.zone((0, 1, 0), .1, zone); a, _ = B.opening(B.region(v, q), z, 12, size=70, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(5), B.region(v, q, -12 if v == 'F' else -9), size=70); B.put('Trim', frit, color=GLOSS); B.put('Glass', g); glassy.append((B.region(v, q, 3), z))
    for i, (x, l) in enumerate(((60, 560), (640, 600))):   # wipers rest on the lower edge
        p = lambda t: lookup(base, x - l * .9 * t, 640 - 60 * t if i else 565 + 30 * t); B.whole['Trim_w%d' % i] = sweep([p(t) + (0, 14, 0) for t in np.linspace(0, 1, 7)], [(-7, -4), (7, -4), (3, 7), (-3, 7)], up=(0, 1, 0)).color(rgb(DARK))
    # roof side gutters
    B.seam('side', [(1300, 1420), (1365, 1437), (1508, 1459), (1670, 1467), (1874, 1469), (2112, 1465), (2446, 1444), (2560, 1420), (2700, 1392)], 4, B.zone((1, 1, 0), .2, (450, 700, 1370, 1475, 1250, 2760)), 6, 60) if False else None

    # grille: raised surround, honeycomb
    fz = B.zone((0, 0, -1), .1, (-1, 1000, 280, 900, -1100, -480)); gr = ref(GRILLE, 5); a, _ = B.opening(B.region('F', gr), fz, 60, size=30, wall_color=GLOSS); ring, mid, er, _ = cut(a, lambda m, f=B.region('F', gr, -5.5): -f(m), size=30); q = ring.inset(-7); B.put('Trim', q, wall(q, er, 40), color=(30, 30, 32)); B.put('Trim', honeycomb(mid.inset(12), 46, 9, 24, 18)); B.put('Trim', mid.inset(52), color=(6, 6, 7))

    # headlamp and marker lamp under one opening
    lamp = ref(LAMP, 4); lz = B.zone((.5, .2, -.8), -.1, (330, 1000, 590, 830, -980, -430)); a, _ = B.opening(B.region('F', lamp), lz, 34, size=30, wall_color=GLOSS); core, rim, _, _ = cut(a.inset(4), B.region('F', lamp, -2.2), size=30); B.put('Trim', rim, color=GLOSS)
    P = np.array(SPLIT); left = B.region('F', np.concatenate([P, [(500, 460), (500, 330)]])); mark, head, _, _ = cut(core, left, size=30); bar, mark, _, _ = strip(mark, F, SPLIT, 5, 30); B.put('Trim', bar, color=GLOSS); bar, head, _, _ = strip(head, F, SPLIT, 5, 30); B.put('Trim', bar, color=GLOSS)
    am, clear, ea2, _ = cut(mark.inset(5), B.region('F', ref(AMBER, 3)), size=24); B.put('IndicatorFR', am.inset(-3), wall(am.inset(-3), ea2, 12)); ribs = np.floor(F(clear.centers())[:, 0] / 3.2) % 2; col = np.where(ribs[:, None] > 0, rgb(LENS), rgb((150, 156, 163))); B.put('Metal', facets(clear, col))
    beam, refl, ebm, _ = cut(head.inset(5), B.region('F', ref(BEAM, 5)), size=24); lineA, beam2, _, _ = strip(beam, F, f1([(500, 160), (512, 240), (520, 320)]), 2.2, 24); B.put('HeadR', beam2); B.put('Metal', refl, lineA.inset(3), color=(150, 156, 164))

    # bumper: lower intake with ribs, two rubbing-strip grooves, seam to the body
    q = ref(INTAKE, 4); a, _ = B.opening(B.region('F', q), fz, 70, size=36, wall_color=DARK); B.put('Trim', a.inset(66), color=(6, 6, 7))
    for x in (0, 150, 300, 445, 575): c, _, ec, _ = cut(a.inset(14), lambda m, x=x: np.abs(m.V[:, 0] - x - 12 * np.sin((m.V[:, 1] - 340) / 60)) - 7, size=36); B.put('Trim', c, wall(c, ec, 46), color=(24, 24, 26))
    for pts in ([(72, 354), (150, 361), (300, 375), (400, 380), (500, 379), (600, 373), (690, 368)], [(110, 407), (200, 427), (300, 437), (400, 442), (500, 440), (600, 436), (700, 427), (800, 419), (900, 409), (1000, 397), (1100, 385), (1200, 372), (1300, 359), (1400, 345)]):
        B.seam('F', spline(f1(pts), 3), 3.4, fz, 6, 50, paint=True)
    bz = B.zone((0, .1, 1), .05, (-1, 1000, 330, 740, 3300, 4400))
    for pts in ([(0, 306), (100, 312), (200, 317), (400, 320), (600, 320), (800, 319), (1000, 316), (1150, 306), (1300, 290), (1443, 274)], [(25, 352), (100, 358), (200, 363), (400, 372), (600, 374), (800, 373), (1000, 367), (1200, 351), (1300, 339), (1424, 320)]):
        B.seam('R', spline(r1(pts), 3), 4, B.zone((.7, .1, .7), -.1, (-1, 1000, 330, 740, 3270, 4400)), 6, 50, paint=True)
    B.seam('F', [(641, 440), (655, 440.3), (667, 440), (668.5, 421)], 1.4, B.zone((1, 0, 0), .0, (700, 1000, 560, 690, -560, -370)), 10, 24)
    B.seam('R', [(773.5, 414.5), (740, 417), (700, 420), (650, 425), (604, 428)], 1.5, B.zone((1, 0, 0), .0, (700, 1000, 640, 720, 3140, 4060)), 10, 40)

    # tail lamps, black panel, reverse lamps, plate
    tl = ref(TAIL, 5); tz = B.zone((.6, .2, .8), -.1, (330, 1000, 700, 1010, 3850, 4300)); a, _ = B.opening(B.region('R', tl), tz, 30, size=28, wall_color=DARK); red, rim, _, _ = cut(a.inset(2), B.region('R', tl, -1.6), size=28); B.put('Trim', rim, color=(40, 6, 8))
    cut3 = lambda m: m.V[:, 1] - 815; low, up, _, _ = cut(red, cut3, size=28); ln, up, _, _ = cut(up, lambda m: np.abs(m.V[:, 1] - 818) - 3, size=28); B.put('Trim', ln.inset(2), color=(60, 6, 9)); B.put('TailR', up)
    sig, brk, _, _ = cut(low, lambda m: m.V[:, 0] - 715, size=28); B.put('BrakeR', sig if len(sig.F) > len(brk.F) else sig); out, ln2, _, _ = cut(brk, lambda m: -(m.V[:, 0] - 721), size=28); B.put('IndicatorRR', out); B.put('Trim', ln2.inset(2), color=(60, 6, 9))
    pz = B.zone((0, 0, 1), .1, (-1, 700, 690, 930, 3950, 4300)); a, _ = B.opening(B.region('R', ref(PANEL, 3)), pz, 14, size=36, wall_color=GLOSS); rv, rest, erv, _ = cut(a.inset(12), B.region('R', ref(REVERSE, 3)), size=24); B.put('ReverseR', rv.inset(-6), wall(rv.inset(-6), erv, 10)); chrome, blk, est, _ = cut(rest, lambda m: m.V[:, 1] - 712, size=36); B.put('Metal', chrome.inset(-9), wall(chrome.inset(-9), est, 12), color=CHROME); B.put('Trim', blk, color=GLOSS)
    st = blade(np.array([(545, 712, 4150), (640, 713, 4122), (740, 714, 4075), (830, 716, 4005), (882, 718, 3925)]) + (4, 0, 6), 16, 26, taper=False); B.put('Metal', st, color=CHROME)

    # shut lines
    B.put('Body_hood', B.groove(B.region('F', ref(HOOD, 4)), B.zone((0, 1, -.15), .3, (-1, 900, 700, 1030, -900, 760)), 5.5 * fs, 14, 90))
    B.put('Body_trunk', B.groove(B.region('R', ref(BOOT, 4)), B.zone((.1, .6, 1), .0, (-1, 830, 660, 1100, 3100, 4300)), 5.5 * rs, 12, 70))

    # black rocker under the doors, exhausts, mirror, spotlight, aerials
    f = lambda m: m.V[:, 1] - 304; a, e1, b, e2 = B.take(f, B.zone(None, box=(-1, 2000, 0, 420, 380, 2500)), size=90); B.put('Trim', a.inset(10), wall(b, e2, 12), color=BLACK)
    M = rot('y', -90); tip = lathe([(260, 30), (6, 30), (0, 32), (0, 36), (260, 36)], 18).transform(M); hole = lathe([(0, 31), (0, .5)], 18).transform(M); hole = hole if hole.N[:, 2].mean() > 0 else hole.flipped(); z = tip.V[:, 2].max()
    B.put('Metal', tip.moved((560, 348, 4262 - z)), color=(150, 150, 154)); B.put('Trim', hole.moved((560, 348, 4202 - hole.V[:, 2].max())), color=(4, 4, 4))
    mh, mf, mg = mirror((982, 1066, 905), (212, 128, 128), (22, 22, 24), ((-128, -56, -6), (-30, -44, 0)), paint=True); B.put('Body', mh); B.put('Trim', mf); B.put('Metal', mg)
    sail = Mesh([(838, 965, 740), (838, 965, 900), (800, 1045, 890)], [(0, 1, 2)]); sail = sail if sail.N[0, 0] > 0 else sail.flipped(); B.put('Trim', sail.moved((24, 0, 0)), color=GLOSS)
    sp = lathe([(-78, 40), (-70, 62), (-40, 78), (0, 84), (30, 84), (36, 80), (36, 74)], 26).transform(rot('y', 90)); sp = sp if (sp.N * sp.V).sum() > 0 else sp.flipped(); ln = lathe([(28, 75), (34, 40), (36, .5)], 26).transform(rot('y', 90)); ln = ln if ln.N[:, 2].mean() < 0 else ln.flipped(); at = np.array([-905, 1150, 712]); B.whole['Metal_spot'] = join(sp.color(rgb((38, 38, 41))), ln.color(rgb((214, 218, 224)))).moved(at); B.whole['Trim_spot'] = sweep([at + (20, -60, 30), at + (52, -110, 70), at + (82, -134, 96)], [(-9, -9), (9, -9), (9, 9), (-9, 9)]).color(rgb(DARK))
    for i, (x, z, h) in enumerate(((0, 3420, 420), (-330, 3560, 150), (330, 3560, 95))): B.whole['Trim_a%d' % i] = join(lathe([(0, 24), (14, 22), (22, 9), (22, 1)], 12).transform(rot('z', 90)), box((5, h, 5), (0, h / 2, 0), 1)).moved((x, lookup(base, x, z)[1] - 2, z)).color(rgb(DARK))

    # plates, cabin, underside
    from interior import Cabin, build as cabin, facing, plate, quad, rrect
    for name, at, M in (('PlateFront', (0, 470, -1048), rot('x', 2) @ rot('y', 180)), ('PlateRear', (0, 797, 4190), rot('x', -3))): n = M @ np.array([0, 0, 1.]); B.whole[name] = quad(305, 152, np.add(at, n * 8), M); B.whole['Trim_' + name] = plate(rrect(316, 164, 6, 2), 14, np.add(at, n * 6.5), M, (22, 22, 24), 2)
    c = Cabin(driver=-385, wheel_at=(846, 1130), wheel_tilt=26., wheel_r=190, dash_top=968, dash_z0=640, dash_z1=985, dash_half=800, door_x=842, belt=948, sill=330, seat_y=520, seat_z=1640, seat_w=560, seat_x=385, back=22., head=1235, floor=270, tunnel_w=300, console_y=560, rear_z=2560, cowl=(560, 700), accent=(40, 40, 43), seat_color=(46, 47, 51), seat_mid=(62, 64, 69), trim=(34, 34, 37), lever='column', style='classic', pillars=26, cluster=(330, 125), screen=(250, 156), layout='police', wheel_style='classic', bright=(58, 59, 63), bolster=.55, upper=(40, 41, 45), lower=(33, 34, 37), partition=2010)
    parts, B.empties = cabin(c, base, glassy, header=(1398, 1235), doors=(740, 2650), end=2900); B.whole.update(parts); B.cabin = c
    under = Mesh([(-560, 300, -830), (560, 300, -830), (560, 235, 420), (800, 238, 420), (800, 238, 2480), (560, 235, 2480), (560, 345, 4180), (-560, 345, 4180), (-560, 235, 2480), (-800, 238, 2480), (-800, 238, 420), (-560, 235, 420)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); under = under if under.N[0, 1] < 0 else under.flipped(); B.whole['Trim_under'] = under.color(rgb(DARK))
    B.empties.update({'LightbarMount': ((0, 1482, 1900), (0, 1, 0)), 'ExhaustL': ((-560, 318, 4270), (0, 0, 1)), 'ExhaustR': ((560, 318, 4270), (0, 0, 1)), 'SpoilerMount': ((0, 1036, 4120), (0, 1, 0)), 'PushbarMount': ((0, 470, -1046), (0, 0, -1))})
    B.wheels = wheels(); return B


def lookup(m, x, z):
    """Highest point of the body at (x, z)."""
    d = np.hypot(m.V[:, 0] - abs(x), m.V[:, 2] - z) + 1e6 * (m.N[:, 1] < .2); j = np.argsort(d)[:4]; w = 1 / (d[j] + 1); return np.array([x, (m.V[j, 1] * w).sum() / w.sum(), z])


def facets(m, col):
    """One flat colour per triangle."""
    n = len(m.F); return Mesh(m.V[m.F].reshape(-1, 3), np.arange(3 * n).reshape(-1, 3), m.N[m.F].reshape(-1, 3), np.repeat(col, 3, 0))


def wheels():
    ty = tyre(TYRE, TW, 216); ri, cap = steel_wheel(216, TW * .9); d, c = brake(216, color=(62, 62, 66), inset=88); s = TW / 2; m = lambda x: x.moved((s, 0, 0)); return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}


AXLES = {'F': (1610 / 2 - 6, 343, 0), 'R': (1666 / 2 - 22, 343, WB)}
