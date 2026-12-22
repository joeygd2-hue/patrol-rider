"""`stingray`: shape of the Chevrolet Corvette C8 Stingray coupe (from 2020). Numbers in mm; the cage is fitted to lines traced in seven
solved reference photos (`python photofit.py`, `python linefit.py`, `python cagefit.py stingray`)."""
import json, os
import numpy as np
from scipy.interpolate import LinearNDInterpolator
from cage import Cage
from interior import Cabin, build as interior, grid, plate
import manta
from kit import DARK, GLOSS, Builder, blade, brake, comb, rgb, rim_barrel, strip, tyre
from mustero import plates, px, soft
from photofit import cameras
from surf import Mesh, box, cut, join, lathe, norm, refine, rot, rounded, sd_poly, spline, split_normals, sweep, wall, weld
from warden_body import lookup, press

WB, LENGTH, WIDTH, HEIGHT = 2723, 4630, 1933, 1235

STA = [-640, -500, -350, -180, 0, 200, 420, 620, 860, 1130, 1420, 1710, 1960, 2200, 2440, 2723, 2960, 3130, 3290]
# rows from the bottom to the belt: underside, sill ridge / bumper lip, lower flank, body crease, hollow of the door, flank, shoulder, belt and haunch
ROWS = [
    [(-640, 885, 130), (-350, 893, 122), (0, 895, 135), (420, 892, 162), (860, 905, 170), (1420, 905, 180), (1960, 890, 185), (2440, 880, 175), (2960, 872, 205), (3290, 820, 215, 40)],
    [(-640, 893, 182), (-500, 905, 178), (-350, 904, 160), (0, 915, 175), (420, 900, 182), (620, 912, 194), (860, 920, 208), (1130, 915, 222), (1420, 905, 234), (1710, 898, 235), (1960, 896, 232), (2200, 896, 228), (2723, 905, 230), (2960, 893, 240), (3290, 840, 300, 40)],
    [(-640, 893, 245), (-500, 914, 250), (-350, 920, 250), (0, 930, 260), (420, 900, 262), (620, 880, 226), (860, 868, 222), (1130, 865, 230), (1420, 866, 238), (1710, 880, 262), (1960, 902, 364), (2200, 918, 418), (2723, 930, 330), (2960, 915, 335), (3130, 890, 350), (3290, 848, 400, 30)],
    [(-640, 893, 330), (-500, 915, 330), (-350, 930, 330), (0, 940, 335), (420, 915, 338), (620, 899, 318), (860, 890, 309), (1130, 889, 328), (1420, 894, 360), (1710, 902, 391), (1960, 912, 414), (2200, 933, 437), (2440, 944, 445), (2723, 948, 455), (2960, 935, 455), (3130, 893, 460), (3290, 845, 488, 15)],
    [(-640, 893, 420), (-500, 915, 420), (-350, 938, 430), (0, 945, 450), (200, 940, 470), (420, 915, 520), (620, 885, 530), (860, 860, 530), (1130, 846, 530), (1420, 840, 530), (1710, 845, 537), (1960, 895, 548), (2200, 925, 560), (2440, 950, 570), (2723, 957, 585), (2960, 940, 580), (3130, 895, 570), (3290, 850, 585)],
    [(-640, 897, 510), (-500, 918, 545), (-350, 938, 580), (-180, 945, 612), (0, 945, 650), (200, 940, 660), (420, 925, 655), (620, 900, 662), (860, 880, 670), (1130, 868, 676), (1420, 862, 680), (1710, 864, 690), (1960, 924, 690), (2200, 940, 700), (2440, 958, 730), (2723, 963, 745), (2960, 945, 730), (3130, 900, 705), (3290, 850, 705)],
    [(-640, 880, 575), (-500, 905, 620), (-350, 925, 662), (-180, 930, 702), (0, 928, 748), (200, 924, 762), (420, 905, 768), (620, 888, 772), (860, 880, 782), (1130, 880, 792), (1420, 890, 804), (1710, 905, 800), (1960, 896, 775), (2200, 895, 797), (2440, 922, 845), (2723, 932, 872), (2960, 905, 870), (3130, 872, 850, -20), (3290, 825, 842, -50)],
    [(-640, 815, 612), (-500, 862, 668), (-350, 885, 715), (-180, 888, 765), (0, 868, 812), (200, 838, 836), (420, 802, 845), (620, 772, 846), (860, 763, 857), (1130, 759, 876), (1420, 740, 905), (1710, 745, 922), (1960, 783, 893), (2200, 801, 926), (2440, 789, 955), (2723, 798, 962), (2960, 772, 966), (3130, 752, 966, -40), (3290, 728, 964, -60)],
]
FRONT = [
    [(0, 125, -935), (300, 125, -920), (520, 127, -880), (740, 130, -760)],
    [(0, 176, -995), (300, 181, -985), (520, 188, -955), (740, 183, -810)],
    [(0, 235, -965), (300, 238, -950), (520, 238, -890), (740, 240, -772)],
    [(0, 310, -965), (300, 310, -945), (520, 312, -875), (740, 318, -760)],
    [(0, 390, -985), (300, 392, -955), (520, 400, -880), (740, 412, -760)],
    [(0, 455, -1020), (300, 466, -985), (520, 480, -890), (740, 500, -788)],
    [(0, 487, -1035), (300, 497, -988), (520, 516, -888), (740, 543, -776)],
    [(0, 545, -955), (300, 555, -905), (520, 595, -768), (740, 630, -655)],
]
REAR = [
    [(0, 190, 3480), (370, 190, 3470), (620, 195, 3425), (775, 205, 3365)],
    [(0, 275, 3515), (370, 275, 3500), (620, 280, 3450), (795, 290, 3385)],
    [(0, 400, 3535), (370, 400, 3525), (620, 402, 3465), (802, 402, 3388)],
    [(0, 535, 3535), (370, 520, 3535), (620, 503, 3475), (800, 490, 3390)],
    [(0, 620, 3530), (370, 620, 3522), (620, 612, 3440), (805, 598, 3372)],
    [(0, 730, 3535), (367, 738, 3524), (620, 732, 3428), (802, 718, 3360)],
    [(0, 850, 3540), (368, 852, 3505), (620, 850, 3395), (785, 845, 3290)],
    [(0, 975, 3590), (370, 962, 3462), (560, 965, 3355), (695, 964, 3262)],
]
TOP = [
    [(727, 740, -560), (520, 672, -630), (158, 650, -750), (0, 668, -765)],
    [(805, 782, -390), (510, 722, -470), (174, 722, -560), (0, 740, -565)],
    [(812, 808, -190), (515, 768, -340), (187, 760, -430), (0, 774, -440)],
    [(795, 830, 0), (520, 793, -200), (194, 790, -285), (0, 800, -290)],
    [(775, 846, 200), (520, 820, -60), (212, 815, -155), (0, 823, -160)],
    [(748, 846, 415), (520, 835, 58), (255, 840, -26), (0, 842, -42)],
    [(735, 900, 610), (500, 932, 330), (250, 934, 215), (0, 934, 195)],
    [(715, 1010, 850), (490, 1040, 615), (245, 1050, 530), (0, 1052, 510)],
    [(645, 1115, 1115), (455, 1168, 945), (230, 1175, 893), (0, 1177, 880)],
    [(572, 1138, 1420), (420, 1198, 1395), (215, 1226, 1375), (0, 1234, 1370)],
    [(540, 1120, 1690), (410, 1176, 1728), (210, 1197, 1762), (0, 1203, 1790)],
    [(552, 1055, 1955), (415, 1128, 2010), (212, 1162, 2050), (0, 1170, 2070)],
    [(590, 1005, 2200), (425, 1080, 2230), (215, 1122, 2270), (0, 1131, 2285)],
    [(620, 970, 2440), (440, 1036, 2470), (220, 1072, 2500), (0, 1080, 2515)],
    [(640, 955, 2710), (455, 985, 2760), (225, 1010, 2800), (0, 1016, 2815)],
    [(640, 955, 2930), (430, 965, 3000), (215, 965, 3060), (0, 963, 3080)],
    [(620, 958, 3110), (420, 958, 3230), (210, 958, 3310), (0, 958, 3340)],
]


def cage(fitted=True):
    c = Cage(STA, ROWS, FRONT, REAR, TOP,
             crease_rows=[(1, 'F', 0, 3.0), (1, 6, 11, 3.0), (3, 6, 7, 1.5), (3, 7, 13, 3.0), (2, 7, 13, 3.0), (3, 18, 'R', 1.0), (5, 'F', 0, 1.0), (6, 'F', 1, 1.5), (6, 1, 3, .8), (7, 6, 14, 3.0), (7, 18, 'R', 3.0), (7, 14, 18, 1.0)],
             crease_cols=[(2, 0, 3, 3.0), (2, 3, 4, 1.5), (0, 6, 11, .8), (1, 13, 16, 1.0), (1, 2, 6, .6)], crease_vert=[('r', 1, 6, .5)], crease_sta=[(6, 0, 3, 2.0), (9, 0, 3, .85)])
    if not fitted: return c
    T = c.top.copy(); c.load('stingray'); d = T[:, 3] - T[:, 2]; d[8:12, 1] += (4, 13, 11, 4); k = len(c.P) - 4 * len(T); P = c.P[k:].reshape(-1, 4, 3); P[:, 3, 1:] = P[:, 2, 1:] + d[:, 1:]; c.top = P; return c     # the photos hardly show the middle: its crown comes from the tables


_D = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'stingray_fit.json'))); _L = _D['lines']
z = lambda u, v, s, *P: [(u + x / s, v + y / s) for x, y in P]
FAIR = 4
_line = lambda n, what, *w: [(p + m, what, px, *w) for p, px in _L[n].items() if len(p) == 1 and p.isupper() for m in (('', '2') if n not in ('belt', 'dlotop', 'sill') else ('',))]
TRACE = [
    *_line('crease', ('row', 6, 'F', 1)), *_line('jaw', ('row', 5, 'F', 0)), *_line('lip', ('row', 1, 'F', 0)), *_line('paintR', ('row', 3, 18, 'R')), *_line('wing', ('row', 7, 18, 'R')),
    *_line('belt', ('row', 7, 6, 10)), *_line('dlotop', ('col', 0, 7, 12)), *_line('sill', ('row', 0, 6, 13), .3),
    ('at', (6, 'F'), (None, None, -1035)), ('at', (7, 'R'), (None, None, 3568)), ('at', (7, 'F'), (None, None, -1020)),
    ('L', ('row', 3, 7, 13), [(300, 1340), (330, 1348), (360, 1351), (420, 1353), (480, 1355), (530, 1356), (570, 1357.5), (616, 1357)], 2.0), ('R', ('row', 3, 10, 13), [(430, 337.5), (460, 335.5), (500, 333), (540, 330.5), (575, 328)], 2.0),
    ('F', ('row', 3, 8, 11), [(780, 356), (800, 352), (820, 347), (840, 341), (860, 336), (880, 331), (900, 326.5), (930, 319)], 2.0), ('L', ('row', 2, 11, 13), [(500, 1398), (530, 1387), (560, 1373), (590, 1363)]), ('L', ('row', 2, 8, 11), [(335, 1375), (380, 1382), (420, 1388), (460, 1393), (500, 1398)]),
    ('I', ('col', 2, 0, 3), [(380, 362), (410, 336), (440, 311), (470, 292), (500, 275)]), ('I2', ('col', 2, 0, 2), [(275, 340), (300, 314), (320, 296), (350, 270)]), ('S', ('col', 2, 0, 3), [(1000, 620), (1040, 630), (1080, 643), (1120, 656)]), ('S2', ('col', 2, 0, 3), [(1000, 607), (1030, 616), (1060, 625), (1100, 640), (1118, 650)]),
    (None, ('near',), [(142, 596, -860), (151, 626, -800), (162, 670, -700), (170, 709, -600), (182, 742, -500), (187, 767, -400), (0, 629, -845), (200, 631, -800), (300, 631, -746), (372, 634, -690), (588, 726, -440), (644, 750, -340), (696, 771, -240), (320, 688, -600), (400, 725, -500), (400, 757, -400), (430, 779, -300), (460, 796, -200), (560, 790, -200), (540, 763, -340), (500, 716, -500)], 4.0),
    (None, ('near',), [(870, 784, 1700), (888, 777, 1750), (907, 769, 1800), (919, 756, 1850), (924, 733, 1900), (924, 705, 1950), (926, 671, 2000), (926, 634, 2050), (924, 595, 2100), (923, 552, 2150)], 3.0),     # fender where the blade of the intake ends on it
    (None, ('near',), [(771, 877, 1800), (777, 887, 1900), (787, 899, 2000), (796, 913, 2100), (801, 926, 2200), (797, 938, 2300), (793, 950, 2400), (783, 961, 2500), (889, 790, 2075), (873, 818, 2019), (843, 875, 2019), (827, 903, 2075), (842, 874, 2131), (873, 818, 2131), (858, 846, 2075)], 3.0),     # crest of the haunch and the plane of the fuel door under it
    (None, ('near',), [(487, 609, -800), (546, 650, -740), (589, 679, -680), (681, 718, -620), (727, 743, -560), (768, 762, -500), (820, 785, -400), (846, 788, -320), (863, 782, -260), (882, 770, -200), (452, 590, -800), (555, 601, -740), (679, 619, -680), (803, 643, -620), (850, 659, -560), (869, 673, -500), (879, 687, -440), (889, 704, -380), (891, 721, -320), (895, 739, -260)], 2.0),     # headlamp: upper and lower edge from photos S, F and I     # front lid: pressed line and shut line, solved from both sides of photo I and photo S
    ('F', ('row', 1, 6, 10), z(620, 170, 3, (180, 712), (330, 682), (500, 652), (720, 615), (960, 595))), ('R', ('row', 1, 6, 10), z(200, 150, 3, (30, 688), (250, 675), (450, 683), (700, 690), (905, 722))),
    ('I', ('sta', 6, 0, 3), z(150, 190, 2, (718, 85.5), (850, 91), (1000, 98), (1150, 103), (1250, 104), (1340, 100)), 2.0), ('I2', ('sta', 6, 0, 3), z(150, 190, 2, (300, 40), (400, 58), (500, 72), (560, 78), (712, 85.4)), 2.0),
    ('S', ('sta', 6, 0, 3), z(700, 560, 3, (430, 190), (520, 192), (600, 195), (660, 175), (720, 145), (745, 110), (746, 96)), 2.0), ('S2', ('sta', 6, 0, 3), z(700, 560, 3, (746, 94), (742, 85), (715, 55), (680, 38), (640, 28)), 2.0),
    ('S', ('sta', 9, 0, 3), [(715.1, 543), (739.5, 538.5), (765.1, 529), (770, 526)]), ('F', ('sta', 9, 0, 3), z(420, 50, 3.8, (490, 157), (700, 152), (900, 152), (1075, 154)), 2.0),     # photos S and I stand 40 mm too high at the roof, F and R agree with the published height
    ('T', ('sta', 11, 0, 3), z(330, 790, 1.7, (107, 90), (150, 68), (240, 58), (320, 53), (450, 57))), ('S', ('sta', 11, 0, 2), z(560, 470, 3.9, (95, 235), (130, 195), (180, 163))),
    ('F', ('limb',), z(10, 170, 3, (62, 440), (95, 360), (150, 290), (200, 240), (240, 210), (308, 186), (400, 160), (470, 130), (560, 120), (700, 118), (830, 110))),
    ('F', ('limb',), z(430, 50, 1.8, (60, 90), (150, 60), (250, 40), (340, 32), (420, 32), (560, 33), (700, 42), (760, 52), (830, 68), (900, 80), (1000, 100), (1070, 118), (1130, 128))),
    ('F', ('limb',), z(430, 50, 1.8, (1440, 160), (1470, 215), (1485, 250), (1490, 330), (1475, 420), (1460, 480))),
    ('R', ('limb',), z(20, 50, 1.8, (60, 330), (100, 290), (140, 262), (200, 235), (280, 225), (400, 238))), ('R', ('limb',), z(20, 50, 1.8, (500, 190), (560, 145), (650, 95), (750, 62), (840, 45), (960, 38), (1100, 45), (1200, 55), (1300, 75), (1530, 130))),
    ('S', ('limb',), z(240, 494, 1.6, (500, 55), (600, 38), (700, 33), (800, 37), (860, 50)), .4), ('S', ('limb',), z(240, 480, 1.6, (1150, 137), (1250, 165), (1340, 215), (1420, 265), (1480, 300), (1508, 325), (1508, 345), (1500, 362))),
    ('S', ('limb',), z(240, 480, 1.6, (160, 95), (100, 110), (60, 140))),
    ('T', ('limb',), z(200, 790, 1.5, (240, 30), (330, 25), (470, 25), (640, 35), (760, 60), (820, 75), (880, 120), (960, 190), (1030, 228), (1130, 235), (1230, 255), (1320, 290), (1395, 328))),
    ('B', ('limb',), z(70, 820, 1.3, (125, 222), (200, 190), (300, 165), (400, 160), (490, 158), (560, 115), (640, 70), (700, 45), (780, 28), (900, 22), (1050, 38))),
    ('none', ('pts',), [(0, 1234, 1370), (215, 1226, 1375), (0, 1227, 1560), (215, 1219, 1560)], 3.0),
    (None, ('near',), [(455, 590, -790), (904, 762, -190), (815, 835, 500), (806, 806, 1370), (870, 832, 3110), (367, 757, 3521), (368, 857, 3500), (822, 724, 3377), (843, 550, 3360), (612, 603, 3434), (668, 709, 3414), (900, 507, -655), (914, 278, -496),
                      (901, 396, 1680), (841, 520, 1767), (834, 621, 1797), (560, 1165, 1013), (410, 1131, 2010), (0, 963, 2999), (225, 979, 2909), (375, 992, 2791), (450, 998, 2731), (924, 654, 428), (913, 352, 462), (902, 155, -353), (880, 237, 3108)]),
]


def shape(V, N): return V


step = lambda t: (lambda q: q * q * (3 - 2 * q))(np.clip(t, 0, 1))
SATIN, CARBON = (24, 24, 26), (19, 19, 21)
# outlines: wheel arches (z, y), seen the same in the front and the rear photo; side windows (z, y); windscreen, roof panel, engine glass (x, z)
ARCHES = (([(-372, 40), (-375, 313), (-351, 455), (-300, 566), (-218, 645), (-130, 689), (-55, 706), (20, 705), (92, 691), (172, 658), (258, 598), (318, 515), (352, 430), (367, 335), (372, 230), (372, 40)], 5), ([(2337, 40), (2338, 320), (2352, 440), (2395, 548), (2465, 640), (2560, 701), (2660, 727), (2737, 731), (2815, 717), (2895, 688), (2970, 638), (3038, 568), (3088, 480), (3118, 370), (3129, 250), (3130, 40)], 2737))
DLO = [(525, 843), (660, 924), (765, 976), (910, 1050), (1035, 1101), (1150, 1132), (1300, 1141), (1430, 1139), (1600, 1130), (1730, 1117), (1850, 1101), (1925, 1088), (1997, 1062), (1925, 1010), (1838, 970), (1750, 940), (1600, 920), (1440, 902), (1250, 883), (1100, 865), (1000, 855), (850, 845), (700, 840), (580, 837)]
SCREEN = [(-20, -34), (150, -24), (279, -8), (400, 25), (515, 60), (625, 125), (735, 395), (729, 440), (708, 519), (684, 638), (656, 758), (615, 868), (572, 972), (560, 1002), (535, 992), (490, 965), (360, 920), (255, 900), (120, 888), (-20, 885)]
PANEL = [(-20, 980), (120, 984), (255, 998), (400, 1036), (490, 1088), (560, 1135), (640, 1160), (640, 1700), (560, 1699), (500, 1690), (440, 1694), (360, 1712), (220, 1757), (120, 1782), (-20, 1796)]
ENGINE = [(-20, 2324), (108, 2316), (158, 2284), (173, 2203), (250, 2130), (400, 2010), (442, 2012), (458, 2090), (452, 2250), (438, 2420), (420, 2680), (412, 2745), (390, 2797), (331, 2866), (225, 2924), (90, 2990), (-20, 3006)]


def below(c, r=1):
    """Field of everything under row r of the cage, looked up along the outline of the car in plan."""
    P = c.band[r]; A, D = P[:-1, [0, 2]], np.diff(P[:, [0, 2]], axis=0)
    def f(m):
        q = m.V[:, None, [0, 2]] - A; t = np.clip((q * D).sum(2) / np.maximum((D * D).sum(1), 1), 0, 1); j = np.argmin(((q - t[..., None] * D) ** 2).sum(2), 1); t = t[np.arange(len(j)), j]; return m.V[:, 1] - (P[j, 1] * (1 - t) + P[j + 1, 1] * t)
    return f


def arches(B):
    """Wheel arches with a rolled lip and dark housings."""
    for P, zc in ARCHES:
        P = np.array(spline(P, 3)); b = (480, 2000, -50, 930, zc - 520, zc + 520); h = 398; B.arch_lip(P, 34, 7, crest=2, box=b, size=26); B.opening(B.region('side', P), B.zone(None, box=b), 380, size=50, paint_lip=14, direction=(-1, 0, 0))
        c = Mesh([(560, 150, zc - h), (560, 520, zc - h), (560, 760, zc - h * .4), (560, 760, zc + h * .4), (560, 520, zc + h), (560, 150, zc + h)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)]); c = c if c.N[0, 0] > 0 else c.flipped(); B.put('Trim', c, color=DARK)


def glasshouse(B):
    """Side windows in a black seal with the quarter pane, windscreen, black roof panel (lifts off), engine glass between its louvred flanks."""
    D = rounded(DLO, [3] + [30] * 11 + [10] + [30] * 11); wz = B.zone((1, .3, 0), .0, (500, 900, 800, 1200, 480, 2060)); a, _ = B.opening(B.region('side', D), wz, 27, size=60, wall_color=GLOSS); glass, frame, _, ef = cut(a.inset(5), B.region('side', D, -13), size=50); B.put('Trim', frame, wall(frame, ef, 7), color=GLOSS)
    p, glass, ep, _ = strip(glass, B.project('side'), [(1738, 1140), (1741, 1030), (1743, 920)], 20, 60); t = p.inset(-1.5); B.put('Trim', t, wall(t, ep, 6), color=GLOSS); B.put('Glass', glass.inset(3)); out = [(B.region('side', D, 3), B.zone((1, 0, 0), .0))]
    q = rounded(SCREEN, [1] + [20] * 5 + [12, 12] + [20] * 4 + [16, 16] + [20] * 5 + [1]); z = B.zone((0, 1, 0), .08, (-1, 800, 780, 1260, -60, 1040)); a, _ = B.opening(B.region('top', q), z, 27, size=60, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(5), B.region('top', q, -20), size=60); lo = lambda m: m.V[:, 2] - np.interp(m.V[:, 0], [0, 279, 515, 640, 700], [20, 46, 114, 190, 400]); low, g, _, _ = cut(g, lo, size=50); B.put('Trim', frit, low, color=GLOSS); B.put('Glass', g); out.append((B.region('top', q, 2), z))
    z = B.zone((0, 1, 0), .02, (-1, 640, 1080, 1290, 900, 1840)); a, ea, b, eb = B.take(B.region('top', soft(PANEL, 8, (0, 14))), z, 60); f = B.region('side', D, 9); e, a, _, _ = cut(a, f, size=50); B.put('Trim', e, color=GLOSS); B.put('Trim', wall(b, eb, 10), color=(6, 6, 7)); B.put('Trim', a, wall(a, B.rim(a), 9), color=GLOSS)
    E = soft(ENGINE, 10, (0, 1, 5, 6, 15, 16)); z = B.zone((0, 1, .1), .1, (-1, 700, 900, 1200, 1950, 3060)); a, _ = B.opening(B.region('top', E), z, 9, size=60, wall_color=GLOSS); a = a.inset(5); pane = [(-20, 2300), (150, 2300), (190, 2235), (388, 2062), (366, 2250), (343, 2450), (315, 2620), (290, 2725), (255, 2790), (120, 2812), (-20, 2822)]
    g, rest, eg, er = cut(a, B.region('top', soft(pane, 12, (0, 1, 9, 10))), size=50); side, rest, _, _ = cut(rest, lambda m: np.maximum.reduce([np.interp(m.V[:, 2], [2062, 2250, 2450, 2620, 2790], [399, 376, 353, 326, 268]) - m.V[:, 0], 2090 - m.V[:, 2], m.V[:, 2] - 2775]), size=40); B.put('Trim', rest, wall(rest, B.rim(rest), 9), color=GLOSS); B.put('Glass', g.inset(4)); B.put('Trim', side.inset(26), color=(8, 8, 9))
    B.keep('Trim', *[m.color(rgb((26, 26, 28))) for m in louvres(side, np.arange(2115, 2770, 34))]); out.append((B.region('top', E, 3), z))
    foot = lambda x: np.interp(abs(x), [0, 279, 515, 625, 735], [-20, 6, 74, 145, 400])
    for i, (x0, x1) in enumerate(((-590, 20), (-30, 600))):      # wipers rest in the dark trough under the glass
        P = [lookup(B.base, x, foot(x) + 30 + 26 * t) + (0, 11, 0) for t in np.linspace(0, 1, 9) for x in (x0 + (x1 - x0) * t,)]; B.whole['Trim_w%d' % i] = sweep(P, [(-7, -5), (7, -5), (3, 6), (-3, 6)], up=(0, 1, 0)).color(rgb(DARK))
    return out


def engine(B):
    """What shows under the rear glass: tray, intake plenum with ribs, two red cam covers, struts of the frame."""
    X, Z = 470, (1960, 2920); o = [grid([[(-X, 900, Z[0]), (X, 900, Z[0])], [(-X, 742, Z[0] + 60), (X, 742, Z[0] + 60)], [(-X, 742, Z[1] - 60), (X, 742, Z[1] - 60)], [(-X, 860, Z[1]), (X, 860, Z[1])]], (13, 13, 14), toward=(0, 2000, 2400))]
    for sx in (-1, 1): g = grid([[(sx * X, y, z) for z in Z] for y in (742, 900)], (13, 13, 14), toward=(0, 900, 2400)); o.append(g)
    o.append(plate(rounded([(-112, -250), (112, -250), (128, 0), (112, 250), (-112, 250), (-128, 0)], 30, 3), 90, (0, 868, 2430), rot('x', -90), (34, 34, 37), 16)); o += [box((190, 10, 14), (0, 871, 2430 + d), 3).color(rgb((58, 58, 62))) for d in (-180, -120, -60, 0, 60, 120, 180)]
    for sx in (-1, 1):
        M = rot('z', -sx * 24) @ rot('x', -90); at = np.array([sx * 246, 832, 2440.]); o.append(plate(rounded([(-78, -262), (78, -262), (78, 262), (-78, 262)], 22, 3), 70, at, M, (138, 16, 20), 12)); o += [box((20, 420, 6), at + M @ (q, 0, 3), 2, M).color(rgb((96, 12, 15))) for q in (-34, 0, 34)]
    o.append(sweep([(-420, 846, 2660), (0, 872, 2760), (420, 846, 2660)], [(-16, -12), (16, -12), (16, 12), (-16, 12)], up=(0, 1, 0)).color(rgb((70, 71, 75)))); B.whole['Trim_engine'] = join(*o)


def louvres(patch, zs, tilt=16, depth=22):
    """Flat slats across a patch at the given z, each leaning back."""
    out = []
    for q in zs:
        a, _, ea, _ = cut(patch, lambda m, q=q: m.V[:, 2] - q)
        if ea is None or not len(ea): continue
        P = a.V[np.unique(ea)]; P = P[np.argsort(P[:, 0])]
        if np.ptp(P[:, 0]) < 14: continue
        P = P[[0, -1]] - (0, 3, 0); g = grid(np.array([P, P + (0, -depth, tilt)]), toward=(300, 1500, 9000)); out += [g, grid(np.array([P - (0, 0, 5), P]), toward=(300, 9000, 2400))]
    return out


def seams(B):
    """Shut lines: front lid, engine lid with the haunch line, bumpers, fuel door."""
    up = B.zone((0, 1, 0), .1); k = lambda c, at: 5 * px(B.cam[c], at, 1)
    m = B.groove(B.region('top', np.array(LID + [(790, 460), (-20, 460)])), B.zone((0, 1, -.1), .1, (-1, 800, 560, 880, -1000, 470)), 5, 14, 80); B.put('Body_hood', m)
    B.seam('top', [(-10, 2052), (120, 2030), (235, 1985), (330, 1945), (419, 1908), (490, 1884), (530, 1884), (560, 1895)], 5, B.zone((0, 1, 0), .1, (-1, 600, 1060, 1220, 1800, 2100)), size=40); B.seam('top', [(630, 1872), (668, 1888), (715, 1935), (752, 1985), (766, 2050), (762, 2250), (757, 2420), (764, 2650), (768, 2820), (764, 2990), (752, 3150), (745, 3210)], 5, B.zone((.3, 1, 0), .1, (600, 860, 860, 1080, 1840, 3240)), size=40)
    B.seam('S', [(293, 567.5), (299, 581), (306.7, 597.5), (320, 620), (330, 632)], k('S', (850, 850, 3050)), B.zone(None, box=(650, 1000, 640, 1000, 2850, 3420)), size=30); B.seam('F', [(449, 249.5), (466, 262), (484, 276)], k('F', (920, 690, -300)), B.zone(None, box=(840, 1000, 580, 760, -400, -220)), size=26)


def fuel(B):
    """Round fuel door on the left side only: ring in the paint."""
    c = np.array([858., 846, 2075]); i = np.argmin(np.linalg.norm(B.base.V - c, axis=1)); n = B.base.N[i]; u = norm(np.cross(n, (0, 0, 1.))); v = np.cross(n, u); a = np.linspace(0, 2 * np.pi, 37); P = []
    for t in a: q = c + 64 * (np.cos(t) * u + np.sin(t) * v); j = np.argsort(np.linalg.norm(B.base.V - q, axis=1))[:6]; w = 1 / (np.linalg.norm(B.base.V[j] - q, axis=1) + 1); m = norm((B.base.N[j] * w[:, None]).sum(0)); P.append(q - m * ((q - (B.base.V[j] * w[:, None]).sum(0) / w.sum()) @ m - 2.6))
    r = sweep(np.array(P), [(-2.6, -1), (2.6, -1), (2.6, .6), (-2.6, .6)], up=tuple(n), caps=False); r.V[:, 0] *= -1; r.N[:, 0] *= -1; r.F = r.F[:, ::-1]; B.whole['Trim_fuel'] = r.color(rgb(DARK))


# side: door (z, y) between the windscreen post and the intake; mouth of the intake (z, y); edges of the black blade that stands off in front of it
DOOR = [(522, 842), (478, 795), (448, 720), (436, 650), (438, 570), (448, 480), (462, 380), (482, 290), (500, 219), (860, 246), (1170, 262), (1375, 276), (1480, 290), (1560, 318), (1635, 362), (1690, 405), (1735, 450), (1766, 505), (1783, 555), (1797, 612), (1804, 660), (1810, 715), (1800, 770), (1772, 830), (1768, 870), (1784, 895), (1756, 940), (1700, 1000), (1600, 1040), (900, 1020), (600, 900)]
MOUTH = [(1455, 792), (1505, 757), (1583, 723), (1687, 679), (1783, 635), (1868, 579), (1925, 543), (1978, 507), (2010, 492), (2050, 540), (2034, 612), (1964, 688), (1860, 728), (1740, 761), (1600, 785), (1500, 798)]
BLADE = [((820, 815, 1336), (830, 798, 1352)), ((819, 817, 1400), (842, 792, 1420)), ((819, 817, 1450), (850, 783, 1475)), ((844, 807, 1550), (872, 769, 1550)), ((861, 792, 1650), (896, 751, 1650)), ((907, 769, 1800), (926, 712, 1772)), ((924, 712, 1938), (927, 666, 1850)), ((926, 634, 2050), (928, 634, 1900)), ((924, 556, 2146), (925, 575, 1978)), ((923, 542, 2150), (923, 545, 1990)), ((906, 440, 2038), (897, 443, 1934))]     # (outer edge on the paint, inner edge in front of the intake), solved from photos F, R, L and S


def sides(B):
    """Doors, intake behind them with its black blade, side markers."""
    side = B.zone((1, 0, 0), .15); m = B.groove(B.region('side', soft(DOOR, 6, (0, 24, 25))), side, 5.5, 14, 80); B.put('Body_door', m)
    f = B.region('side', soft(MOUTH, 14, (0,))); bz = (740, 1000, 460, 840, 1440, 2080); d = join(*B.parts['Body_door']); hole, d, _, ed = cut(d, f, size=30); B.parts['Body_door'] = [d]; B.put('Body_door', wall(d, ed, 2)); w = (-.75, 0, .66); B.put('Trim', wall(d, ed, 150, direction=w), color=(8, 8, 9)); a, _ = B.opening(f, B.zone(None, box=bz), 150, size=30, wall_color=(8, 8, 9), direction=w)
    O, I = (np.array([(np.array(spline([q[i] for q in BLADE[:8]], 4)).tolist() + [q[i] for q in BLADE[8:]]) for i in (0, 1)])); k = np.linspace(0, 1, len(O)); e = np.interp(k, [0, .22, 1], [.6, 1, 1])[:, None]; x = np.array([1., 0, 0]); 
    j = B.base.V[(B.base.N[:, 0] > .15) & (B.base.V[:, 1] > 400) & (B.base.V[:, 1] < 900) & (np.abs(B.base.V[:, 2] - 1750) < 520)]; at = LinearNDInterpolator(j[:, [2, 1]], j[:, 0]); O[:, 0] = at(O[:, [2, 1]]); I[:, 0] = np.where(I[:, 2] < 1600, np.maximum(I[:, 0], at(I[:, [2, 1]]) + 7), I[:, 0]); f = O + (I - O) * np.interp(k, [0, .5, .85, 1], [.8, .8, .55, .55])[:, None]; f[:, 0] = np.where(f[:, 2] < 1650, np.maximum(f[:, 0], at(f[:, [2, 1]]) + 5), f[:, 0])     # the outer edge lies on the paint
    rows = [O - x * 24, O + x * 1.5 * e, O + (I - O) * .06 + x * 5 * e, f + x * 5 * e, I + x * 1 * e, I - x * 4, I - (18, 0, -4) * e, (I + O) / 2 - x * 26 * e]; B.put('Trim', grid(np.array(rows), CARBON, hard=24, toward=(4000, 900, 1500)))


LID = [(-20, -845), (90, -823), (154, -798), (235, -765), (310, -734), (372, -699), (422, -655), (462, -605), (500, -535), (538, -470), (590, -385), (640, -290), (690, -180), (728, -75), (752, 40), (758, 150), (752, 300)]     # front lid (x, z), averaged from both sides of photos F, I and S


def lamps(B):
    """Long narrow lamp: white blade along the upper edge, a second one across it, projector in the dark, amber corner."""
    F = B.cam['F']; side = B.zone((.4, .8, -.4), .0, (380, 960, 540, 850, -880, -120))
    A = soft([(1165, 688), (1140, 677), (1120, 674), (1100, 669), (1080, 663.5), (1060, 658.5), (1040, 654), (1020, 651), (1005, 652), (984, 657.5), (1000, 665.5), (1020, 673), (1040, 680.5), (1060, 686), (1080, 690), (1100, 691.5), (1120, 692)], 2, (0, 8))
    U = soft([(237, 301.6), (320, 287.5), (359.3, 280.7), (387.9, 272.3), (418.2, 261.6), (450.4, 250.5), (480, 238), (500, 226), (480, 218), (440, 216), (400, 224), (362.9, 243), (340, 253.5), (320, 262.5), (300, 271), (280, 280), (262, 288), (250, 294)], 3, (0,)); f, g = B.region('F', U), B.region('S', A); E = np.array([(-860, 440), (-806, 482), (-740, 540), (-680, 585), (-620, 660), (-560, 715), (-540, 0)], float); L = lambda m: np.maximum.reduce([f(m), g(m), np.interp(m.V[:, 2], E[:, 0], E[:, 1]) - 8 - m.V[:, 0]])     # photo S sees the rear half squarely, photo F the tip
    out = np.array(LID + [(-20, 300)], float); z = lambda m: side(m) & (sd_poly(m.centers()[:, [0, 2]], out) > 0)
    a, _ = B.opening(L, z, 60, size=22, wall_color=GLOSS); B.put('Trim', a.inset(24), color=(14, 15, 18)); s = a.inset(3); s = refine(s, lambda m: np.zeros(len(m.V)), 26, reach=1e9)
    def piece(poly, d, part, color=None, deep=8, size=12, r=.6): l, _, el, _ = cut(s.inset(d), B.region('F', rounded(np.array(poly, float), r)), size=size); B.put(part, l, wall(l, el, deep), color=color)
    piece([(254, 296.8), (263, 291.5), (279, 283), (300, 274.6), (320, 267), (345, 258), (381, 245.5), (405, 237), (434, 229.6), (432, 231.8), (407, 240.2), (383, 249.2), (347, 261.8), (322, 271), (302, 279), (283, 287.4), (268, 294.4)], 2, 'HeadR', deep=12); piece([(380.5, 272.6), (388, 262), (399, 250.5), (412, 241.2), (430, 233), (447, 227.6), (448, 229.6), (432, 235.8), (416, 244.6), (404, 254), (396, 262.8), (388.5, 270.2)], 3, 'HeadR', deep=14)
    piece([(391, 269.2), (399, 262), (411, 252.8), (418.5, 251), (411, 258), (404, 264.8)], 12, 'Metal', (150, 153, 160)); piece([(278, 291.2), (300, 281.5), (319, 276.2), (313, 283), (296, 288)], 12, 'Metal', (120, 123, 130)); piece([(418, 259.2), (424, 250), (436, 242), (452, 234), (467, 231), (471, 233.5), (456, 243.5), (438, 251.8)], 8, 'IndicatorFR', deep=8)
    for r, d, part, c in ((9.4, 19, 'Trim', (34, 35, 39)), (7.2, 17, 'Metal', (128, 131, 138)), (5.2, 14, 'Trim', (10, 11, 14)), (3.6, 9, 'HeadR', None)): l, _, el, _ = cut(s.inset(d), lambda m, r=r: np.linalg.norm((F(m.V) - [364, 265.5]) * [1.1, 1], axis=1) - r, size=9); B.put(part, l, wall(l, el, 12), color=c)


# centre grille (x, y) and side vent (pixels of photo F); the painted fang between them
GRILLE = [(-20, 471), (150, 467), (300, 468), (447, 474), (470, 440), (488, 403), (525, 350), (555, 304), (553, 295), (494, 270), (430, 254), (398, 243), (390, 236), (398, 220), (426, 192), (432, 150), (-20, 150)]
VENT = [(241, 341.7), (287, 333.6), (354.4, 328.6), (368, 329.5), (379.4, 337), (399, 366), (419, 401), (418, 405.5), (399, 412.8), (379.4, 414.7), (321, 412), (304.4, 407.8), (287.8, 393.9), (263.3, 368.3), (254.4, 358.3)]


def slats(patch, ys, h, color=(94, 96, 101)):
    """Fine level slats on a surface patch that faces forwards: only their front faces."""
    out = []
    for y in ys:
        a, _, ea, _ = cut(patch, lambda m, y=y: m.V[:, 1] - y)
        if not len(ea): continue
        P = a.V[np.unique(ea)]; P = P[np.argsort(P[:, 0])]
        if np.ptp(P[:, 0]) < 20: continue
        x = np.linspace(P[0, 0], P[-1, 0], max(2, int(np.ptp(P[:, 0]) / 40) + 1)); Q = np.stack([x, 0 * x + y, np.interp(x, P[:, 0], P[:, 2])], 1); out.append(grid(np.array([Q - (0, h / 2, 0), Q + (0, h / 2, 0)]), color, toward=(600, 300, -4000)))
    return out


def crisp(m, lines):
    """Hard shading along the edges that lie on one of the lines (field values per vertex, 0 on the line)."""
    E = np.unique(np.sort(np.concatenate([m.F[:, [0, 1]], m.F[:, [1, 2]], m.F[:, [2, 0]]]), axis=1), axis=0); on = [np.abs(d) < .06 for d in lines]; return split_normals(m, [tuple(e) for e in E[np.any([o[E].all(1) for o in on], 0)].tolist()])


def fold(B, field, where, above, under, weight, along=(1, 0, 1), band=None):
    """Sharp fold in the paint along field = 0 (mm, positive under it): `above` and `under` are (distance, push outwards) pairs, `weight`(V) fades it.
    `band`(V): width of the face under the fold; its lower edge becomes a second hard line and `under` counts in widths of the band up to 1, then in mm beyond it."""
    m = weld(join(*cut(B.shell, field, size=24, where=where)[:2])); edge = (lambda q: field(q) - band(q.V)) if band else None
    if band: m = weld(join(*cut(m, edge, size=24, where=where)[:2]))
    m = refine(m, lambda m: np.abs(field(m)) - 4, 15, reach=26, where=where).copy(); d = field(m); w = weight(m.V) * np.where(m.V[:, 1] > 0, 1, 0); t = d
    if band: h = band(m.V); t = np.where(d <= 0, d, np.where(d < h, d / h, 1 + d - h))
    a, b = np.array(above, float), np.array(under, float); q = np.where(d <= 0, np.interp(-d, a[:, 0], a[:, 1]), np.interp(t, b[:, 0], b[:, 1])); m.V += norm(m.N * along) * (w * q)[:, None]; g = Mesh(m.V, m.F); near = (w > 0) & (d > -a[-1, 0]) & (d < b[-1, 0] + (h if band else 0))
    m.N[near] = g.N[near]; m.N[m.V[:, 0] < .01, 0] = 0; m.N = norm(m.N); live = np.where(w > .02, 0, 1); B.shell = crisp(m, [d + live] + ([d - h + live] if band else [])); B.base = B.shell.copy()


# narrow pressed face on each side of the front lid: inner edge (z, x) and its width (z, mm), solved from both sides of photos I and S
PRESS = [(-1000, 128), (-900, 137), (-850, 144), (-800, 151), (-750, 158), (-700, 162), (-650, 167), (-600, 170), (-550, 176), (-500, 182), (-400, 188), (-300, 194), (-200, 205), (-100, 214), (0, 222)]
WIDE = [(-1000, 34), (-850, 42), (-750, 46), (-650, 42), (-550, 32), (-450, 24), (-300, 17), (0, 14)]


def presses(B):
    """The double line on the front lid: flat middle, a narrow face down to the outer part of the lid."""
    P, W = np.array(PRESS, float), np.array(WIDE, float); up = lambda V: (V[:, 2] < 40) & (V[:, 1] > 500) & (V[:, 0] < 480)
    f = lambda m: np.where(up(m.V), m.V[:, 0] - np.interp(m.V[:, 2], P[:, 0], P[:, 1]), 999.); z = lambda m: up(m.centers()) & (m.N[m.F].mean(1)[:, 1] > .3)
    fold(B, f, z, [(0, 0), (1, 0)], [(0, 0), (1, -7), (171, 0)], lambda V: up(V) * step((V[:, 2] + 985) / 90) * step((-60 - V[:, 2]) / 420), along=(0, 1, 0), band=lambda V: np.interp(V[:, 2], W[:, 0], W[:, 1]))


def brow(B):
    """Sharp edge across the nose, over the grille and the side vents, with a face turned down under it; it runs out in front of the wheel arch."""
    F = B.cam['F']; k = px(F, (700, 540, -780), 1); L = np.array(spline([(40, 344.5), (84, 343), (110, 341), (160, 336.8), (200, 331.5), (260, 324), (320, 316), (370, 308.5), (400, 302.5), (444, 293), (470, 287)], 5), float)
    ok = lambda V: (V[:, 2] < -330) & (V[:, 1] > 380) & (V[:, 1] < 720); f = lambda m: np.where(ok(m.V), (F(m.V)[:, 1] - np.interp(F(m.V)[:, 0], L[:, 0], L[:, 1])) / k, 999.)
    z = lambda m: ok(m.centers()) & (m.N[m.F].mean(1) @ norm(np.array([.4, .2, -1.])) > .05)
    fold(B, f, z, [(0, 5), (40, 2), (110, 0)], [(0, 5), (1, -7), (60, 0)], lambda V: ok(V) * step((452 - F(V)[:, 0]) / 90), band=lambda V: np.interp(F(V)[:, 0], [84, 145, 180, 300, 360, 400, 444], [32, 27, 22, 22, 14, 9, 5]))


def nose(B, c):
    """Centre grille between the two painted fangs, side vents with fine slats and a winglet, splitter."""
    F = B.cam['F']; fz = B.zone((.2, 0, -1), -.1, (-1, 960, 60, 560, -1200, -470)); a, _ = B.opening(B.region('front', soft(GRILLE, 6, (0, 14, 15, 16))), fz, 90, size=30, wall_color=(8, 8, 9), paint_lip=8, direction=(0, 0, 1)); w = B.parts['Body'].pop(); B.put('Body', w.keep(w.centers()[:, 1] > 205)); a = a.keep(a.centers()[:, 1] > 205); B.put('Trim', a.inset(80), color=(5, 5, 6))
    f = lambda m: m.V[:, 1] - np.interp(m.V[:, 0], [0, 330, 420, 520], [352, 352, 372, 420]); m = a.inset(32); lo, hi, _, eh = cut(m, f, size=40); hi = hi.keep(hi.centers()[:, 0] < 430); B.put('Trim', hi, wall(hi, B.rim(hi), 40, direction=(0, 0, 1)), color=CARBON); B.keep('Trim', comb(lo.keep(lo.centers()[:, 1] > 222), 92, 6, 14, squash=.36, color=(24, 24, 26)))
    B.put('Trim', sweep([(-0, 232, -950), (200, 234, -940), (330, 238, -922), (376, 242, -905)], [(-60, -5), (0, -9), (6, 0), (0, 7), (-60, 9)], up=(0, 1, 0)), color=(26, 26, 28))
    a, _ = B.opening(B.region('F', soft(VENT, 1.6)), B.zone((.5, 0, -1), -.05, (440, 960, 200, 560, -960, -420)), 110, size=22, wall_color=(15, 15, 16), paint_lip=7); B.put('Trim', a.inset(105), color=(6, 6, 7)); duct = [(354, 326), (372, 326), (384, 336), (424, 400), (420, 410), (396, 418), (383, 417), (387, 395), (377, 362), (365, 340)]; d, rest, ed, er = cut(a.inset(16), B.region('F', duct), size=20); B.put('Trim', d, wall(d, ed, 60), color=(21, 21, 23))
    B.keep('Trim', *slats(rest.inset(13), np.arange(272, 505, 12.5), 4.2)); B.keep('Trim', comb(rest.inset(8), 120, 7, 12, squash=.42, color=(22, 22, 24))); B.put('Trim', rest.inset(44), color=(5, 5, 6))
    W = np.array([(538, 412, -876), (618, 420, -839), (690, 428, -803), (760, 435, -766), (830, 442, -722), (880, 449, -668)], float); B.put('Trim', sweep(spline(W, 3), [(-46, -3), (8, -5), (18, 0), (8, 5), (-46, 4)], up=(0, 1, 0), scale=np.interp(np.linspace(0, 1, 16), [0, .15, .75, 1], [.5, 1.1, .7, .1])), color=(30, 30, 32))


def skirts(B, c):
    """Black lower edge all round and the splitter in two steps; returns the surface of the rear panel."""
    f = below(c); edge = lambda m: f(m) - 3.5 + np.interp(m.V[:, 2], [1840, 2340, 2345], [0, 66, 400]); a, ea, b, eb = B.take(edge, None, size=40); B.put('Trim', wall(B.shell, eb, 10), color=DARK); B.put('Trim', a.keep(a.centers()[:, 2] > -400).inset(3), color=(20, 20, 22))
    P = c.band[1][:c.nf + 3].copy(); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, s[-1], 40); U = np.stack([np.interp(t, s, P[:, i]) for i in range(3)], 1); d = np.gradient(U, axis=0); o = norm(np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1)); o = np.where((o[:, :1] * U[:, :1] - o[:, 2:] * 300) < 0, -o, o); o[0] = (0, 0, -1); e = np.interp(U[:, 0], [0, 380, 470, 900], [26, 22, 12, 9])[:, None]; y = np.array([0, 1., 0])
    rows = [U - o * 30 - y * 4, U - o * 4 - y * 4, U + o * (e - 3) - y * 12, U + o * e - y * 17, U + o * (e - 1) - y * 27, U + o * (e - 8) - y * 31, U - o * 60 - y * 34]; B.put('Trim', grid(np.array(rows), (25, 25, 27), hard=34, toward=(300, 160, -4000)))
    s = B.on(166, [400, 520, 900, 1400, 1800, 2050], [-8, 0, 2, 2, 0, -20]); B.put('Trim', blade(s, 30, 14), color=(18, 18, 20))


def ledge(B, c):
    """Sharp crease over the black rear panel: a narrow face turned down, the bumper falls back in above it."""
    f = below(c, 3); z = B.zone((.3, 0, 1), -.05, (-1, 960, 440, 760, 3140, 3800)); q = lambda m: f(m) - 26; m = refine(weld(join(*cut(B.shell, q, size=24, where=z)[:2])), lambda m: np.abs(q(m)) - 4, 16, reach=24, where=z).copy(); ok = (m.V[:, 2] > 3120) & (m.N[:, 2] > -.1); d = q(m); w = step((m.V[:, 2] - 3140) / 90) * ok
    m.V += norm(m.N * (1, 0, 1)) * (w * np.interp(d, [-27, -26, 0, 14, 60, 150], [0, 0, 10, 4, -3, 0]))[:, None]; g = Mesh(m.V, m.F); near = ok & (np.abs(d) < 170); m.N[near] = g.N[near]; m.N[m.V[:, 0] < .01, 0] = 0; m.N = norm(m.N); B.shell = m; B.base = m.copy()


def basin(B, outer, inner, where, depth, size=24):
    """Hollow with sloping sides: from the outline `outer` (field) the body falls to the outline `inner`, `depth`(V) mm deep there. The floor comes back, still in body colour."""
    a, ea, b, eb = B.take(outer, where, size); floor, ring, _, _ = cut(a, inner, size=size); ring = refine(ring, lambda m: np.zeros(len(m.V)), size, reach=1e9)
    def d(V, M): o, i = np.clip(-outer(M), 0, None), np.clip(inner(M), 0, None); return depth(V) * o / np.maximum(o + i, 1e-6)
    r = press(ring, lambda V: d(V, ring)); B.put('Body', Mesh(r.V, r.F)); f = press(floor, depth); return f


def tail(B, c):
    """Lamps with two glowing hooks, meshed outlets in a scooped corner, plate hollow, black panel with the diffuser and four pipes."""
    ledge(B, c); T = B.cam['T']; rz = B.zone((.5, .1, 1), -.05, (-1, 960, 150, 1010, 3040, 3800)); L = soft([(339.5, 1087.5), (360, 1075.2), (413.8, 1087), (470, 1097.5), (542.5, 1108.8), (612.5, 1116), (677.5, 1122.5), (679.5, 1127), (660, 1147.5), (682.5, 1182.5), (680, 1186), (605, 1183), (565, 1180.2), (490, 1175.5), (415, 1168), (386, 1161), (360, 1127.5), (342.5, 1097.5)], 2, (0, 8)); z = lambda *P: [(330 + x / 4, 1060 + y / 4) for x, y in P]
    a, _ = B.opening(B.region('T', L), rz, 44, size=20, wall_color=GLOSS); B.put('Trim', a.inset(34), color=(13, 13, 15)); s = refine(a.inset(2), lambda m: np.zeros(len(m.V)), 30, reach=1e9)
    def piece(P, d, part, color=None, deep=16, r=1.0, size=12): l, _, el, _ = cut(s.inset(d), B.region('T', rounded(np.array(P, float), r)), size=size); B.put(part, l, wall(l, el, deep), color=color)
    piece(z((150, 205), (232, 140), (322, 118), (312, 160), (262, 195), (276, 250), (345, 305), (412, 328), (600, 362), (816, 404), (840, 440), (832, 470), (500, 440), (400, 410), (270, 366), (200, 285)), 4, 'TailR', deep=22); piece(z((780, 278), (888, 212), (948, 202), (922, 236), (856, 280), (884, 332), (960, 374), (1100, 394), (1290, 424), (1350, 440), (1360, 472), (1100, 465), (900, 434), (838, 380)), 4, 'BrakeR', deep=22)
    piece(z((372, 178), (398, 136), (560, 158), (800, 192), (722, 226), (560, 208)), 12, 'IndicatorRR', r=.6); piece(z((985, 212), (1100, 224), (1236, 244), (1206, 290), (1090, 276), (968, 252)), 12, 'ReverseR', r=.6); piece(z((58, 112), (124, 76), (320, 112), (232, 128), (140, 190), (118, 180)), 3, 'Trim', (30, 31, 35), deep=8); piece(z((52, 130), (112, 196), (136, 212), (190, 296), (225, 350), (180, 312), (120, 246)), 5, 'Trim', (74, 12, 15), deep=8)
    # outlets: the corner is scooped towards the mesh
    M, S = z((245, 540), (400, 550), (620, 565), (645, 580), (750, 750), (770, 815), (755, 850), (640, 880), (400, 920), (270, 933), (180, 920), (205, 770)), z((203, 512), (280, 505), (650, 533), (1200, 579), (1080, 606), (980, 642), (922, 700), (900, 790), (878, 848), (822, 876), (540, 905), (300, 938), (128, 926), (170, 740))
    m = basin(B, B.region('T', soft(S, 3, (0, 3, 12))), B.region('T', soft(M, 3)), rz, lambda V: np.full(len(V), 30.)); B.put('Trim', wall(m.inset(1), B.rim(m), 48, direction=(-.2, 0, -1)), color=(12, 12, 13)); B.put('Trim', m.moved((-9, 0, -46)), color=(5, 5, 6)); B.keep('Trim', comb(m.inset(7), 74, 7, 14, squash=.36, color=(30, 30, 33)))
    # plate hollow, deepest under its upper edge
    H = [(-80, 834), (262, 834), (352, 757), (262, 624), (-80, 612)]; f = lambda g: B.region('rear', soft(H, 8), g); B.put('Body', (lambda m: Mesh(m.V, m.F))(basin(B, f(0), f(-30), B.zone((0, 0, 1), .1, (-1, 420, 560, 880, 3360, 3700)), lambda V: np.interp(V[:, 1], [612, 645, 800, 834], [20, 32, 52, 56]))))
    # slot of the third brake lamp under the spoiler
    a, _ = B.opening(B.region('rear', soft([(-20, 916), (225, 912), (240, 906), (225, 900), (-20, 902)], 4, (0, 4))), B.zone((0, 0, 1), .0, (-1, 300, 880, 940, 3400, 3700)), 14, size=22, wall_color=GLOSS); B.put('BrakeR', a.inset(11))
    panel(B, c)


def panel(B, c):
    """Black lower rear: band under the paint edge, housings for two flat pipes a side, sunk centre with its lip between two slanted walls."""
    T = B.cam['T']; e = below(c, 3); right = lambda m: sd_poly(T(m.V), np.array([(381.4, 1332.8), (375.8, 1338.9), (366, 1361), (357.8, 1383.3), (352.8, 1422), (351, 1446), (349, 1700), (1400, 1700), (1400, 1100), (383, 1100)])) / .6
    a, ea, b, eb = B.take(lambda m: np.maximum(e(m) + 2, right(m)), B.zone((.3, 0, 1), -.2, (-1, 960, 60, 600, 3130, 3900)), 30); B.put('Trim', wall(b, eb, 16), color=DARK); a = refine(a.inset(5), lambda m: np.zeros(len(m.V)), 45, reach=1e9); edges = lambda m: np.array([e for e in B.rim(m) if m.V[list(e), 0].max() > 1])
    band, a, eb, _ = cut(a, lambda m: np.interp(m.V[:, 0], [0, 520, 700, 860], [412, 412, 400, 390]) - m.V[:, 1], size=30); B.put('Trim', band, wall(band, eb, 9), color=(23, 23, 25)); a = a.inset(8)
    foot = lambda m: np.interp(m.V[:, 0], [0, 560, 604, 690, 800, 900], [215, 212, 218, 242, 256, 262]) - m.V[:, 1]; a, _, _, _ = cut(a, foot, size=30); B.put('Trim', wall(a, edges(a), 40, direction=(0, 0, -1)), color=(12, 12, 13))
    mid, a, _, ea = cut(a, B.region('rear', soft([(-20, 409), (486, 409), (606, 246), (606, 150), (-20, 150)], 5, (0, 3, 4))), size=26); B.put('Trim', wall(a, ea, 60, direction=(0, 0, -1)), color=(20, 20, 22)); hole, a, _, ea = cut(a, B.region('rear', soft([(604, 296), (606, 372), (640, 386), (822, 386), (838, 362), (838, 316), (800, 308)], 8)), size=22); B.put('Trim', wall(a, ea, 90, direction=(0, 0, -1)), hole.inset(86), color=(7, 7, 8)); B.put('Trim', a, color=(23, 23, 25))
    lip = lambda x: np.interp(x, [0, 132, 250, 340, 520, 620], [332, 332, 288, 286, 272, 262]); up, lo, _, el = cut(mid, lambda m: lip(m.V[:, 0]) - m.V[:, 1], size=30); B.put('Trim', up.moved((0, 0, -26)), color=(16, 16, 18)); lo = lo.moved((0, 0, -8)); B.put('Trim', lo, wall(lo, el, 20, direction=(0, 0, -1)), color=(21, 21, 23)); B.put('Trim', wall(lo, edges(lo), 60, direction=(0, 0, -1)), color=(12, 12, 13))
    for x, zc, w in ((768, 3362, 98), (655, 3414, 98)): pipe(B, x, 338, zc, w)


def pipe(B, x, y, z, w, h=76):
    """Rectangular tail pipe with a rolled edge, dark inside."""
    q = rounded([(-w * .5, h * .5), (w * .46, h * .5), (w * .5, -h * .1), (w * .36, -h * .5), (-w * .42, -h * .5), (-w * .5, -h * .3)], 13, 3); n = len(q); R = [np.c_[(x, y) + q * k, np.full(n, z + d) + q[:, 1] * .2] for k, d in ((.96, -150), (1.0, 0), (.985, 6), (.93, 5), (.89, -14), (.88, -110))]; G = np.array(R)[:, list(range(n)) + [0]]; m = grid(G[:3], hard=40); c = np.array([x, y]); m = m if (m.N[:, :2] * (m.V[:, :2] - c)).sum() > 0 else m.flipped(); B.put('Metal', m, color=(142, 143, 148))
    m = grid(G[2:], hard=40); m = m if (m.N[:, :2] * (m.V[:, :2] - c)).sum() < 0 else m.flipped(); f = m.centers()[:, 2] > z - 26; B.put('Metal', m.keep(f), color=(142, 143, 148)); B.put('Trim', m.keep(~f), color=(9, 9, 10)); e = R[-1]; d = Mesh(np.r_[[e.mean(0)], e], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Trim', d if d.N[0, 2] > 0 else d.flipped(), color=(3, 3, 4))


def spoiler(B, c):
    """Low black blade along the edge of the deck; its ends fold down over the corner beside the lamps."""
    P = c.band[7][-c.nf - 2:][::-1]; P = np.array(spline(np.r_[P[1:4][::-1] * (-1, 1, 1), P], 6)); P = P[P[:, 0] >= 0]; P[0, 0] = 0; P = P[P[:, 0] < 742]; s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; t = np.linspace(0, s[-1], 26); E = np.stack([np.interp(t, s, P[:, i]) for i in range(3)], 1); d = np.gradient(E, axis=0); o = norm(np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1)); o *= np.where(o[:, 2:] < 0, -1, 1); o[0] = (0, 0, 1); y = np.array([0, 1., 0])
    h = np.interp(E[:, 0], [0, 600, 742], [10, 10, 8])[:, None]; w = np.interp(E[:, 0], [0, 600, 742], [31, 31, 24])[:, None]; rows = [E - o * 14 - y * 10, E - o * 7 + y * 2, E + o * w * .3 + y * h, E + o * w + y * (h - 1), E + o * (w + 3) + y * (h - 6), E + o * (w - 1) - y * 15, E + o * (w - 6) - y * 17, E + o * (w - 9) - y * 27, E - o * 6 - y * 38]; B.put('Trim', grid(np.array(rows), (22, 22, 24), hard=30, toward=(0, 1500, 5000)))
    z = B.zone((.4, .3, 1), .0, (600, 860, 860, 1010, 3080, 3420)); a, _, ea, _ = cut(B.base, B.region('T', rounded([(399, 1029.5), (405, 1043), (417, 1071), (423, 1076), (437, 1076), (443, 1070), (446, 1062), (450, 1053), (480, 1057), (482, 1036), (430, 1029)], 1)), size=20, where=z); a = a.inset(-11); B.put('Trim', a, wall(a, ea, 14), color=(22, 22, 24))


def wing_mirror(B):
    """Black mirror on a flat arm from the corner of the door: wedge that sweeps back to its outer tip, glass to the rear."""
    G = np.array([(1003, 990), (1026, 986), (1052, 955), (1072, 926), (1050, 867), (986, 863), (934, 857), (905, 884), (886, 916), (888, 968), (905, 978), (950, 986)], float); c = np.array([960., 925]); n = len(G); ring = lambda k, z, dx, dy, lean: np.c_[c + (G - c) * k + (dx, dy), z + (G[:, 0] - c[0]) * lean]
    R = [ring((.95, .95), 788, 0, 0, .06), ring((1, 1), 784, 0, 0, .06), ring((.98, .98), 752, -6, 0, .20), ring((.90, .88), 716, -28, -2, .34), ring((.70, .66), 690, -56, -6, .42), ring((.30, .30), 676, -74, -8, .42)]; q = list(range(n)) + [0]; m = grid(np.array(R)[:, q], hard=36); v = m.V - np.r_[c, 740]; m = m if (m.N * v).sum() > 0 else m.flipped(); B.put('Trim', m, color=GLOSS)
    e = R[-1]; d = Mesh(np.r_[[e.mean(0) - (0, 0, 2)], e], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Trim', d if d.N[0, 2] < 0 else d.flipped(), color=GLOSS); e = ring((.9, .9), 783, 0, 0, .06); d = grid(np.array([R[0], e])[:, q]); B.put('Trim', d if d.N[:, 2].sum() > 0 else d.flipped(), color=GLOSS); d = Mesh(np.r_[[e.mean(0)], e], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Metal', d if d.N[0, 2] > 0 else d.flipped(), color=(120, 134, 150))
    A = [(772, 832, 596), (830, 846, 640), (900, 858, 700), (962, 872, 738)]; B.put('Trim', sweep(spline(A, 4), [(-62, -9), (52, -8), (60, 2), (46, 12), (-54, 12), (-68, 2)], up=(0, 1, 0), scale=np.interp(np.linspace(0, 1, 13), [0, .5, 1], [1.0, .92, .8])), color=GLOSS)


def wheels():
    """Modelled as right-hand wheels: hub centre at the origin, outer face towards +x."""
    out = {}
    for n, r, w, rim in (('Wheel', 327, 245, 251), ('Rear', 345, 305, 264)): ty = tyre(r, w, rim, 40); ri, cap = split_wheel(rim, w * .9); d, c = stopper(rim, *((0, 33) if n == 'Wheel' else (180, 25))); out[n + 'Tire'], out[n + 'Rim'], out[n + 'Disc'], out[n + 'Caliper'] = [m.moved((w / 2, 0, 0)) for m in (ty, ri, d, join(c, cap))]
    return out


def stopper(rim, angle, half):
    """Disc and a caliper that is slimmer and darker than the kit's: the photos show it mostly behind the spokes."""
    d, _ = brake(rim, disc=.74); r = rim * .74; q = np.radians(np.linspace(-half, half, 7)); P = [(-94, r * .87 * np.sin(t), r * .87 * np.cos(t)) for t in q]
    return d.color(rgb((92, 93, 97))), sweep(P, [(-r * .15, -30), (r * .13, -30), (r * .13, 20), (r * .07, 28), (-r * .11, 28), (-r * .15, 20)], up=(1, 0, 0)).transform(rot('x', angle)).color(rgb((132, 12, 15)))


def split_wheel(rim, width, n=5, bevel=(.022, 7), thick=34, size=13):
    """Five spokes that split close to the hub into two slender arms; thin polished edge, bare nuts. One fifth is cut, then repeated."""
    gap = [(.968, 8.4), (.80, 8.5), (.62, 9.6), (.50, 11.6), (.41, 15.0), (.345, 22.0), (.32, 36.)]; gap += [(r, 72 - a) for r, a in gap[-2::-1]]; fork = [(.968, 3.9), (.80, 4.0), (.62, 4.3), (.50, 4.6), (.40, 4.4), (.345, 2.8), (.33, 0)]; fork += [(r, -a) for r, a in fork[-2::-1]]
    R = rim - 12; st = 2 * np.pi / n; pr = np.array([(1, 5), (.9, 8), (.70, 18), (.50, 32), (.34, 42), (.24, 44), (.10, 44)], float); r = np.linspace(1, .10, 16); d = np.interp(-r, -pr[:, 0], pr[:, 1]); disc = lathe(np.stack([-d, r * R], 1), n * 11); disc = disc if disc.N[:, 0].mean() > 0 else disc.flipped(); c = disc.centers(); an = np.arctan2(c[:, 2], c[:, 1]); disc = disc.keep((an > 0) & (an < st))
    P = [np.array([(q * R * np.cos(np.radians(a) + t), q * R * np.sin(np.radians(a) + t)) for q, a in w]) for w, t in ((gap, 0), (fork, 0), (fork, st))]; f = lambda m: np.min([sd_poly(m.V[:, 1:], p) for p in P], 0); b = bevel[0] * R; ring, face, _, _ = cut(disc, lambda m: f(m) - b, size=size); _, ring, _, e = cut(ring, f, size=size)
    V = ring.V.copy(); V[:, 0] -= np.clip(1 - f(ring) / b, 0, 1) * bevel[1]; edge = Mesh(V, ring.F); one = join(face, edge, wall(edge, e, thick, direction=(-1, 0, 0))); m = join(rim_barrel(rim, width), *[one.transform(rot('x', np.degrees(k * st))) for k in range(n)]); m.C = None
    nuts = [lathe([(-46, 13), (-30, 12), (-25, 8), (-24, .5)], 8).moved((0, R * .215 * np.cos(a), R * .215 * np.sin(a))).color(rgb((150, 152, 158))) for a in np.radians(np.arange(5) * 72 + 36)]; lip = lathe([(-3, R - 1), (1.6, R + 3), (1.6, R + 11), (-1, R + 14)], 48).color(rgb((176, 178, 184))); lip = lip if lip.N[:, 0].mean() > 0 else lip.flipped()
    return m, join(lathe([(-46, .125 * R), (-34, .125 * R), (-29, .105 * R), (-29, .5)], 22).color(rgb((30, 31, 34))), lip, *nuts)


def build(levels=2):
    c = cage(); B = Builder(c.surface(levels, shape=shape)); B.cam = cameras(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'stingray_cams.json'))
    presses(B); brow(B); arches(B); glassy = glasshouse(B); seams(B); fuel(B); engine(B); sides(B); lamps(B); nose(B, c); tail(B, c); skirts(B, c); spoiler(B, c); wing_mirror(B); plates(B, (0, 330, -1010), rot('x', 4) @ rot('y', 180), (0, 694, 3510), rot('x', 4))
    u = Mesh([(-480, 182, -700), (480, 182, -700), (560, 150, 440), (800, 160, 440), (800, 175, 2300), (560, 185, 2300), (600, 200, 3380), (-600, 200, 3380), (-560, 185, 2300), (-800, 175, 2300), (-800, 160, 440), (-560, 150, 440)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); u = u if u.N[0, 1] < 0 else u.flipped(); B.whole['Trim_under'] = u.color(rgb(DARK))
    base = B.base.copy(); k = dict(dash_top=828, dash_z1=742); c = Cabin(kit=manta, driver=-372, wheel_at=(764, 872), wheel_tilt=21., wheel_r=176, dash_z0=262, dash_half=745, door_x=768, belt=838, sill=300, seat_y=368, seat_z=1240, seat_w=510, seat_x=372, back=23., head=1088, floor=200, tunnel_w=300, console_y=520, lever_at=manta.lever(k), rear_seat=False, rear_z=1690, cowl=(10, 190), cluster=(288, 108), screen=(206, 124),
              accent=(128, 18, 22), seat_color=(30, 30, 32), seat_mid=(128, 18, 22), trim=(40, 40, 43), bright=(176, 178, 183), bolster=1.15, line_from=842, line_z=60, line_to=1990, pillars=24, lining_error=2.2, visor=(4, 127, 128, 86, 8), **k)
    parts, B.empties = interior(c, base, glassy, header=(1143, 905), doors=(420, 1640), end=1760); B.whole.update(parts); B.cabin = c
    B.empties |= {'LightbarMount': ((0, lookup(B.base, 0, 1500)[1], 1500), (0, 1, 0)), 'ExhaustL': ((-712, 328, 3440), (0, 0, 1)), 'ExhaustR': ((712, 328, 3440), (0, 0, 1)), 'SpoilerMount': (tuple(lookup(B.base, 0, 3480)), (0, 1, 0)), 'PushbarMount': ((0, 330, -1010), (0, 0, -1))}
    B.wheels = wheels(); return B


RED_SIGNALS = True
SLIM = {**{n: dict(error=1.5, bend=4) for n in ('Body', 'Body_door')}, 'Body_hood': dict(error=1.5, bend=5), 'Trim': dict(error=3.3, angle=28), 'Interior': dict(error=1.55), 'WheelTire': 1.6, 'RearTire': 1.6, 'Metal': dict(error=1.6), 'HeadR': 1.6, 'WheelRim': 2, 'RearRim': 2}   # triangle reduction
AXLES = {'F': (1649 / 2, 327, 0), 'R': (1587 / 2, 345, WB)}
