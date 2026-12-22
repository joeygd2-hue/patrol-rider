"""`outrider`: shape of the Ford Explorer (2020 generation) as police utility. Numbers in mm, read from four solved reference photos."""
import numpy as np
from cage import Cage

WB, LENGTH, WIDTH, HEIGHT = 3025, 5050, 2004, 1763
RED_SIGNALS = True   # rear turn signals sit behind the red lens
TYRE, TW = 376, 255

STA = [-622, -548, -470, -330, 0, 300, 480, 640, 900, 1300, 1780, 2250, 2600, 2820, 3025, 3280, 3500, 3730, 3900, 4010]
ROWS = [
    [(-622, 700, 262), (-470, 840, 258), (0, 860, 250), (3025, 860, 262), (3730, 800, 305), (4010, 680, 345, 10)],
    [(-622, 800, 285, 20), (-548, 905, 275, 5), (-470, 950, 268), (-330, 960, 268), (0, 962, 276), (480, 950, 284), (640, 945, 290), (1750, 955, 294), (2400, 950, 299), (3025, 955, 304), (3500, 900, 310), (3730, 880, 325), (3900, 838, 345), (4010, 755, 358, 0)],
    [(-622, 814, 345), (-548, 928, 338), (-470, 974, 335), (-330, 990, 340), (0, 995, 350), (640, 978, 366), (1750, 1000, 368), (2400, 985, 374), (3025, 985, 384), (3500, 936, 398), (3730, 912, 412), (3900, 872, 424, 10), (4010, 784, 430, 25)],
    [(-622, 821, 402), (-548, 936, 398), (-470, 979, 399), (-330, 997, 408), (0, 1002, 424), (640, 984, 426), (1000, 993, 446), (1750, 998, 454), (2250, 1000, 460), (3025, 990, 466), (3500, 954, 505), (3730, 922, 515), (3900, 884, 522, 10), (4010, 794, 528, 35)],
    [(-622, 822, 510), (-548, 924, 506), (-470, 972, 508), (-330, 996, 541), (0, 1003, 596), (640, 992, 594), (1200, 1000, 598), (1753, 1004, 600), (2400, 1000, 606), (3025, 994, 616), (3500, 954, 612), (3730, 920, 610), (3932, 912, 619), (4010, 800, 621, 35)],
    [(-622, 818, 618), (-548, 918, 627), (-470, 966, 648), (-330, 992, 703), (0, 1000, 760), (640, 990, 743), (1750, 988, 763), (2400, 994, 773), (3025, 1000, 788), (3500, 952, 783), (3730, 912, 776), (3900, 884, 772, 10), (4010, 790, 769, 25)],
    [(-622, 791, 722, -5), (-548, 890, 742), (-470, 944, 772), (-330, 978, 838), (0, 988, 940), (640, 988, 908), (1750, 984, 938), (2450, 994, 952), (3025, 994, 964), (3280, 974, 948), (3500, 948, 936), (3730, 900, 922), (3900, 852, 916), (4010, 742, 910, -5)],
    [(-622, 700, 835, -5), (-548, 815, 850, 5), (-470, 888, 872, 5), (-330, 954, 920), (0, 968, 1015), (640, 980, 1024), (1780, 980, 1058), (2450, 975, 1072), (2900, 955, 1090), (3280, 925, 1092), (3500, 897, 1080), (3730, 874, 1066), (3900, 818, 1056), (4010, 704, 1051)],
    [(-622, 645, 935), (-548, 752, 940, 5), (-470, 838, 945, 10), (-330, 922, 962), (0, 942, 1046), (640, 950, 1090), (1780, 952, 1145), (2450, 946, 1160), (2900, 925, 1165), (3280, 892, 1167), (3500, 866, 1165), (3730, 834, 1163), (3900, 772, 1168), (4010, 695, 1172)],
    [(-622, 600, 1024, 45), (-548, 705, 1035, 45), (-470, 800, 1046, 45), (-330, 848, 1056, 40), (0, 876, 1080), (300, 880, 1110), (640, 885, 1150), (900, 893, 1163), (1300, 902, 1184), (1800, 908, 1207), (2250, 903, 1224), (2713, 889, 1236), (3025, 862, 1245), (3296, 841, 1248), (3500, 808, 1252), (3747, 768, 1256), (3897, 715, 1262), (4010, 692, 1262, -90)],
]
FRONT = [
    [(0, 250, -700), (230, 250, -695), (450, 250, -672), (580, 258, -648)],
    [(0, 285, -793), (230, 285, -780), (460, 285, -732), (650, 285, -678)],
    [(0, 345, -838), (235, 345, -824), (475, 345, -773), (668, 345, -714)],
    [(0, 410, -838), (235, 410, -823), (478, 408, -770), (675, 405, -711)],
    [(0, 510, -836), (235, 510, -820), (480, 510, -768), (678, 510, -711)],
    [(0, 616, -836), (232, 616, -820), (476, 616, -765), (670, 617, -708)],
    [(0, 722, -826), (222, 722, -812), (450, 722, -752), (642, 722, -693)],
    [(0, 832, -792), (192, 832, -782), (384, 832, -744), (555, 834, -694)],
    [(0, 930, -760), (175, 930, -752), (350, 930, -723), (505, 932, -680)],
    [(0, 1018, -740), (155, 1018, -732), (310, 1018, -705), (462, 1020, -646)],
]
REAR = [
    [(0, 345, 3980), (230, 345, 3978), (450, 345, 3970), (580, 345, 3960)],
    [(0, 358, 4080), (230, 358, 4074), (440, 358, 4052), (625, 358, 4012)],
    [(0, 432, 4178), (230, 432, 4172), (445, 432, 4146), (632, 431, 4104)],
    [(0, 530, 4204), (230, 530, 4197), (448, 530, 4170), (637, 529, 4128)],
    [(0, 624, 4202), (230, 624, 4196), (448, 623, 4168), (639, 622, 4126)],
    [(0, 770, 4132), (225, 770, 4126), (442, 770, 4104), (638, 770, 4070)],
    [(0, 910, 4100), (215, 910, 4094), (420, 910, 4074), (595, 910, 4043)],
    [(0, 1050, 4090), (212, 1050, 4084), (415, 1050, 4066), (582, 1050, 4038)],
    [(0, 1180, 4096), (212, 1180, 4090), (415, 1178, 4068), (582, 1175, 4034)],
    [(0, 1278, 4048), (212, 1277, 4043), (415, 1274, 4020), (582, 1268, 3978)],
]
TOP = [
    [(520, 1056, -560), (350, 1068, -625), (175, 1072, -660), (0, 1072, -670)],
    [(610, 1084, -420), (405, 1108, -470), (200, 1114, -500), (0, 1112, -508)],
    [(660, 1106, -250), (438, 1138, -280), (219, 1148, -295), (0, 1147, -300)],
    [(698, 1126, 0), (463, 1164, -10), (231, 1175, -15), (0, 1174, -18)],
    [(714, 1146, 270), (475, 1180, 230), (237, 1192, 205), (0, 1192, 195)],
    [(765, 1156, 450), (505, 1184, 405), (245, 1198, 385), (0, 1200, 375)],
    [(822, 1162, 585), (545, 1190, 510), (270, 1206, 468), (0, 1210, 455)],
    [(766, 1385, 893), (510, 1412, 827), (255, 1425, 788), (0, 1428, 775)],
    [(700, 1612, 1290), (468, 1634, 1218), (233, 1646, 1193), (0, 1650, 1185)],
    [(672, 1660, 1780), (455, 1706, 1780), (230, 1730, 1780), (0, 1738, 1780)],
    [(664, 1664, 2250), (450, 1710, 2250), (228, 1733, 2250), (0, 1740, 2250)],
    [(660, 1660, 2600), (446, 1707, 2600), (226, 1730, 2600), (0, 1738, 2600)],
    [(655, 1655, 2820), (443, 1700, 2820), (224, 1723, 2820), (0, 1731, 2820)],
    [(650, 1650, 3025), (440, 1693, 3025), (223, 1715, 3025), (0, 1723, 3025)],
    [(644, 1642, 3280), (435, 1680, 3285), (220, 1702, 3290), (0, 1709, 3290)],
    [(640, 1630, 3480), (430, 1666, 3500), (218, 1687, 3510), (0, 1694, 3512)],
    [(636, 1602, 3605), (430, 1638, 3642), (216, 1654, 3664), (0, 1660, 3671)],
    [(674, 1438, 3765), (455, 1446, 3838), (228, 1450, 3872), (0, 1451, 3882)],
]


def cage():
    return Cage(STA, ROWS, FRONT, REAR, TOP,
                crease_rows=[(1, 'F', 'R', 1.5), (9, 'F', 2, 1.0), (4, 5, 13, .7), (9, 7, 17, .6), (4, 16, 'R', 1.4), (9, 18, 'R', .6)],
                crease_cols=[(0, 7, 9, .9), (0, 9, 17, .5)], crease_sta=[(7, 0, 3, 1.4), (9, 0, 3, .5), (17, 0, 3, 2.0)], crease_vert=[('f', 2, 6, .5)])


def shape(V, N):
    """Curved side glass between the belt and the roof rail; hollow around the rear plate."""
    W = V.copy(); x, y, z = np.abs(V[:, 0]), V[:, 1], V[:, 2]; t = lambda a, b, q: np.clip((q - a) / (b - a), 0, 1); s = lambda a, b, q: t(a, b, q) ** 2 * (3 - 2 * t(a, b, q))
    k = np.sin(np.pi * t(1215, 1640, y)) * s(.35, .7, np.abs(N[:, 0])) * s(820, 1300, z) * s(3560, 3200, z); W[:, 0] += np.sign(V[:, 0]) * 16 * k
    W[:, 2] -= 24 * s(3950, 4000, z) * s(1096, 1064, y) * s(800, 900, y) * s(330 + (1090 - y) * .35, 250 + (1090 - y) * .35, x); return W   # number plate recess in the tailgate


# ---------------------------------------------------------------- details
import json, os
from kit import DARK, GLOSS, Builder, Photo, bars, box_mirror, brake, oval_wheel, rgb, strip, tyre
from photofit import hit
from surf import Mesh, box, cut, facet, join, lathe, norm, rot, rounded, spline, sweep, wall

PLASTIC, SILVER, LENS = (44, 45, 48), (176, 180, 186), (196, 202, 208)
# side outlines (z, y) in mm, triangulated from the five photos
FRAME = [(560, 1140), (645, 1154), (781, 1165), (968, 1180), (1142, 1190), (1315, 1198), (1512, 1205), (1683, 1210), (1840, 1213), (2021, 1218), (2262, 1227), (2489, 1234), (2620, 1236), (2712, 1238), (2748, 1254), (2774, 1289), (2764, 1318), (2731, 1366), (2685, 1431), (2626, 1507), (2579, 1567), (2540, 1613), (2524, 1640), (2500, 1690), (560, 1690)]
GLASS_F = [(905, 1190), (1142, 1196), (1315, 1203), (1512, 1210), (1702, 1216), (1712, 1300), (1724, 1430), (1740, 1545), (1744, 1588), (1700, 1597), (1604, 1598), (1479, 1594), (1405, 1584), (1330, 1560), (1230, 1502), (1122, 1436), (976, 1337), (925, 1296), (908, 1255)]
GLASS_R = [(1901, 1224), (1904, 1330), (1910, 1470), (1920, 1597), (2199, 1597), (2506, 1591), (2546, 1578), (2625, 1480), (2692, 1395), (2743, 1320), (2752, 1297), (2740, 1269), (2714, 1252), (2680, 1246), (2513, 1243), (2202, 1235)]
QUARTER = [(2823, 1573), (2936, 1494), (3049, 1399), (3161, 1305), (3205, 1271), (3251, 1254), (3309, 1248), (3450, 1250), (3628, 1254), (3754, 1257), (3880, 1262), (4000, 1264), (4000, 1557), (3609, 1558), (3495, 1561), (3235, 1567), (2999, 1571)]
DOORS = [(664, 268), (661, 377), (651, 427), (638, 556), (628, 700), (621, 849), (611, 958), (604, 1031), (608, 1090), (624, 1140), (680, 1168), (760, 1226), (850, 1290), (1024, 1409), (1208, 1525), (1330, 1598), (1390, 1622), (1477, 1630), (1665, 1632), (1888, 1633), (2137, 1631), (2383, 1627), (2506, 1623), (2604, 1617), (2630, 1602), (2688, 1545), (2746, 1482), (2805, 1415), (2863, 1355), (2903, 1306), (2919, 1258), (2920, 1192), (2909, 1105), (2892, 1012), (2872, 930), (2858, 870), (2848, 810), (2760, 700), (2560, 470), (2512, 430), (2505, 268)]
GAP = [(1900, 1680), (1846, 1626), (1834, 1520), (1822, 1420), (1812, 1310), (1802, 1207), (1792, 1172), (1772, 1130), (1759, 1080), (1751, 1030), (1747, 940), (1746, 810), (1749, 690), (1752, 540), (1753, 240)]
ARCH_F = [(-470, 200), (-459, 403), (-446, 509), (-395, 635), (-308, 747), (-192, 815), (-65, 843), (61, 841), (185, 811), (308, 738), (405, 641), (464, 531), (486, 425), (490, 200)]
ARCH_R = [(2524, 200), (2531, 475), (2569, 601), (2637, 712), (2732, 796), (2854, 841), (2989, 855), (3126, 842), (3250, 790), (3362, 700), (3432, 602), (3482, 512), (3492, 420), (3498, 200)]
RING_F = [(-552, 396), (-545, 493), (-520, 590), (-463, 690), (-375, 785), (-240, 876), (-105, 926), (12, 936), (140, 923), (284, 872), (400, 787), (495, 680), (546, 580), (574, 482), (584, 422)]
RING_R = [(2440, 468), (2486, 600), (2554, 725), (2650, 830), (2772, 913), (2894, 948), (3003, 954), (3125, 944), (3262, 900), (3387, 824), (3486, 719), (3551, 615), (3589, 518)]
SILL = [(480, 180), (480, 424), (634, 426), (686, 432), (757, 454), (844, 478), (983, 495), (1241, 511), (1496, 525), (1750, 536), (2001, 543), (2135, 545), (2202, 537), (2268, 513), (2335, 485), (2375, 474), (2600, 474), (2600, 180)]
STRIP = [(817, 416), (860, 426), (982, 440), (1325, 460), (1749, 473), (2085, 482), (2168, 477), (2240, 460), (2255, 442), (2235, 429), (1749, 418), (1325, 408), (981, 397), (859, 393), (822, 403)]
FUEL = [(3147, 1094), (3154, 1128), (3184, 1145), (3242, 1151), (3311, 1148), (3336, 1133), (3345, 1094), (3341, 1055), (3322, 1026), (3281, 1017), (3235, 1015), (3178, 1021), (3154, 1044)]
# seen from above (x, z)
SCREEN = [(-200, 464), (0, 458), (145, 462), (283, 474), (400, 490), (500, 507), (626, 526), (751, 556), (812, 574), (822, 600), (797, 680), (777, 814), (758, 951), (735, 1098), (704, 1220), (688, 1262), (668, 1228), (625, 1192), (507, 1166), (382, 1147), (274, 1126), (150, 1108), (0, 1099), (-200, 1112)]
HOOD = [(-200, -900), (808, -900), (808, -412), (797, -350), (790, -270), (787, -160), (791, 0), (798, 163), (813, 340), (827, 480), (826, 540), (800, 552), (751, 534), (626, 503), (500, 485), (400, 468), (283, 453), (145, 441), (0, 437), (-200, 443)]
f1 = lambda L: [(700 + x / 2.4, 290 + y / 2.4) for x, y in L]
r12 = lambda L: [(680 + x / 2.2, 80 + y / 2.2) for x, y in L]
r13 = lambda L: [(680 + x / 2.2, 320 + y / 2.2) for x, y in L]
# photo outlines: F front right, R rear left
HOODLINE = f1([(-200, 40), (100, 57), (240, 66), (400, 74), (550, 78), (633, 80), (720, 79), (900, 75), (1000, 71), (1080, 64), (1300, 40), (1300, -900), (-200, -900)])
LAMP = f1([(43, 58), (60, 52), (150, 60), (250, 65), (400, 72), (550, 75), (634, 80), (612, 140), (592, 190), (577, 213), (545, 223), (450, 209), (350, 198), (250, 183), (140, 166), (95, 151), (68, 130), (50, 100)])
AMBER = f1([(72, 112), (100, 108), (172, 112), (180, 128), (172, 160), (140, 158), (98, 144), (76, 126)])
MODULES = [([(790, 339.5), (841, 342.5), (837.5, 361), (827.5, 365.5), (795, 362.5)], [(794, 344), (811, 345), (810, 351), (794, 350)]), ([(865, 345), (912.5, 347.5), (909, 363), (900, 367), (869, 365.5)], [(868.5, 348.5), (886, 349.5), (885.5, 356), (869, 355)])]
GUIDE = f1([(58, 58), (150, 66), (250, 71), (400, 78), (550, 81), (628, 86), (618, 112), (540, 101), (400, 96), (250, 89), (150, 83), (74, 74)])
SHELF = f1([(250, 176), (350, 190), (450, 201), (545, 214), (575, 204), (590, 176), (450, 186), (350, 178), (250, 166)])
GRILLE = [(960, 321), (1000, 324), (1050, 322), (1100, 320), (1150, 316), (1162, 315), (1174, 322), (1184, 342), (1194, 364), (1196, 378), (1193, 402), (1185, 416), (1160, 421), (1120, 426), (1060, 431), (1010, 435), (990, 434), (968, 425), (940, 406), (915, 391), (897, 380.5), (918, 380), (934, 382), (944, 372), (953, 350)]
SLOT = [(1007, 454.5), (1050, 451.5), (1100, 447.5), (1140, 443), (1190, 436), (1190, 452), (1130, 461.5), (1080, 467), (1040, 470), (1013, 470), (1008.5, 463)]
FOG = [(850, 442), (857, 440), (880, 440.5), (915, 444), (940, 449), (958, 456), (970, 462), (972, 476), (955, 480), (944, 482), (936, 492), (926, 500), (915, 503), (850, 502.5), (848, 500), (847.5, 446)]
FOGBAR = [(880, 456), (958, 460), (972, 463), (974.5, 467), (974.5, 478), (962, 479.5), (880, 472)]
CLAD_F = [(740, 553), (773, 560), (805, 566), (900, 566), (938, 560), (960, 540), (985, 517), (1000, 512), (1050, 508), (1110, 500), (1185, 490), (1195, 500), (1205, 522), (1232, 512), (1320, 500), (1320, 800), (740, 800)]
INTAKE = [(953, 566), (962, 550), (976, 534), (992, 519), (1002, 515), (1050, 511), (1110, 503), (1185, 493), (1193, 501), (1204, 523), (1206, 529), (1190, 541), (1100, 559), (1030, 570), (985, 576), (965, 575)]
LIP = [(944, 569), (953, 570), (965, 579), (985, 580), (1030, 574), (1100, 563), (1190, 545), (1209, 531), (1214, 536), (1194, 557), (1100, 577), (1030, 588), (985, 594), (962, 592), (944, 577)]
CLAD_R = [(600, 536), *r13([(0, 478), (60, 480), (95, 468), (130, 440), (165, 427), (230, 420), (400, 405), (600, 385), (800, 358), (1000, 325), (1170, 290)]), (1300, 430), (1300, 800), (600, 800)]
TAIL = r12([(25, 485), (40, 480), (70, 477), (180, 470), (328, 465), (352, 474), (364, 491), (367, 540)]) + r13([(365, 60), (362, 126), (346, 165), (325, 177), (240, 172), (190, 150), (150, 100), (120, 45), (100, 28), (50, 20)]) + r12([(38, 540), (28, 505)])
REVERSE = r12([(262, 520), (300, 519), (354, 516), (356, 545)]) + r13([(354, 60), (352, 122), (340, 158), (326, 166), (266, 98), (262, 30)])
SIGNAL = r12([(135, 548), (245, 536)]) + r13([(248, 40), (250, 140), (205, 122), (165, 85)])
HATCH = r12([(118, 115), (133, 148), (160, 205), (215, 300), (265, 395), (280, 400), (305, 425), (322, 450), (332, 465), (354, 474), (365, 490), (368, 540)]) + r13([(366, 60), (363, 126), (347, 166), (333, 184), (344, 228), (374, 288), (408, 328), (440, 342), (520, 336), (640, 320), (780, 299), (900, 277), (1000, 260), (1100, 242)])
GRIP = r12([(555, 508), (572, 480), (590, 455), (620, 445), (800, 430), (960, 415), (960, 473), (840, 487), (720, 500), (610, 509), (580, 512)])
REFLECT = r13([(415, 437), (432, 410), (590, 390), (612, 408), (600, 414), (440, 434)])
DENT_F = [[(988, 592), (1012, 589), (1018, 598), (994, 601)], [(1053, 580), (1077, 577), (1082, 586), (1059, 589)]]
DENT_R = [[(872, 568), (900, 564), (905, 570), (897, 581), (870, 584)], [(922, 562), (962, 558), (966, 563), (957, 576), (918, 581)]]
SKID = r13([(350, 600), (368, 552), (385, 533), (440, 520), (560, 503), (640, 482), (682, 474), (690, 485), (700, 535), (900, 520), (1100, 480), (1100, 900), (300, 900)])
HITCH = r13([(690, 485), (720, 465), (830, 447), (960, 430), (960, 500), (880, 505), (800, 517), (700, 527)])


GATE_TOP = ([0, 200, 300, 450, 560, 618], [3612, 3606, 3598, 3576, 3546, 3522])   # roof end of the tailgate gap: x, z


def build(levels=2):
    B = Builder(cage().surface(levels, shape=shape)); base = B.shell.copy(); sol = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'outrider_cams.json')))
    F, R = Photo(sol, 'F', 1), Photo(sol, 'R', -1); B.cam = {'F': F, 'R': R}; side = B.zone((1, 0, 0), .15); fs, rs = F.scale((400, 700, -750)), R.scale((400, 800, 4100)); ref = lambda P, r=6: rounded(np.array(P, float), r)
    here = lambda f, a, sign, k: (lambda m: np.maximum(f(m) / k, sign * (m.V[:, 2] - a)))   # an outline that only counts in front of (1) or behind (-1) z = a

    arc = lambda P, n=1: np.concatenate([P[:n], spline(P[n:len(P) - n], 3), P[len(P) - n:]])

    # wheel openings
    for poly, zc in ((ARCH_F, 10), (ARCH_R, 3015)):
        B.opening(B.region('side', arc(poly)), B.zone(None, box=(480, 2000, -50, 1000, zc - 620, zc + 620)), 400, size=50, direction=(-1, 0, 0))
        c = Mesh([(592, 240, zc - 480), (592, 850, zc - 480), (592, 850, zc + 480), (592, 240, zc + 480)], [(0, 1, 2), (0, 2, 3)]); c = c if c.N[0, 0] > 0 else c.flipped(); B.put('Trim', c, color=DARK)

    # hood and windscreen, both seen from above, with the dark cowl between them
    B.put('Body_hood', B.groove(lambda m, a=B.region('top', ref(HOOD, 14)), b=B.region('F', ref(HOODLINE)): np.maximum(a(m), b(m) / fs), B.zone((0, 1, -.15), .2, (-1, 900, 900, 1300, -900, 760)), 7, 16, 70))
    q = ref(SCREEN, 22); z = B.zone((0, 1, 0), .1, (-1, 860, 1120, 1700, 420, 1420)); a, _ = B.opening(B.region('top', q), z, 12, size=70, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(4), B.region('top', q, -26), size=70); B.put('Trim', frit, color=GLOSS); B.put('Glass', g); glassy = [(B.region('top', q, 6), z)]
    c, _, _, _ = B.take(lambda m: np.maximum(m.V[:, 2] - 650, m.V[:, 0] - 818), B.zone((0, 1, 0), .1, (-1, 840, 1120, 1240, 425, 660)), 60); B.put('Trim', c.inset(6), color=DARK)

    # doors: one panel with the gap between them, black window frames, glass behind them, handles
    D = B.groove(B.region('side', ref(DOORS, 12)), B.zone((1, 0, 0), .05, (500, 2000, 200, 1690, 560, 2960)), 6, 14, 70); D = B.seam('side', GAP, 6, side, 14, 70, target=D); shell, B.shell = B.shell, D
    frame, _, _, _ = B.take(B.region('side', ref(FRAME, 10)), B.zone((1, 0, 0), .05, (500, 2000, 1100, 1690, 500, 2900)), 60); glassy.append((B.region('side', ref(FRAME, 10), 4), B.zone((1, 0, 0), .0, (300, 2000, 1130, 1690, 600, 2900))))
    for i, p in enumerate((GLASS_F, GLASS_R)):
        g, frame, _, eo = cut(frame, B.region('side', ref(p, 16)), size=50); B.put('Trim', wall(frame, eo, 9), color=GLOSS); g = g.inset(8)
        if i: bar, g, eb, _ = strip(g, B.project('side'), [(2496, 1200), (2498, 1240), (2510, 1420), (2523, 1592), (2526, 1640)], 26, 70); B.put('Trim', bar.inset(-4), wall(bar.inset(-4), eb, 8), color=GLOSS)
        B.put('Glass', g)
    B.put('Trim', frame, color=GLOSS)
    for hz, hy in ((1526, 1089), (2679, 1149)):
        cup, dr, _, _ = cut(B.shell, lambda m: (np.hypot((m.V[:, 2] - hz) / 62, (m.V[:, 1] - hy) / 46) - 1) * 46, size=30, where=side); k = np.clip(1 - np.hypot((cup.V[:, 2] - hz) / 62, (cup.V[:, 1] - hy) / 46), 0, 1); B.shell = join(dr, Mesh(cup.V - cup.N * (k ** .6 * 26)[:, None], cup.F))
        P = B.on([hy - 6, hy - 4, hy, hy + 4, hy + 6], [hz - 132, hz - 112, hz, hz + 112, hz + 132]); L = spline(P + np.array([(-4, 0, 0), (17, 0, 0), (25, 0, 0), (17, 0, 0), (-4, 0, 0)]), 3); B.put('Trim', sweep(L, rounded([(-13, -21), (12, -18), (17, 0), (12, 19), (-13, 22)], 6, 2), up=(0, 1, 0)), color=(20, 20, 22))
    D, B.shell = B.shell, shell; p, _, _, _ = B.take(lambda m: np.maximum(1152 - m.V[:, 1], m.V[:, 1] - np.interp(m.V[:, 2], [1200, 1300, 1400, 1500], [1620, 1617, 1627, 1634])), B.zone((.7, .3, -.3), .1, (640, 960, 1100, 1660, 560, 1470)), 50); B.put('Trim', p, color=GLOSS)

    # tailgate: glass over its whole upper half, black quarter glass running up to it
    edge = [tuple(p) for p in spline(HATCH, 3)] + [(1400, 400), (1400, 60)] + [tuple(p) for p in R([lookup(base, x, z) for x, z in zip(*GATE_TOP)])]; H = B.groove(B.region('R', edge), B.zone((.45, .3, .8), .05, (-1, 860, 600, 1760, 3440, 4400)), 6 * rs, 14, 70)
    line = lambda m: 1277 - 16 * (m.V[:, 0] / 712) ** 2 - m.V[:, 1]; up, gate, _, el = cut(H, line, size=60); B.put('Trim', wall(gate, el, 12), color=GLOSS); g, frit, _, _ = cut(up.inset(5), lambda m: np.maximum(line(m) + 26, B.region('R', edge, -13)(m) / rs), size=60); B.put('Trim', frit, color=GLOSS); B.put('Glass', g); glassy.append((line, B.zone((0, .2, 1), .1, (-1, 760, 1230, 1700, 3400, 4300))))
    q, _, b, eb = B.take(B.region('side', ref(QUARTER, 10)), B.zone((1, 0, 0), .05, (500, 2000, 1200, 1620, 2780, 3990)), 60); B.put('Trim', wall(b, eb, 8), color=GLOSS); qg = B.region('side', ref(QUARTER[:9] + [(3754, 1257), (3671, 1356), (3583, 1463), (3501, 1561)] + QUARTER[-2:], 14), -4); g, post, _, ep = cut(q.inset(4), qg, size=60); B.put('Trim', post, wall(post, ep, 7), color=GLOSS); B.put('Glass', g.inset(5)); glassy.append((qg, side))

    # black cladding: arch rings, sills and both bumpers, standing proud of the paint
    ring = lambda m, a=B.region('side', arc(RING_F)), b=B.region('side', arc(RING_R)): np.minimum(a(m), b(m)); fz, bz = here(B.region('F', CLAD_F), -430, 1, fs), here(B.region('R', CLAD_R), 3480, -1, rs); clad = lambda m: np.minimum.reduce([fz(m), B.region('side', SILL)(m), bz(m)]); left = []
    for body in (B.shell, D):
        a, body, ea, _ = cut(body, ring, size=36, where=B.zone((1, 0, 0), .0, (500, 2000, 100, 1000, -900, 3700))); rim, flat, _, _ = cut(a, lambda m: -15 - ring(m), size=30); lift = lambda m: Mesh(m.V + m.N * (4 + 8 * np.clip(-ring(m) / 15, 0, 1))[:, None], m.F); B.put('Trim', flat.inset(-12), lift(rim), wall(a.inset(-4), ea, 13), color=PLASTIC)
        a, body, ea, _ = cut(body, clad, size=44, where=B.zone(None, box=(-1, 2000, -50, 1000, -2000, 5000))); a = a.inset(-5); B.put('Trim', wall(a, ea, 14), color=PLASTIC); left += [body, a]
    B.shell, front, D, sill = left; sr, sill, _, eo = cut(sill, B.region('side', ref(STRIP, 5)), size=30, where=side); B.put('Trim', wall(sill, eo, 9), color=PLASTIC); mid, rim, em, _ = cut(sr, B.region('side', ref(STRIP, 5), -9), size=30); B.put('Trim', rim.inset(9), color=DARK); mid = mid.inset(1); B.put('Trim', mid, wall(mid, em, 8), sill, color=PLASTIC); B.put('Body_door', D)

    # grille: dark surround, crossed bars, two small lights, black plate behind
    nz = B.zone((0, 0, -1), .1, (-1, 1000, 280, 1100, -1100, -430)); gr = ref(GRILLE, 3); a, _ = B.opening(B.region('F', gr), nz, 60, size=30, wall_color=GLOSS); rim, mid, er, _ = cut(a, lambda m, f=B.region('F', gr, -3.6): -f(m), size=30); q = rim.inset(-5); B.put('Trim', q, wall(q, er, 36), color=(26, 26, 28))
    for sl in (.6, -.6): B.put('Trim', bars(mid.inset(10), 1, np.arange(520, 1290, 27.0) if sl < 0 else np.arange(380, 1040, 27.0), [(-7, -1.2), (7, -3), (7, 3), (-7, 1.2)], slope=sl, step=150), color=(98, 100, 104))
    lo, hi, eh, eo = cut(mid, lambda m: np.maximum(m.V[:, 1] - 893 + .02 * m.V[:, 0], m.V[:, 0] - 330 + .12 * (893 - m.V[:, 1])), size=60); hi = hi.inset(15); B.put('Trim', hi, wall(hi, eo, 32), color=(62, 63, 66)); B.put('Trim', lo.inset(46), color=(6, 6, 7)); B.put('Trim', box((76, 34, 22), (212, 947, -742), 6), color=(14, 14, 15)); B.put('Metal', box((50, 15, 8), (212, 947, -755), 2), color=LENS)

    # headlamps: dark bucket, light guide along the top, two projectors, amber marker at the outer end
    lamp = ref(LAMP, 3); a, _ = B.opening(B.region('F', lamp), B.zone((.5, .2, -.8), -.1, (330, 1000, 820, 1100, -980, -80)), 46, size=30, wall_color=GLOSS); core, rim, _, _ = cut(a.inset(2), B.region('F', lamp, -1.4), size=30); B.put('Trim', rim, color=GLOSS); B.put('Trim', a.inset(44), color=(84, 92, 106))
    for name, poly, dep, col in (('IndicatorFR', AMBER, 9, None), ('Metal', GUIDE, 9, (150, 156, 166)), ('Trim', SHELF, 14, (52, 56, 64))): p, core, ep, _ = cut(core, B.region('F', ref(poly, 2)), size=24); p = p.inset(dep); B.put(name, p, wall(p, ep, 26), color=col)
    for fr, li in MODULES:   # clear modules deep in the housing, cut from the lamp surface: bright rim, dark bowl, small light source
        p, core, ep, _ = cut(core, B.region('F', ref(fr, 2)), size=16); B.put('Trim', wall(p.inset(20), ep, 24), color=(70, 77, 90)); hd, p, eh, _ = cut(p, B.region('F', ref(li, 1.5)), size=12); bowl, edge, _, eb = cut(p, B.region('F', ref(fr, 2), -1.3), size=12); B.put('Metal', edge.inset(20), color=(150, 157, 168)); B.put('Trim', wall(edge.inset(20), eb, 12), bowl.inset(32), color=(74, 81, 95)); hd = hd.inset(24); B.put('HeadR', hd, wall(hd, eh, 10))
    s01 = lambda a, b, v: np.clip((v - a) / (b - a), 0, 1) ** 2 * (3 - 2 * np.clip((v - a) / (b - a), 0, 1)); B.recess(B.region('F', ref([(841, 428), (841, 520), (950, 527), (985, 505), (1000, 470), (985, 446), (930, 436)], 4)), nz, lambda V: 9 * s01(560, 700, V[:, 0]) * s01(735, 690, V[:, 1]), 36)
    # bumper: slot below the grille, side recess with its bright-edged blade, lower intake in the cladding, seam to the wing
    a, _ = B.opening(B.region('F', ref(SLOT, 2)), nz, 46, size=30, wall_color=DARK); B.put('Trim', a.inset(42), color=(6, 6, 7)); B.put('Trim', bars(a.inset(22), 1, [625, 645], [(-9, -3), (9, -3), (9, 3), (-9, 3)]), color=(26, 26, 28))
    a, _ = B.opening(B.region('F', ref(FOG, 3)), B.zone((.5, 0, -1), .0, (400, 1000, 500, 800, -1000, -480)), 62, size=30, wall_color=DARK); B.put('Trim', a.inset(58), color=(12, 12, 13)); B.put('Trim', bars(a.inset(34), 1, [566, 584, 602, 676, 692], [(-14, -4), (10, -4), (10, 4), (-14, 4)]), color=(24, 24, 26))
    p, _, ep, _ = cut(base, B.region('F', ref(FOGBAR, 2)), size=24, where=nz); p = p.inset(4); B.put('Trim', p, wall(p, ep, 40), color=(16, 16, 17)); k = np.polyfit(p.V[:, 0], p.V[:, 1], 1); B.put('Metal', bars(p.inset(-1.5), 1, k[1] + np.array([-11., 0, 11]), [(-3, -1.6), (3, -1.6), (3, 1.6), (-3, 1.6)], slope=k[0], shrink=8), color=(150, 152, 157))
    a, front, _, eo = cut(front, here(B.region('F', ref(INTAKE, 3)), -430, 1, fs), size=36, where=nz); B.put('Trim', wall(front, eo, 60), a.inset(58), color=(10, 10, 11)); B.put('Trim', bars(a.inset(26), 1, [398, 410, 440, 452], [(-20, -3.5), (10, -3.5), (10, 3.5), (-20, 3.5)]), color=(30, 30, 33))
    a, front, ea, _ = cut(front, here(B.region('F', ref(LIP, 2)), -430, 1, fs), size=36, where=nz); a = a.inset(-9); B.put('Trim', a, wall(a, ea, 14), color=PLASTIC); 
    for q in DENT_F: a, front, _, eo = cut(front, here(B.region('F', ref(q, 2)), -430, 1, fs), size=30, where=nz); B.put('Trim', wall(front, eo, 16), a.inset(16), color=(26, 26, 28))
    B.put('Trim', box((230, 74, 10), (780, 226, -452), 3, rot('x', 12) @ rot('y', -14)), color=(12, 12, 13))
    B.seam('side', [(-298, 962), (-280, 929), (-260, 905), (-240, 880)], 4, side, 8, 30)

    # tail lamps: red with clear reversing part, dark lines between the sections
    tl = ref(TAIL, 3); a, _ = B.opening(B.region('R', tl), B.zone((.6, .1, .8), -.1, (480, 1000, 860, 1210, 3560, 4300)), 30, size=28, wall_color=DARK); red, rim, _, _ = cut(a.inset(-2), B.region('R', tl, -.9), size=28); B.put('Trim', rim, color=(56, 8, 10)); ln, red, _, _ = strip(red, R, [(697, 326), (735, 333.5), (752, 330), (790, 323), (795, 340), (796, 372)], 1.1, 24); B.put('Trim', ln.inset(3), color=(66, 8, 11))
    for name, poly in (('ReverseR', REVERSE), ('BrakeR', SIGNAL)):
        p, red, _, eo = cut(red, B.region('R', ref(poly, 2)), size=24); ln, p, _, _ = cut(p, lambda m, f=B.region('R', ref(poly, 2), -1.1): -f(m), size=24); B.put('Trim', ln.inset(3), color=(60, 8, 11) if name == 'BrakeR' else (120, 122, 126))
        if name == 'BrakeR': p, sg, _, _ = cut(p, lambda m: m.V[:, 1] - 1015, size=24); B.put('IndicatorRR', p.inset(2)); p = sg
        if name == 'ReverseR':   # two clear blocks in a bright housing
            for q in ([(811, 324), (838, 322), (838, 345), (811, 346)], [(811, 352), (839, 350), (838, 372), (829, 380), (812, 366)]): c, p, ec, _ = cut(p, B.region('R', ref(q, 2)), size=20); B.put(name, c.inset(-3), wall(c.inset(-3), ec, 10))
            B.put('Metal', p.inset(4), color=(188, 190, 194)); continue
        B.put(name, p.inset(2))
    B.put('TailR', red)

    # tailgate details: black grip strip with the camera, plate; rear bumper: reflectors, hitch
    a, gate, ea, _ = cut(gate, B.region('R', ref(GRIP, 3)), size=30); a = a.inset(-12); B.put('Trim', a, wall(a, ea, 18), color=(24, 24, 26)); B.put('Body_trunk', gate); B.put('Trim', box((38, 34, 30), (19, 1082, 4092), 6), color=(18, 18, 20))
    a, front, ea, _ = cut(front, here(B.region('R', ref(REFLECT, 2)), 3480, -1, rs), size=30); a = a.inset(-3); B.put('Trim', a, wall(a, ea, 8), color=(150, 16, 20))
    a, front, _, eo = cut(front, here(B.region('R', ref(HITCH, 3)), 3480, -1, rs), size=30, where=B.zone((0, 0, 1), .3)); B.put('Trim', wall(front, eo, 70), a.inset(66), color=(9, 9, 10)); a, front, ea, eo = cut(front, here(B.region('R', ref(SKID, 4)), 3480, -1, rs), size=36); 
    a = Mesh(a.V - a.N * (10 * s01(600, 420, a.V[:, 0]) * 1.7)[:, None], a.F, a.N)
    for q in DENT_R: d, a, _, ed = cut(a, here(B.region('R', ref(q, 2)), 3480, -1, rs), size=30); B.put('Trim', wall(a, ed, 14), d.inset(14), color=(28, 28, 30))
    B.put('Trim', wall(front, eo, 10), a, front, color=PLASTIC); B.whole['Trim_hitch'] = join(*[box(s, p, 3) for s, p in (((76, 9, 90), (0, 502, 4170)), ((76, 9, 90), (0, 434, 4170)), ((9, 76, 90), (-34, 468, 4170)), ((9, 76, 90), (34, 468, 4170)), ((64, 64, 6), (0, 468, 4130)), ((112, 52, 40), (-240, 470, 4160)))]).color(rgb((40, 40, 43)))
    B.seam('side', [(3398, 845), (3465, 850), (3532, 860), (3653, 944), (3770, 1024)], 4, side, 8, 40)

    # spoiler: gloss black wing from the roof edge to a lip above the glass, with side pieces down the pillars
    X = np.array([0, 150, 300, 430, 540, 600, 622]); t = X / 622; A = np.array([lookup(base, x, z) for x, z in zip(X, np.interp(X, *GATE_TOP) + 5)]) + (0, 1, 0); T = np.stack([t * 632, 1612 - 6 * t ** 2, 3880 - 72 * t ** 2.6], 1); U = np.stack([t * 662, 1588 - 26 * t ** 4, 3744 - 126 * t ** 5], 1); mid = A * .5 + T * .5 + (0, 7, 0); mid[-1] = (646, 1618, 3700)
    P = np.array([A, mid, T, T - (0, 13, 6), U * .6 + T * .4 - (0, 12, 0), U]); sp = Mesh(P.reshape(-1, 3), [f for i in range(5) for j in range(6) for f in ((i * 7 + j, i * 7 + j + 1, i * 7 + j + 8), (i * 7 + j, i * 7 + j + 8, i * 7 + j + 7))]); sp = sp if sp.N[8, 1] > 0 else sp.flipped(); end = Mesh(P[:, -1], [(0, i, i + 1) for i in range(1, 5)]); end = end if end.N[0, 0] > 0 else end.flipped(); B.put('Trim', facet(sp, 32), end, color=GLOSS)
    B.put('BrakeR', box((104, 12, 8), (52, 1586, 3866), 2)); B.put('Trim', box((62, 26, 22), (252, 1576, 3834), 4), color=(22, 22, 24)); B.put('Metal', box((50, 14, 8), (252, 1576, 3846), 2), color=LENS)
    gl = [(666, 1560, 3614), (690, 1470, 3718), (707, 1372, 3816)]; ed = [(645, 1574, 3742), (672, 1480, 3792), (700, 1376, 3832)]; fin = np.array(gl + ed + [np.add(p, (-16, 0, 4)) for p in ed] + [np.add(p, (-14, 0, 10)) for p in gl], float); q = Mesh(fin, [f for i in (0, 1) for r in (0, 3, 6) for f in ((r + i, r + i + 1, r + i + 4), (r + i, r + i + 4, r + i + 3))] + [(0, 3, 6), (0, 6, 9), (2, 5, 8), (2, 8, 11)]); q = q if q.N[1, 0] > 0 else q.flipped(); B.put('Trim', facet(q, 30), color=GLOSS)

    # mirrors, black sail behind them, roof strips, aerial fin, wipers, spotlight, fuel flap, silencer
    mh, mg = box_mirror((1034, 1262, 905), (258, 156, 172)); B.put('Trim', mh); B.put('Metal', mg); sail = Mesh([(886, 1172, 720), (888, 1184, 900), (846, 1288, 868)], [(0, 1, 2)]); sail = sail if sail.N[0, 0] > 0 else sail.flipped(); B.put('Trim', sail.moved((8, 0, 0)), color=GLOSS)
    a, _, _, _ = strip(base, B.project('top'), [(668, 1262), (654, 1331), (643, 1414), (634, 1507), (628, 1600), (624, 1900), (620, 2300), (616, 2700), (612, 3050), (606, 3300), (600, 3500)], 11, 70, B.zone((0, 1, 0), .2, (450, 720, 1560, 1760, 1240, 3520))); B.put('Trim', a.inset(-1.2), color=GLOSS)
    y0 = lookup(base, 0, 3380)[1]; prof = [(0, 34, 3282, 3436), (10, 29, 3290, 3432), (26, 17, 3336, 3428), (46, 8, 3388, 3424), (52, 3, 3398, 3420)]; V = [(s * w, y0 - 4 + h, z) for h, w, a, b in prof for s, z in ((0, a), (1, a * .55 + b * .45), (.8, b), (-.8, b), (-1, a * .55 + b * .45))]; m = Mesh(V, [f for i in range(4) for j in range(5) for f in ((i * 5 + j, i * 5 + (j + 1) % 5, i * 5 + 5 + (j + 1) % 5), (i * 5 + j, i * 5 + 5 + (j + 1) % 5, i * 5 + 5 + j))] + [(20, 21, 22), (20, 22, 23), (20, 23, 24)]); B.whole['Trim_fin'] = facet(m if m.N[1, 0] > 0 else m.flipped(), 40).color(rgb(GLOSS))
    for i, (x, l, z0) in enumerate(((40, 640, 508), (-700, 560, 606))): B.whole['Trim_w%d' % i] = sweep([lookup(base, x + l * t, z0 + 24 * np.sin(np.pi * t) + (64 if i == 0 else -96) * t ** 1.5) + (0, 15, 0) for t in np.linspace(0, 1, 8)], [(-7, -4), (7, -4), (3, 8), (-3, 8)], up=(0, 1, 0)).color(rgb(DARK))
    hb = [lookz(base, x, y) + (0, 0, o) for x, y, o in ((-34, 1298, 18), (20, 1302, 28), (130, 1306, 22), (290, 1310, 10))]; B.whole['Trim_rw'] = join(sweep(hb, [(-9, -11), (9, -11), (6, 12), (-6, 12)], up=(0, 0, 1), scale=[1.9, 2.0, 1.7, .8]), box((76, 58, 34), np.add(hb[0], (0, -10, -4)), 10)).color(rgb((20, 20, 22)))
    s0 = lathe([(-78, 38), (-66, 60), (-40, 76), (0, 82), (30, 82), (36, 78), (36, 72)], 24).transform(rot('y', 90)); s0 = s0 if (s0.N * s0.V).sum() > 0 else s0.flipped(); ln = lathe([(28, 73), (34, 40), (36, .5)], 24).transform(rot('y', 90)); ln = ln if ln.N[:, 2].mean() < 0 else ln.flipped(); at = np.array([-868, 1296, 560]); B.whole['Metal_spot'] = join(s0.color(rgb((26, 26, 28))), ln.color(rgb((214, 218, 224)))).moved(at); B.whole['Trim_spot'] = sweep([at + (12, -58, 30), at + (24, -92, 66), at + (20, -106, 108)], [(-9, -9), (9, -9), (9, 9), (-9, 9)]).color(rgb((70, 72, 76)))
    c = lathe([(-190, .5), (-190, 40), (-182, 56), (182, 56), (190, 40), (190, .5)], 18).transform(np.diag([1, .72, 1.1])).moved((-690, 326, 3850)); B.whole['Metal_silencer'] = (c if (c.N * (c.V - c.V.mean(0))).sum() > 0 else c.flipped()).color(rgb((112, 104, 90)))

    a = cut(cut(B.shell, B.region('side', ref(FUEL, 8), 2.6), size=20, where=B.zone((1, 0, 0), .3, (800, 1000, 980, 1190, 3100, 3390)))[0], B.region('side', ref(FUEL, 8), -2.6), size=20)[1]; B.whole['Trim_flap'] = a.inset(-.8).mirrored().color(rgb((36, 36, 38)))

    # plates, cabin, underside
    from interior import Cabin, build as cabin, plate, quad, rrect
    for name, at, M in (('PlateFront', (0, 508, -846), rot('y', 180)), ('PlateRear', (0, 980, 4099), rot('x', -9))): n = M @ np.array([0, 0, 1.]); B.whole[name] = quad(305, 152, np.add(at, n * 8), M); B.whole['Trim_' + name] = plate(rrect(316, 164, 6, 2), 14, np.add(at, n * 6.5), M, (22, 22, 24), 2)
    c = Cabin(driver=-400, wheel_at=(1048, 1045), wheel_tilt=26., wheel_r=190, dash_top=1172, dash_z0=540, dash_z1=900, dash_half=838, door_x=868, belt=1172, sill=380, seat_y=730, seat_z=1545, seat_w=560, seat_x=400, back=22., head=1445, floor=410, tunnel_w=300, console_y=764, rear_z=2430, cowl=(462, 596), accent=(40, 40, 43), seat_color=(38, 39, 42), seat_mid=(50, 51, 55), trim=(34, 34, 37), lever='column', style='utility', pillars=26, cluster=(330, 125), screen=(250, 156), layout='police', wheel_style='utility', bright=(58, 59, 63), bolster=.7, upper=(36, 37, 40), lower=(30, 31, 34), partition=1935, cargo=3960, load_y=760, line_from=1150)
    parts, B.empties = cabin(c, base, glassy, header=(1592, 1158), doors=(660, 2440), end=2440); B.whole.update(parts); B.cabin = c
    under = Mesh([(-560, 320, -640), (560, 320, -640), (560, 262, 480), (840, 268, 480), (840, 268, 2520), (560, 262, 2520), (560, 372, 3960), (-560, 372, 3960), (-560, 262, 2520), (-840, 268, 2520), (-840, 268, 480), (-560, 262, 480)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); under = under if under.N[0, 1] < 0 else under.flipped(); B.whole['Trim_under'] = under.color(rgb(DARK))
    B.empties.update({'LightbarMount': ((0, 1742, 1700), (0, 1, 0)), 'ExhaustL': ((-560, 330, 4060), (0, 0, 1)), 'ExhaustR': ((560, 330, 4060), (0, 0, 1)), 'SpoilerMount': ((0, 1640, 3760), (0, 1, 0)), 'PushbarMount': ((0, 470, -846), (0, 0, -1))})
    B.wheels = wheels(); return B


def lookup(m, x, z):
    """Highest point of the body at (x, z)."""
    d = np.hypot(m.V[:, 0] - abs(x), m.V[:, 2] - z) + 1e6 * (m.N[:, 1] < .2); j = np.argsort(d)[:4]; w = 1 / (d[j] + 1); return np.array([x, (m.V[j, 1] * w).sum() / w.sum(), z])


def lookz(m, x, y):
    """Rearmost point of the body at (x, y)."""
    d = np.hypot(m.V[:, 0] - abs(x), m.V[:, 1] - y) + 1e6 * (m.N[:, 2] < .1); j = np.argsort(d)[:4]; w = 1 / (d[j] + 1); return np.array([x, y, (m.V[j, 2] * w).sum() / w.sum()])


def wheels():
    ty = tyre(TYRE, TW, 242); ri, cap = oval_wheel(242, TW * .82); d, c = brake(229, color=(58, 58, 62), inset=98); s = TW / 2; m = lambda x: x.moved((s, 0, 0)); return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}


AXLES = {'F': (1699 / 2, TYRE, 0), 'R': (1699 / 2, TYRE, WB)}
