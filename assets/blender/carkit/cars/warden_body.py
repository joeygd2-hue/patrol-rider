"""Common body of the `warden` and `patrolman`: shape of the Dodge Charger (2015 to 2023). Numbers in mm, read from eight solved reference photos."""
import numpy as np
from cage import Cage

WB, LENGTH, WIDTH, HEIGHT = 3052, 5100, 1905, 1479
RED_SIGNALS = True   # rear turn signals are the red brake segments
ERROR = 2.4   # allowed error of the triangle reduction in mm
SLIM = {'Body_door': .8, 'Body': .95, 'Trim': 1.1, 'Interior': 1.4, 'SteeringWheel': 1.4}   # the door hollow needs a finer reduction, the cabin takes a coarser one

STA = [-600, -490, -330, 0, 240, 440, 690, 1000, 1420, 1860, 2300, 2620, 2840, 3052, 3300, 3560, 3830]
ROWS = [
    [(-600, 700, 205), (-330, 760, 205), (0, 780, 200), (440, 800, 195), (3052, 780, 215), (3560, 740, 260), (3830, 690, 280)],
    [(-600, 790, 212), (-490, 868, 212), (-330, 890, 205), (440, 890, 172), (1860, 892, 188), (2620, 898, 196), (3052, 895, 215), (3560, 880, 262), (3830, 790, 285)],
    [(-600, 815, 262), (-490, 890, 262), (-330, 908, 262), (440, 906, 250), (690, 906, 256), (1860, 907, 276), (2620, 914, 284), (3052, 915, 310), (3560, 898, 345), (3830, 815, 350)],
    [(-600, 832, 380), (-490, 900, 385), (-330, 920, 400), (0, 930, 420), (440, 926, 400), (690, 932, 420), (1860, 927, 430), (2620, 930, 440), (3052, 935, 455), (3560, 908, 470), (3830, 838, 470)],
    [(-600, 838, 510), (-490, 905, 515), (-330, 928, 530), (0, 942, 560), (690, 949, 562), (1860, 947, 565), (2620, 948, 570), (3052, 950, 580), (3560, 920, 590), (3830, 856, 590)],
    [(-600, 838, 600), (-490, 905, 610), (-330, 932, 640), (0, 950, 695), (690, 956, 691), (1860, 959, 690), (2620, 962, 700), (3052, 960, 710), (3560, 930, 700), (3830, 870, 690)],
    [(-600, 818, 680), (-490, 885, 690), (-330, 917, 730), (0, 938, 800), (690, 951, 812), (1860, 959, 805), (2620, 961, 810), (3052, 952, 820), (3560, 920, 790), (3830, 866, 780)],
    [(-600, 782, 778), (-490, 845, 785), (-330, 884, 830), (0, 905, 895), (440, 912, 910), (690, 916, 915), (1420, 940, 915), (1860, 950, 915), (2620, 945, 920), (2840, 940, 920), (3052, 930, 930), (3300, 916, 925), (3560, 890, 905), (3830, 815, 862)],
    [(-600, 745, 830), (-490, 785, 866), (-330, 822, 905), (0, 850, 955), (240, 856, 978), (440, 852, 991), (690, 860, 1003), (1000, 864, 1010), (1420, 862, 1020), (1860, 857, 1033), (2300, 845, 1055), (2620, 828, 1075), (2840, 812, 1088), (3052, 800, 1096), (3300, 788, 1094), (3560, 772, 1085), (3830, 725, 1055)],
]
FRONT = [
    [(0, 205, -760), (240, 205, -750), (470, 205, -700), (650, 205, -640)],
    [(0, 212, -925), (240, 212, -912), (470, 212, -850), (670, 212, -735)],
    [(0, 248, -925), (240, 248, -910), (480, 248, -852), (695, 252, -745)],
    [(0, 340, -885), (240, 340, -872), (480, 340, -822), (710, 350, -735)],
    [(0, 500, -905), (240, 500, -893), (480, 500, -840), (712, 505, -745)],
    [(0, 572, -922), (240, 570, -908), (478, 565, -850), (705, 575, -745)],
    [(0, 628, -905), (240, 626, -892), (470, 615, -835), (690, 645, -735)],
    [(0, 752, -893), (240, 750, -868), (460, 748, -800), (665, 765, -712)],
    [(0, 805, -835), (235, 802, -812), (450, 798, -745), (640, 812, -665)],
]
REAR = [
    [(0, 270, 3960), (230, 270, 3955), (450, 270, 3935), (610, 275, 3900)],
    [(0, 290, 4090), (235, 290, 4080), (460, 285, 4050), (670, 285, 3960)],
    [(0, 345, 4150), (240, 345, 4140), (470, 340, 4105), (690, 345, 4000)],
    [(0, 450, 4170), (240, 450, 4160), (475, 450, 4122), (705, 460, 4020)],
    [(0, 590, 4180), (240, 590, 4168), (480, 590, 4128), (715, 590, 4030)],
    [(0, 690, 4182), (240, 690, 4170), (480, 695, 4128), (720, 705, 4026)],
    [(0, 750, 4090), (240, 752, 4085), (480, 760, 4060), (700, 800, 3980)],
    [(0, 935, 4066), (235, 930, 4058), (460, 900, 4035), (665, 870, 3965)],
    [(0, 1095, 4070), (230, 1092, 4060), (440, 1086, 4035), (625, 1072, 3970)],
]
TOP = [
    [(690, 858, -560), (470, 840, -670), (240, 846, -730), (0, 849, -752)],
    [(735, 915, -350), (500, 938, -450), (250, 955, -510), (0, 960, -530)],
    [(788, 985, -10), (530, 1003, -60), (265, 1014, -90), (0, 1019, -100)],
    [(803, 1003, 230), (560, 1016, 180), (280, 1022, 150), (0, 1025, 140)],
    [(796, 1008, 440), (640, 1018, 400), (320, 1027, 350), (0, 1030, 330)],
    [(812, 1006, 660), (755, 1010, 580), (390, 1029, 485), (0, 1034, 465)],
    [(745, 1185, 975), (695, 1200, 965), (350, 1228, 842), (0, 1236, 800)],
    [(655, 1385, 1320), (607, 1388, 1272), (310, 1409, 1165), (0, 1417, 1125)],
    [(630, 1432, 1800), (525, 1458, 1790), (263, 1476, 1780), (0, 1481, 1775)],
    [(625, 1424, 2280), (525, 1450, 2290), (263, 1467, 2300), (0, 1472, 2300)],
    [(665, 1378, 2610), (595, 1409, 2607), (300, 1437, 2680), (0, 1445, 2700)],
    [(735, 1230, 2960), (628, 1276, 3020), (315, 1302, 3130), (0, 1310, 3155)],
    [(765, 1130, 3280), (655, 1138, 3428), (330, 1149, 3525), (0, 1153, 3560)],
    [(755, 1097, 3560), (640, 1108, 3640), (325, 1122, 3720), (0, 1127, 3750)],
    [(725, 1085, 3780), (585, 1096, 3870), (295, 1108, 3930), (0, 1112, 3950)],
]


def cage(front=FRONT, rear=REAR, rows={}, crease=()):
    """rows: {row: {z: (x, y)}} replaces single points of the side band (the bumpers of the two cars differ)."""
    R = [[(k[0], *rows.get(r, {}).get(k[0], k[1:])) for k in row] for r, row in enumerate(ROWS)]
    return Cage(STA, R, front, rear, TOP,
                crease_rows=[*crease, (7, 'F', 1, 1.5), (5, 'F', 1, .8), (8, 5, 13, 1.2), (5, 16, 'R', 3.0), (6, 16, 'R', 1.5), (8, 16, 'R', 1.6)],
                crease_cols=[(1, 6, 8, .6), (1, 11, 13, .6)], crease_sta=[(6, 1, 3, 1.4), (8, 1, 3, .8), (11, 1, 3, .6), (13, 1, 3, 1.0)])


def shape(V, N):
    """Curved side glass: the greenhouse bulges between the belt and the roof rail."""
    W = V.copy(); x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]; s = lambda a, b, t: np.clip((t - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((t - a) / (b - a), 0, 1))
    k = np.sin(np.pi * np.clip((y - 1040) / 380, 0, 1)) * s(.35, .7, np.abs(N[:, 0])) * s(800, 1200, z) * s(3000, 2700, z); W[:, 0] += np.sign(V[:, 0]) * 22 * k
    return W


# ---------------------------------------------------------------- details shared by both cars
import json, os
from interior import grid
from kit import BLACK, DARK, GLOSS, Builder, Photo, bars, blade, comb, honeycomb, mirror, rgb, strip
from photofit import cameras
from surf import Mesh, box, cut, facet, join, lathe, norm, refine, rot, rounded, sd_poly, spline, sweep, wall

CHROME, SILVER, LENS = (206, 208, 212), (176, 180, 186), (188, 194, 200)
ref = lambda P, r=6: rounded(np.array(P, float), r)
step = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
crop = lambda x0, y0, k: lambda L: [(x0 + x / k, y0 + y / k) for x, y in L]
# side outlines (z, y) in mm, triangulated from the photos
WINDOWS = [(735, 1003), (862, 1084), (951, 1150), (1099, 1250), (1266, 1349), (1404, 1381), (1613, 1399), (1930, 1409), (2221, 1401), (2392, 1380), (2562, 1343), (2728, 1292), (2815, 1262), (2849, 1232), (2854, 1187), (2842, 1083), (2532, 1060), (2113, 1044), (1859, 1032), (1628, 1021), (1265, 1008), (973, 1003), (850, 1002)]
GLASS = [[(945, 1096), (985, 1124), (1036, 1168), (1184, 1266), (1337, 1337), (1440, 1359), (1613, 1371), (1879, 1380), (1838, 1237), (1795, 1090), (1782, 1053), (1669, 1033), (1300, 1024), (1068, 1022), (1006, 1068)],
         [(1986, 1376), (2219, 1367), (2390, 1344), (2562, 1308), (2548, 1101), (2541, 1080), (2300, 1070), (1952, 1062), (1956, 1110), (1970, 1240)],
         [(2592, 1300), (2659, 1282), (2741, 1253), (2766, 1228), (2761, 1124), (2758, 1100), (2570, 1090), (2574, 1150)]]
DOORS = [(700, 262), (682, 348), (672, 436), (663, 522), (655, 607), (652, 691), (652, 775), (665, 856), (690, 935), (712, 985), (727, 1012), (856, 1094), (945, 1159), (1094, 1259), (1262, 1358), (1402, 1390), (1612, 1408), (1930, 1418), (2222, 1410), (2394, 1389), (2565, 1352), (2731, 1301), (2820, 1270), (2857, 1236), (2863, 1187), (2851, 1078), (2836, 1062), (2848, 1036), (2850, 1005), (2846, 959), (2840, 914), (2834, 869), (2828, 824), (2805, 740), (2760, 640), (2700, 480), (2690, 287), (2300, 281), (1848, 280), (1190, 268)]
GAP = [(1841, 240), (1841, 281), (1831, 359), (1822, 439), (1816, 518), (1812, 596), (1810, 674), (1810, 751), (1815, 827), (1824, 903), (1837, 976), (1857, 1033), (1868, 1062), (1897, 1221), (1942, 1409), (1950, 1440)]
SCOOP = [(2650, 1000), (2460, 988), (2130, 965), (1870, 948), (1670, 930), (1431, 906), (1195, 873), (956, 828), (860, 800), (822, 766), (822, 722), (854, 634), (908, 537), (979, 457), (1059, 408), (1157, 384), (1431, 381), (1824, 390), (2200, 400), (2650, 410)]
ARCH_F = [(432, 120), (425, 250), (424, 327), (418, 443), (388, 548), (320, 642), (233, 708), (127, 755), (32, 777), (-79, 784), (-171, 769), (-245, 738), (-300, 693), (-349, 609), (-409, 476), (-435, 351), (-446, 230), (-450, 120)]
ARCH_R = [(2632, 120), (2632, 298), (2634, 397), (2636, 489), (2653, 567), (2685, 629), (2735, 689), (2809, 740), (2905, 771), (2998, 785), (3089, 785), (3166, 773), (3254, 744), (3347, 682), (3409, 616), (3491, 503), (3530, 385), (3542, 298), (3548, 120)]
HOODLINE = [(0, -757), (120, -752), (240, -738), (360, -708), (450, -677), (540, -633), (620, -590), (680, -545), (735, -497), (752, -420), (769, -302), (788, -173), (798, -45), (804, 83), (802, 212), (790, 341), (777, 480), (770, 540)]   # (x, z) from above
b3, k1 = crop(340, 70, 2.4), crop(340, 60, 1.7)
t1, t2, l1, l2 = crop(0, 200, 2.6), crop(420, 60, 1.7), crop(190, 240, 5), crop(400, 270, 5.6)
# photo outlines: B front right (blue), T rear right (blue), S left side
SCREEN = [(360.8, 118), (384, 207), (403, 285.3), (435.8, 286.7), (506.7, 280.4), (590, 274), (673, 265), (757, 257.5), (840, 252), (740, 86), (660, 85.7), (623, 83.3), (573, 82.7), (526.7, 83.3), (473, 86.7), (406.7, 92.7)]
SCREEN_IN = [(368, 122), (390, 207), (409, 279), (440, 279.5), (506.7, 274), (590, 267), (673, 258.5), (757, 251), (840, 246), (740, 90), (660, 89.5), (623, 88), (573, 87.5), (526.7, 88), (473, 91.5), (410, 97)]
REARW = [(815, 107), (749, 148), (696.5, 195), (654, 234.7), (567, 227.6), (478.8, 216.5), (420, 211.8), (300, 200), (480, 83), (560, 82), (650, 84), (740, 93)]
BOOT = [(640, 245.3), (567, 263), (500, 272.7), (487.5, 275.4), (481, 280.7), (480.4, 289.6), (480.4, 305.7), (478.6, 323.6), (475, 343), (470.5, 362.9), (464.3, 380.7), (460.7, 393.2), (457, 403.9), (451.8, 412.9), (441, 423.6), (430.4, 429.8), (415, 432), (390, 431), (330, 424), (290, 418), (240, 410), (150, 396), (150, 190), (420, 205), (567, 215), (650, 225)]
BAND = [(150, 258), (190, 265), (230, 268.6), (270, 274), (330, 282), (370, 287), (430, 295.6), (480.4, 306.6), (525, 313.8), (560.7, 320.9), (587.5, 328), (607, 334.3), (617, 339.6), (625, 350.4), (632, 366.4), (636.6, 380.7), (637, 387.9), (632, 395.9), (621.4, 398.6), (578.6, 400), (542.9, 400), (500, 397), (460.7, 394), (441, 391.4), (428.6, 386), (417.9, 379), (408.9, 371), (400, 364.6), (390, 356), (380, 350.4), (366, 346.6), (340, 342.4), (290, 335.6), (250, 329), (190, 321), (150, 315)]
LOOP = [(150, 266), (190, 273), (250, 279), (310, 288), (370, 294), (430, 302), (478.6, 312), (525, 322.7), (560.7, 329), (596.4, 338.8), (607, 343.2), (614.3, 355.7), (620.5, 373.6), (622.9, 384.3), (618.8, 387.9), (605.4, 389), (560.7, 388.8), (525, 387.9), (489.3, 386), (464.3, 385.2), (444.6, 383.4), (433.9, 378.9), (421.4, 370), (409, 358.4), (400, 351), (390, 349), (376, 341), (360, 337), (310, 329), (250, 319.6), (190, 313), (150, 307)]
INNER = [(150, 274), (190, 280), (250, 287), (310, 294), (370, 301.6), (430, 310), (485.7, 323.6), (507, 327), (542.9, 332.5), (578.6, 340.5), (591, 345), (596.4, 350.4), (601.8, 362.9), (602.7, 373.6), (598, 376.8), (560.7, 377), (507, 375.7), (467.9, 372.7), (442.9, 369), (430.4, 361), (417.9, 350.4), (409, 342), (400, 336.5), (386, 330), (370, 324), (350, 321), (310, 316), (250, 309), (190, 301), (150, 295)]
MIDLINE = [(150, 300.5), (190, 306.5), (250, 314), (310, 322), (360, 329), (380, 334), (398, 343), (412, 353.5), (425, 365), (437, 373), (455, 378), (500, 381.5), (560, 383), (606, 383), (613, 380.5), (608, 362), (603, 351), (592, 342.5)]
REVERSE = [(407.7, 322.3), (430, 326), (478, 331.5), (507, 336.5), (560, 345.7), (584, 350.7), (586, 355.5), (540, 354), (480, 349.5), (440, 346.5), (425, 343.5), (415, 335)]
SIGNAL = [(434, 351), (470, 355), (530, 358), (588, 361), (589, 368), (560, 368.3), (520, 367), (470, 364.3), (450, 361.5), (440, 356.5)]
s4, s5 = crop(90, 280, 4), crop(1000, 260, 4)
WINGGAP = s4([(118, 312), (130, 325), (155, 345), (200, 395), (240, 447), (270, 490), (297, 517), (320, 545)])
BUMPGAP = [(630, 379.5), (637.6, 382.4), (655, 383.5), (714, 398), (802, 418.8), (820, 423)]
MARK_F = crop(60, 210, 2.5)([(179, 572), (194, 568), (186, 600), (173, 650), (164, 665), (154, 655), (160, 625), (170, 590)])
MARK_R = s5([(285, 652), (320, 648), (350, 680), (375, 730), (390, 785), (388, 798), (365, 808), (352, 770), (330, 710), (303, 668)])


def start(cg, levels=2):
    B = Builder(cg.surface(levels, shape=shape)); B.cam = cameras(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'warden_cams.json')); return B


def sides(B, trim=GLOSS, arches=None):
    """Wheel openings, dent in the doors, doors, windows, handles, mirrors, side markers. arches: own outlines, without the flat lip."""
    side = B.zone((1, 0, 0), .15)
    for poly, col, n, bx in ((MARK_F, (196, 78, 16), (.9, .1, -.3), (700, 1200, 350, 700, -560, -300)), (MARK_R, (150, 14, 16), (.9, .1, .3), (700, 1200, 400, 780, 3250, 3620))):
        a, e, b, eb = B.take(B.region('S', ref(poly, 1.2)), B.zone(n, .1, bx), 30); B.put('Trim', a.inset(-6.5), wall(a.inset(-6.5), e, 8), color=col)

    ledge = lambda z: np.interp(z, [430, 690, 1104, 1915, 2640], [252, 259, 267, 277, 287]); zs = np.linspace(425, 2660, 24); q = np.concatenate([np.stack([zs, ledge(zs)], 1), np.stack([zs, ledge(zs) + 80], 1)[::-1]])
    B.recess(B.region('side', q), side, lambda V: 10 * (1 - step((V[:, 1] - ledge(V[:, 2])) / 74)), size=30, fine=30)     # the skirt stands out under the doors
    for poly, zc in arches or ((ARCH_F, 0), (ARCH_R, 3085)):
        c = Mesh([(545, 240, zc - 440), (545, 780, zc - 440), (545, 780, zc + 430), (545, 240, zc + 430)], [(0, 1, 2), (0, 2, 3)]); c = c if c.N[0, 0] > 0 else c.flipped(); q = ref(poly, 25)
        if arches: B.put('Trim', c, color=DARK); B.opening(B.region('side', q), B.zone(None, box=(480, 2000, -50, 900, zc - 620, zc + 620)), 400, size=34, paint_lip=22, direction=(-1, 0, 0)); continue
        bx = (480, 2000, 215, 900, zc - 620, zc + 620); a, ea, _, _ = B.take(B.region('side', q, 31), B.zone((1, 0, 0), .15, bx), 34); lip = a.inset(-3.2); B.put('Body', wall(lip, ea, 5)); shell, B.shell = B.shell, lip     # flat flare round the opening
        B.opening(B.region('side', q), B.zone(None, box=(480, 2000, -50, 900, zc - 620, zc + 620)), 400, size=34, paint_lip=16, direction=(-1, 0, 0)); B.put('Body', B.shell); B.shell = shell; B.opening(B.region('side', q), B.zone(None, box=(480, 2000, -50, 900, zc - 620, zc + 620)), 400, size=45, direction=(-1, 0, 0))
        B.put('Trim', c, color=DARK)
    sc = ref(SCOOP, 20); st = lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1))
    def dent(V):
        d = -sd_poly(V[:, [2, 1]], sc); z = V[:, 2]; w = 42 + 62 * st((1250 - z) / 330); return 29 * st(d / w) * (1 - st((z - 1200) / 1300)) * st((V[:, 1] - 380) / 40)
    B.recess(B.region('side', sc), side, dent, size=26, fine=18)
    D = B.groove(B.region('side', ref(DOORS, 10)), B.zone((1, 0, 0), .05, (400, 2000, 200, 1470, 500, 2900)), 6, 14, 60); D = B.seam('side', GAP, 6, side, 14, 60, target=D); shell, B.shell = B.shell, D
    win = ref(WINDOWS, 10); gz = B.zone((1, 0, 0), .1, (400, 2000, 940, 1470, 600, 2950)); a, ea = B.opening(B.region('side', win), gz, 16, size=60, wall_color=GLOSS)
    ring, mid, er, _ = cut(a, lambda m, f=B.region('side', win, -13): -f(m), size=60); B.put('Trim', ring.inset(-3), wall(ring.inset(-3), er, 14), color=trim); mid = mid.inset(4)
    for k, poly in enumerate(GLASS):
        g, mid, _, em = cut(mid, B.region('side', ref(poly, 12 if k < 2 else 8)), size=50); B.put('Trim', wall(mid, em, 9), color=GLOSS); g = g.inset(6); clear, seal, _, _ = cut(g, B.region('side', ref(poly, 12), -9), size=50); B.put('Trim', seal, color=GLOSS); B.put('Glass', clear.inset(1))
    B.put('Trim', mid, color=GLOSS); B.win = win
    for (za, zb), y in (((1590, 1768), 868), ((2590, 2766), 940)):     # pull handles: painted bar over a hollow
        zc = (za + zb) / 2; f = lambda m, zc=zc, y=y: (np.hypot((m.V[:, 2] - zc) / 92, (m.V[:, 1] - y + 14) / 40) - 1) * 40
        cup, dr, _, _ = cut(B.shell, f, size=26, where=side); k = np.clip(-f(cup) / 40, 0, 1); q = Mesh(cup.V - cup.N * (k ** .55 * 26)[:, None], cup.F); B.shell = dr; B.put('Body_door', q)
        xh = B.on(y, [zc])[0][0]; L = spline([(xh - 8, y + 4, za - 4), (xh + 7, y + 5, za + 14), (xh + 13, y + 6, zc), (xh + 7, y + 7, zb - 14), (xh - 8, y + 7, zb + 4)], 4); B.put('Body_door', sweep(L, rounded([(-14, -13), (10, -15), (15, 0), (11, 15), (-14, 17)], 6, 2), up=(0, 1, 0)))
    B.put('Body_door', B.shell); B.shell = shell

def screens(B):
    """Windscreen with cowl strip and wipers, rear window; returns the fields the cabin lining needs."""
    out = [(B.region('side', B.win, 4), B.zone((1, 0, 0), .0, (300, 2000, 900, 1470, 600, 2950)))]
    for v, poly, inner, zone, n in (('B', SCREEN, SCREEN_IN, (-1, 870, 960, 1470, 420, 1500), (0, 1, 0)), ('T', REARW, None, (-1, 820, 1060, 1470, 2500, 3650), (0, 1, .2))):
        q = ref(poly, 5); z = B.zone(n, .1, zone); a, _ = B.opening(B.region(v, q), z, 12, size=60, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(5), B.region(v, ref(inner, 6)) if inner else B.region(v, q, -7), size=60); B.put('Trim', frit, color=GLOSS); B.put('Glass', g); out.append((B.region(v, q, 2), z))
    top = B.base
    for i, (x0, x1, z0, z1) in enumerate(((-600, 40, 575, 505), (-20, 590, 500, 590))):      # wipers rest in the cowl
        P = [lookup(top, x0 + (x1 - x0) * t, z0 + (z1 - z0) * t - 35 * np.sin(np.pi * t)) + (0, 9, 0) for t in np.linspace(0, 1, 8)]; B.whole['Trim_w%d' % i] = sweep(P, [(-7, -5), (7, -5), (3, 6), (-3, 6)], up=(0, 1, 0)).color(rgb(DARK))
    return out


def rear_lamps(B):
    """Full-width lamp: one red loop in a black band, reverse lamp and signal inside it."""
    z = B.zone((.35, 0, 1), .05, (-1, 930, 780, 1130, 3740, 4260)); a, _ = B.opening(B.region('T', ref(BAND, 4)), z, 26, size=26, wall_color=DARK); a = a.inset(3)
    bar, a, eb, _ = strip(a, B.cam['T'], [(481, 296), (480.4, 305.7), (478.6, 323.6), (475, 343), (470.5, 362.9), (464.3, 380.7), (459.5, 396)], 1.9, 22); B.put('Trim', bar.inset(14), color=(3, 3, 4))
    black = []
    loop, rest, el, er = cut(a, B.region('T', ref(LOOP, 3)), size=20); black.append(rest); red, core, ec, ek = cut(loop, lambda m, f=B.region('T', ref(INNER, 3)): -f(m), size=20)
    brk, tail, e1, e2 = cut(red, B.region('T', MIDLINE + [(560, 345), (500, 330), (430, 316), (300, 300), (150, 283)]), size=20)
    lo = lambda m: m.V[:, 1] - np.interp(B.cam['T'](m.V)[:, 0], [150, 430, 590, 640], [1000, 975, 975, 975])
    for m, e, n in ((brk, e1, 'BrakeR'), (tail, e2, 'TailR')): B.put(n, m.inset(-1.5))
    B.put('Trim', wall(red.inset(-1.5), ec, 5), color=GLOSS)
    rv, core, erv, ecr = cut(core, B.region('T', ref(REVERSE, 1.5)), size=16); B.put('Trim', wall(core, ecr, 12), color=(120, 124, 130)); lens, frame, _, _ = cut(rv.inset(9), B.region('T', ref(REVERSE, 1.5), -1.2), size=14); B.put('ReverseR', lens); B.put('Metal', frame, color=SILVER)
    sg, core, _, ecs = cut(core, B.region('T', ref(SIGNAL, 1.5)), size=16); B.put('Trim', wall(core, ecs, 7), color=GLOSS); B.put('IndicatorRR', sg.inset(6)); black.append(core); B.put('Trim', *black, color=GLOSS)


n1 = crop(575, 445, 5)
LAMP = n1([(60, 185), (95, 150), (150, 110), (200, 80), (250, 60), (320, 55), (400, 65), (600, 85), (800, 115), (1000, 135), (1180, 150), (1268, 158), (1275, 215), (1290, 300), (1310, 390), (1340, 488), (1200, 487), (1000, 478), (700, 455), (500, 432), (350, 405), (250, 378), (180, 335), (130, 290), (90, 240), (65, 205)])
LED = n1([(728, 288), (755, 252), (800, 235), (900, 238), (1060, 245), (1200, 258), (1206, 362), (1172, 362), (1165, 346), (1000, 334), (850, 322), (790, 310), (750, 300)])
LED_IN = n1([(760, 284), (797, 248), (850, 245), (900, 245), (1000, 250), (1183, 266), (1186, 340), (1000, 325), (850, 313), (797, 301)])
EYE = n1([(235, 202), (270, 178), (330, 188), (420, 212), (452, 235), (430, 256), (350, 243), (260, 226)])
PIPE = n1([(122, 207), (160, 270), (230, 318), (330, 350), (480, 375), (700, 399), (1000, 424), (1212, 438)])
CHIP = n1([(700, 350), (735, 330), (812, 333), (765, 372)])


def shaded(m):
    """Normals as if the piece leaned forward: recessed black parts do not mirror the sky."""
    m = m.copy(); m.N = norm(m.N * (1, .25, 1) - (0, .55, 0)); return m


def headlamp(B, patch):
    """Smoked housing with projector, light strip, corner reflector and the long chrome line."""
    B1 = B.cam['B']; q = patch.inset(12); f = lambda P, g=0.0, r=1.5: B.region('B', ref(P, r), g); W = []
    led, q, el, eq = cut(q, f(LED), size=14); W.append(wall(q, eq, 7)); rib, tube, er, et = cut(led.inset(3), f(LED_IN), size=12); B.put('HeadR', tube); B.put('Metal', wall(tube, et, 4), color=(70, 72, 76))
    B.put('Metal', rib.inset(4), color=(44, 46, 50))
    eye, q, ee, eq = cut(q, f(EYE), size=14); W.append(wall(q, eq, 6)); B.put('IndicatorFR', eye.inset(5))
    p, q, ep, _ = strip(q, B1, spline(PIPE, 3), 3.8, 14); B.put('Metal', p.inset(-3), wall(p.inset(-3), ep, 6), color=(96, 99, 104)); p, q, ep, _ = cut(q, f(CHIP), size=14); B.put('Metal', p.inset(-3), wall(p.inset(-3), ep, 6), color=(52, 54, 58))
    at = np.array([B1.at(*n1([(568, 240)])[0], 2, z) for z in (-700, -600)]); d = norm(at[1] - at[0]); j = np.argmin([np.linalg.norm(np.cross(v - at[0], d)) for v in patch.V]); o, nn = patch.V[j], norm(np.array([.35, .05, -1.])); M = rot('y', np.degrees(np.arctan2(-nn[2], nn[0])))
    hole, q, eh, eq = cut(q, lambda m: np.hypot(*(((m.V - o) @ np.stack([norm(np.cross((0, 1, 0), nn)), (0, 1, 0)], 1)).T)) - 40, size=12); W.append(wall(q, eq, 26, direction=-nn)); B.put('Trim', hole.inset(30), color=(12, 12, 14))
    ball = lathe([(-12, 11), (5, 10.5), (8, 8), (10, 4), (10.5, .5)], 14).transform(M).moved(o - nn * 26); ringm = lathe([(-14, 40), (6, 40), (9, 37), (2, 32), (9, 25), (8, 16), (4, 10.5), (-12, 10.5)], 20).transform(M).moved(o - nn * 26); B.put('Metal', ball, color=(112, 116, 122)); B.put('Metal', ringm, color=(34, 36, 40))
    B.put('Trim', *W, color=(12, 12, 14)); B.put('Trim', shaded(q), color=(9, 9, 11))     # the smoked lens keeps the sky off the housing


def bonnet(B, sculpt):
    """Bonnet panel, pressed into shape by sculpt(x, z) in mm (0 = the smooth cage, which is as high as the highest ridge)."""
    H = np.array(HOODLINE, float); poly = np.concatenate([[(-60, -757)], H, [(700, 640), (-60, 640)]]); front = H[:9]; m = B.groove(B.region('top', ref(poly, 30)), B.zone((0, 1, -.1), .3, (-1, 900, 780, 1080, -900, 760)), 5.5, 14, 70)
    fade = lambda x, z: step((790 - x) / 210) * step((z - np.interp(x, front[:, 0], front[:, 1])) / 120) * step((500 - z) / 170)
    m = refine(m, lambda q: np.zeros(len(q.V)), 17); d = lambda V: sculpt(np.abs(V[:, 0]), V[:, 2], fade); return m, d


def press(m, d):
    """Moves the surface in by d(V) mm; the outline keeps its normals."""
    k = d(m.V); q = Mesh(m.V - m.N * k[:, None], m.F); still = np.abs(k) < .05; q.N[still] = m.N[still]; q.N[q.V[:, 0] < .01, 0] = 0; q.N = norm(q.N); return q


def hollow(x, y, y0=452, k=50 / 235, edge=(425, 455, .822, .57)):
    """Depth of the number plate hollow: a plane leaning in towards the top, sloping sides. edge = (x, y, normal) of the side line."""
    a, b = k * (y - y0), 2 + 1.15 * np.maximum(0, (edge[0] - np.abs(x)) * edge[2] - (y - edge[1]) * edge[3]); return np.clip(-7 * np.log(np.exp(-a / 7) + np.exp(-b / 7)), 0, 60)


def valance(B, view, outline, c, r0=66, finish=lambda m: m):
    """Dark lower part of the rear bumper with an arch over the exhaust at c = (x, y)."""
    R = B.cam[view]; v = ref(outline, 3); a, ea, b, eb = B.take(B.region(view, v), B.zone((0, 0, 1), -.35, (-1, 860, 150, 480, 3840, 4300)), 26); B.put('Trim', wall(b, eb, 8), color=DARK)
    r = lambda V: np.hypot(V[:, 0] - c[0], np.maximum(V[:, 1] - c[1], 0)); a = refine(a, lambda m: np.maximum(r(m.V) - r0 - 39, 0), 14); a = press(a, lambda V: 7 * step(-sd_poly(R(V), v) / 2.4) + 34 * (1 - step((r(V) - r0 + 6) / 48)))
    hole, a, _, ea = cut(a, lambda m: np.where(m.V[:, 1] > c[1], np.hypot(m.V[:, 0] - c[0], m.V[:, 1] - c[1]), np.abs(m.V[:, 0] - c[0])) - r0, size=16); B.put('Trim', finish(a), color=(50, 51, 54)); B.put('Trim', wall(a, ea, 150, direction=(0, 0, -1)), color=(20, 20, 21))


def ducktail(B, path, top, low, reach=112, color=(24, 25, 27)):
    """Lip spoiler on the boot edge: path = edge of the deck (x, y, z), top / low = heights of its trailing edge."""
    P = np.asarray(path, float); t = norm(np.gradient(P, axis=0)); n = norm(np.stack([-t[:, 2], 0 * t[:, 0], t[:, 0]], 1)); n = np.where((n[:, 2:] < 0) & (n[:, :1] <= 0), -n, n); s = np.clip(np.linspace(len(P) - 1, 0, len(P)) / 5, .03, 1); rows = []
    for p, k, y1, y0, w in zip(P, n, top, low, s):
        r = reach * w; foot = lookup(B.base, p[0] - k[0] * r, p[2] - k[2] * r); a = lambda out, y: np.array([p[0] + k[0] * out, y, p[2] + k[2] * out]); on = lambda out, y: a(out, max(y, lookup(B.base, *a(out, 0)[[0, 2]])[1] + 2 + 5 * w))
        rows.append([foot + (0, -4, 0), foot + (0, 4, 0), on(-r * .62, foot[1] + (y1 - foot[1]) * .27), on(-r * .26, foot[1] + (y1 - foot[1]) * .68), on(4 * w, y1 - 1), on(9 * w, y1 - 3), a(10 * w, y1 - 7), a(3, y0 + 2), a(-3, y0 - 2), a(-30 * w, y0 - 8)])
    m = grid(np.array(rows), color, toward=(0, 1600, 3000), hard=50); B.put('Trim', m)


def shut_lines(B, bump=True):
    """Boot lid, gaps between bumpers and wings."""
    B.put('Body_trunk', B.groove(B.region('T', ref(BOOT, 4)), B.zone((.1, .6, 1), .0, (-1, 830, 700, 1190, 3300, 4300)), 2.6, 12, 60))
    B.seam('S', WINGGAP, 1.5, B.zone((1, .3, 0), .0, (640, 1100, 640, 920, -560, -200)), 10, 28)
    B.seam('T', BUMPGAP, 2.0, B.zone((1, .2, 0), .0, (640, 1100, 700, 900, 3200, 3920)), 10, 30)


def mirrors(B, foot=BLACK):
    """Flat-topped housing built from plan sections (x, z): upper cap, hard crease, upright band, lip, bowl under it; black frame, glass and bracket."""
    plan = np.array([(1070, 1045), (1085, 1018), (1082, 985), (1064, 950), (1032, 920), (985, 898), (935, 885), (890, 881), (864, 887), (853, 906), (852, 938), (860, 974)], float); mid = 966; back = lambda x: np.interp(x, [860, 1070], [974, 1045])
    rows = [(1141, .66, .22, 0, 0), (1138, .79, .42, 0, 0), (1130, .89, .64, 0, 0), (1116, .96, .84, 0, 0), (1096, 1, 1, 0, 0), (1094, 1, 1, 0, 0), (1072, .995, .99, 0, 0), (1052, .985, .975, 0, 8), (1050, 1.0, 1.01, 34, 12), (1044, 1.0, 1.01, 34, 12), (1034, .95, .93, 20, 6), (1024, .86, .76, 4, 0), (1014, .72, .5, 0, 0), (1011, .6, .3, 0, 0)]
    G = []
    for y, sx, sz, e, up in rows:
        k = step((905 - plan[:, 0]) / 50); x = mid + (plan[:, 0] - mid) * sx; G.append(np.stack([x - e * k, y + up * k, back(x) - (back(plan[:, 0]) - plan[:, 1]) * sz], 1))
    G = np.array(G); B.put('Body_mirror', grid(G, hard=24, toward=(964, 1090, -3000)))
    for r in (G[0], G[-1]): c = r.mean(0); q = Mesh(np.concatenate([[c], r]), [(0, i + 1, (i + 1) % len(r) + 1) for i in range(len(r))]); B.put('Body_mirror', q if q.N[0, 1] * (r[0, 1] - 1080) > 0 else q.flipped())
    loop = np.concatenate([G[:, 0], G[::-1, -1]]); c = np.array([964, 1077, back(964)]); ring = lambda k, z: c + (loop - c) * (k, k, 1) + (0, 0, z); B.put('Trim', grid(np.array([ring(1, 0), ring(.97, 5), ring(.90, 5), ring(.88, -5)])[:, list(range(len(loop))) + [0]], foot, hard=40, toward=(957, 1079, 5000)))
    g = ring(.88, -5); g = Mesh(np.concatenate([[c + (0, 0, -5)], g]), [(0, i + 1, (i + 1) % len(g) + 1) for i in range(len(g))]); B.put('Metal', g if g.N[0, 2] > 0 else g.flipped(), color=(120, 134, 150))
    B.put('Trim', sweep([(875, 1040, 962), (835, 1042, 955), (790, 1030, 945), (752, 1018, 935)], [(-44, -9), (40, -7), (44, 4), (-10, 12), (-44, 8)], scale=[.8, .95, 1, 1.05]), color=foot)
    sail = Mesh([(842, 1004, 760), (842, 1010, 1060), (805, 1088, 945)], [(0, 1, 2)]); sail = sail if sail.N[0, 0] > 0 else sail.flipped(); B.put('Trim', sail.moved((14, 0, 0)), color=GLOSS)


def details(B):
    """Fuel door on the left rear wing, roof aerial, parking sensors."""
    P = np.array(rounded([(3069, 1066), (3094, 1077), (3222, 1078), (3260, 1059), (3280, 1012), (3262, 959), (3221, 952), (3103, 954), (3077, 981)], 12, 2)); P = np.concatenate([np.linspace(a, b, max(2, int(np.hypot(*(b - a)) / 16)), endpoint=False) for a, b in zip(P, np.roll(P, -1, 0))]); L = np.array([pierce(B.base, z, y, (2, 1)) for z, y in P]) * (-1, 1, 1); B.whole['Trim_fuel'] = sweep(np.concatenate([L, L[:2]]), [(-1.8, -4), (1.8, -4), (1.8, 3), (-1.8, 3)], up=(-1, 0, 0)).color(rgb(DARK))
    from surf import hull
    y = lookup(B.base, 0, 2470)[1]; B.whole['Body_roof'] = facet(hull(np.array([(sx * w, y + h, z) for sx in (-1, 1) for w, h, z in ((30, -6, 2375), (34, -6, 2440), (30, -6, 2545), (17, 10, 2420), (12, 25, 2462), (5, 37, 2508), (5, 36, 2526), (13, 12, 2540))])), 40)
    for x, y in ((328, 645), (729, 643)):
        i = np.argmin(np.hypot(B.base.V[:, 0] - x, B.base.V[:, 1] - y) + 1e6 * (B.base.V[:, 2] < 3700)); p, n = B.base.V[i], B.base.N[i]; M = rot('y', np.degrees(np.arctan2(n[0], n[2])) - 90); r = lathe([(0, 11.5), (1.6, 11), (1.2, 9.5)], 16).transform(M).moved(p); B.put('Trim', r, color=(20, 20, 22))


def rear_plate(B, y, h=76):
    """Place of the rear plate: a plane resting on the two highest points of the bumper behind it."""
    V = B.shell.V; V = V[(np.abs(V[:, 0]) < 152) & (V[:, 2] > 3900)]; lo, hi = (V[np.abs(V[:, 1] - q) < 14][:, 2].max() for q in (y - h, y + h)); return (0, y, (lo + hi) / 2 - 2), -np.degrees(np.arctan2(lo - hi, 2 * h))


def furnish(B, base, glassy, front_plate, rear_plate, exhaust, **k):
    """Cabin, plates, underside and mount points. Plates: (centre, tilt in degrees)."""
    from interior import Cabin, build as cabin, plate, quad, rrect
    import muscle
    for name, (at, tilt), turn in (('PlateFront', front_plate, 180), ('PlateRear', rear_plate, 0)): M = rot('x', tilt) @ rot('y', turn); n = M @ np.array([0, 0, 1.]); B.whole[name] = quad(305, 152, np.add(at, n * 8), M); B.whole['Trim_' + name] = plate(rrect(316, 164, 6, 2), 14, np.add(at, n * 6.5), M, (22, 22, 24), 2)
    c = Cabin(**{**dict(kit=muscle, driver=-383, wheel_at=(868, 1130), wheel_tilt=24., wheel_r=189, dash_top=1000, dash_z0=640, dash_z1=905, dash_half=768, door_x=792, belt=1003, sill=330, seat_y=520, seat_z=1640, seat_w=550, seat_x=383, back=23., head=1240, floor=262, tunnel_w=244, console_y=588, lever_at=(-41, 600, 1204), rear_z=2560, cowl=(585, 700), accent=(34, 34, 36), seat_color=(33, 33, 36), seat_mid=(41, 41, 44), trim=(30, 30, 33), pillars=26, cluster=(330, 126), screen=(172, 126), bright=(150, 148, 146), upper=(43, 43, 45), lower=(27, 27, 29), line_from=1012), **k})
    parts, B.empties = cabin(c, base.keep(base.centers()[:, 2] < 3330), glassy, header=(1415, 1160), doors=(735, 2790), end=3060); B.whole.update(parts); B.cabin = c
    u = Mesh([(-600, 262, -790), (600, 262, -790), (560, 235, 455), (800, 215, 455), (800, 225, 2620), (560, 235, 2620), (600, 330, 4060), (-600, 330, 4060), (-560, 235, 2620), (-800, 225, 2620), (-800, 215, 455), (-560, 235, 455)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); u = u if u.N[0, 1] < 0 else u.flipped(); B.whole['Trim_under'] = u.color(rgb(DARK))
    x, y, z = exhaust; f = np.array(front_plate[0], float); B.empties.update({'LightbarMount': ((0, lookup(base, 0, 1830)[1], 1830), (0, 1, 0)), 'ExhaustL': ((-x, y, z), (0, 0, 1)), 'ExhaustR': ((x, y, z), (0, 0, 1)), 'SpoilerMount': (tuple(lookup(base, 0, 4030)), (0, 1, 0)), 'PushbarMount': (tuple(f), (0, 0, -1))})


def pierce(m, p, q, axes):
    """Outermost point of the body on the line through (p, q) of the plane `axes`; the nearest vertex where the line misses."""
    T = m.V[m.F][:, :, list(axes)]; k = 3 - sum(axes); a, e1, e2 = T[:, 0], T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]; d = np.array([p, q]) - a; det = e1[:, 0] * e2[:, 1] - e1[:, 1] * e2[:, 0]; det = np.where(np.abs(det) < 1e-9, 1e-9, det)
    u = (d[:, 0] * e2[:, 1] - d[:, 1] * e2[:, 0]) / det; v = (e1[:, 0] * d[:, 1] - e1[:, 1] * d[:, 0]) / det; ok = (u > -1e-3) & (v > -1e-3) & (u + v < 1.001); H = m.V[m.F][:, :, k]; r = np.zeros(3); r[list(axes)] = p, q
    r[k] = (H[:, 0] + u * (H[:, 1] - H[:, 0]) + v * (H[:, 2] - H[:, 0]))[ok].max() if ok.any() else m.V[np.argmin(((m.V[:, list(axes)] - (p, q)) ** 2).sum(1)), k]; return r


def lookup(m, x, z):
    """Highest point of the body at (x, z)."""
    r = pierce(m, abs(x), z, (0, 2)); r[0] = x; return r


AXLES = {'F': (803, 364, 0), 'R': (808, 364, WB)}
