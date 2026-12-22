"""`fury`: shape of the Dodge Challenger SRT Hellcat (2015 to 2023, narrow body). Numbers in mm; the cage is fitted to lines traced in six
solved reference photos (`python photofit.py`, `python linefit.py`, `python cagefit.py fury`)."""
import os
import numpy as np
from cage import Cage
from interior import grid
from kit import DARK, GLOSS, Builder, blade, brake, rgb, rim_barrel, strip, tyre
from mustero import plates, px, soft
from photofit import cameras, hit
from surf import Mesh, box, cut, facet, hull, join, lathe, norm, refine, rot, rounded, sd_poly, spline, sweep, wall
from warden_body import hollow, lookup, pierce, press

WB, LENGTH, WIDTH, HEIGHT = 2948, 5022, 1923, 1450

STA = [-690, -560, -400, -200, 0, 220, 420, 620, 820, 1080, 1345, 1660, 2085, 2300, 2535, 2760, 2980, 3200, 3450, 3660, 3800]
# rows from the bottom to the belt: end of the black skirts, paint edge, two on the flank, lower edge of the lamp band, shoulder crease, above it, belt / bonnet edge
ROWS = [
    [(-690, 780, 160), (0, 860, 140), (420, 868, 118), (1080, 870, 112), (1742, 870, 119), (2473, 868, 141), (2948, 850, 180), (3400, 800, 196), (3700, 790, 232), (3800, 770, 252)],
    [(-690, 835, 180), (-560, 880, 185), (0, 900, 190), (420, 905, 198), (1080, 910, 211), (1880, 911, 227), (2480, 908, 245), (2948, 900, 270), (3400, 870, 308), (3640, 850, 355), (3800, 815, 400)],
    [(-690, 872, 330), (-560, 905, 330), (0, 935, 340), (420, 930, 340), (1080, 934, 350), (1880, 936, 360), (2480, 940, 380), (2948, 940, 420), (3400, 905, 460), (3660, 872, 500), (3800, 828, 545)],
    [(-690, 893, 480), (-560, 922, 485), (0, 950, 500), (420, 944, 505), (1080, 946, 510), (1880, 948, 520), (2480, 956, 545), (2948, 960, 580), (3400, 925, 610), (3660, 885, 640), (3800, 838, 680)],
    [(-690, 895, 590), (-560, 922, 600), (0, 950, 625), (420, 950, 640), (1080, 955, 655), (1880, 956, 665), (2480, 961, 690), (2948, 961, 720), (3400, 932, 745), (3660, 890, 752), (3800, 842, 757)],
    [(-690, 880, 728), (-560, 897, 722), (-400, 912, 722), (0, 930, 742), (350, 945, 754), (550, 955, 761), (950, 957, 775), (1550, 957, 787), (1950, 955, 793), (2165, 950, 795), (2290, 948, 803), (2426, 950, 833), (2569, 953, 862), (2766, 955, 885), (2967, 952, 900), (3175, 942, 905), (3400, 920, 902), (3609, 885, 896), (3730, 862, 893), (3800, 835, 905)],
    [(-690, 838, 770), (-560, 855, 788), (-400, 862, 795), (0, 872, 830), (420, 885, 850), (820, 898, 862), (1550, 900, 880), (2085, 895, 888), (2290, 890, 905), (2535, 885, 960), (2766, 888, 985), (2967, 888, 1000), (3175, 876, 1005), (3400, 858, 998), (3609, 838, 975), (3730, 820, 960), (3800, 812, 948)],
    [(-690, 802, 822, 85), (-660, 802, 825, 70), (-540, 802, 837), (-420, 804, 858), (-300, 807, 875), (-180, 807, 888), (-60, 806, 899), (60, 802, 907), (180, 797, 914), (300, 793, 919), (420, 800, 926), (620, 822, 934), (820, 838, 939), (1325, 842, 946), (1668, 842, 954), (2085, 838, 969), (2183, 836, 987), (2297, 832, 1025), (2411, 828, 1058), (2535, 822, 1083), (2766, 806, 1092), (2967, 796, 1093), (3199, 784, 1082), (3400, 780, 1073), (3530, 776, 1058), (3635, 772, 1044), (3700, 764, 1032, -10), (3800, 750, 1016, -50)],
]
FRONT = [
    [(0, 150, -870), (330, 150, -850), (640, 145, -770), (770, 150, -700)],
    [(0, 194, -888), (330, 193, -864), (640, 169, -764), (805, 176, -713)],
    [(0, 373, -948), (330, 372, -920), (640, 379, -881), (842, 360, -770)],
    [(0, 505, -978), (330, 505, -948), (640, 505, -895), (862, 495, -790)],
    [(0, 580, -905), (330, 583, -880), (640, 562, -845), (862, 590, -785)],
    [(0, 750, -963), (330, 747, -923), (640, 749, -877), (845, 737, -790)],
    [(0, 793, -940), (330, 790, -905), (640, 783, -825), (815, 768, -742)],
    [(0, 835, -831), (330, 828, -811), (640, 799, -720), (770, 787, -682)],
]
REAR = [
    [(0, 266, 3900), (300, 266, 3895), (580, 266, 3860), (780, 256, 3790)],
    [(0, 451, 4001), (300, 458, 4010), (580, 443, 3960), (800, 420, 3860)],
    [(0, 560, 4040), (300, 562, 4032), (580, 560, 3985), (812, 555, 3885)],
    [(0, 695, 4055), (300, 695, 4045), (580, 695, 4005), (822, 695, 3900)],
    [(0, 735, 3985), (300, 738, 3980), (580, 745, 3940), (825, 760, 3865)],
    [(0, 950, 3940), (300, 950, 3932), (580, 948, 3895), (790, 928, 3838)],
    [(0, 980, 3935), (300, 980, 3925), (570, 977, 3892), (760, 962, 3828)],
    [(0, 1008, 3905), (300, 1006, 3897), (560, 1001, 3866), (712, 1000, 3812)],
]
TOP = [
    [(700, 852, -570), (470, 878, -610), (235, 888, -640), (0, 891, -650)],
    [(705, 880, -410), (470, 908, -440), (235, 922, -460), (0, 926, -465)],
    [(705, 908, -205), (470, 935, -225), (235, 950, -240), (0, 955, -245)],
    [(700, 926, -5), (470, 953, -20), (235, 967, -30), (0, 972, -35)],
    [(695, 938, 200), (470, 965, 150), (235, 980, 120), (0, 985, 110)],
    [(730, 948, 500), (490, 972, 400), (250, 990, 320), (0, 998, 235)],
    [(790, 952, 680), (505, 978, 478), (259, 996, 396), (0, 1006, 305)],
    [(795, 988, 880), (640, 1075, 786), (320, 1095, 641), (0, 1105, 555)],
    [(742, 1145, 1085), (600, 1210, 1031), (300, 1232, 964), (0, 1242, 900)],
    [(690, 1272, 1345), (560, 1318, 1225), (285, 1345, 1180), (0, 1350, 1165)],
    [(668, 1299, 1660), (500, 1398, 1655), (250, 1420, 1650), (0, 1428, 1650)],
    [(672, 1299, 2085), (500, 1405, 2090), (250, 1433, 2090), (0, 1441, 2090)],
    [(690, 1262, 2300), (505, 1393, 2330), (250, 1424, 2350), (0, 1432, 2360)],
    [(705, 1225, 2535), (515, 1362, 2570), (255, 1398, 2600), (0, 1408, 2610)],
    [(712, 1180, 2760), (545, 1345, 2715), (280, 1372, 2775), (0, 1380, 2790)],
    [(728, 1130, 2990), (630, 1215, 2950), (320, 1250, 3060), (0, 1262, 3090)],
    [(748, 1094, 3215), (665, 1112, 3225), (340, 1124, 3385), (0, 1128, 3420)],
    [(742, 1075, 3450), (620, 1092, 3480), (320, 1100, 3560), (0, 1104, 3580)],
    [(735, 1050, 3640), (610, 1066, 3690), (315, 1078, 3760), (0, 1082, 3785)],
]


def cage(fitted=True):
    c = Cage(STA, ROWS, FRONT, REAR, TOP,
             crease_rows=[(1, 'F', 'R', 3.0), (5, 'F', 0, 3.0), (5, 0, 20, 3.0), (4, 'F', 0, 1.5), (3, 'F', 0, .6), (4, 20, 'R', 3.0), (5, 20, 'R', 2.0), (7, 'F', 0, .8), (7, 7, 14, 1.0), (7, 14, 20, .5)],
             crease_cols=[(0, 8, 14, .6)], crease_sta=[(7, 0, 3, 1.4), (10, 1, 3, .6), (15, 1, 3, .8), (17, 0, 3, 1.4)])
    return c.load('fury') if fitted else c


# lines in the photos: (photo, which line of the cage, pixels). S left side, G front left, F and K front right, R rear left, T rear; a 2 after the letter = the far side
import json
_L = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fury_fit.json')))['lines']
_two = lambda what, name, photos, w=1.0: [(p + s, what, _L[name][p], w) for p in photos for s in ('', '2')]
TRACE = [
    ('S', ('limb',), [(58, 318), (62, 313), (70, 308), (80, 303), (100, 296), (120, 290), (130, 287), (160, 284.5), (200, 282.5), (240, 282), (270, 282), (285, 283.5)]),
    ('S', ('limb',), [(291, 285.5), (320, 270), (360, 250.5), (400, 231), (407, 228.8), (415, 226.5), (430, 222.5), (460, 219.5), (500, 218.8), (540, 218.5), (580, 219), (620, 223), (650, 226.5), (665, 230), (680, 240), (700, 247.5), (720, 259), (740, 271), (752, 278), (765, 282), (780, 283.2), (800, 285), (822, 288)]),
    ('S', ('limb',), [(880, 301), (885, 316), (890, 330), (893, 340), (898, 345), (899, 352), (896, 370), (893, 382), (888, 396)]), ('S', ('limb',), [(49.5, 351), (48.5, 358), (49.5, 367), (54, 377), (60, 386)]),
    ('S', ('row', 5, 3, 12), _L['crease']['S']), ('G', ('row', 5, 2, 12), _L['crease']['G']), ('G', ('row', 5, 12, 20), _L['haunch']['G']), ('R', ('row', 5, 13, 20), _L['haunch']['R']),
    ('S', ('row', 1, 6, 14), _L['sill']['S']), ('G', ('row', 1, 6, 14), _L['sill']['G']), ('S', ('row', 1, 18, 20), [(798.5, 418.5), (820, 415), (840, 411.5), (860, 407.5), (880, 402.5), (888, 396)]), ('S', ('row', 1, 0, 2), [(80, 420), (100, 420.3), (124, 420.5)], .5),
    ('S', ('row', 7, 8, 14), _L['belt']['S']), ('G', ('row', 7, 8, 14), _L['belt']['G']),
    ('S', ('col', 0, 8, 12), _L['dlotop']['S'][:13]), ('G', ('col', 0, 8, 12), _L['dlotop']['G'][:11]),
    ('G', ('limb',), [(427, 238), (435, 234.5), (450, 230), (470, 227), (500, 223.5), (530, 222.2), (560, 222), (600, 223), (640, 225.5), (660, 227), (680, 231), (700, 236.5), (715, 240), (740, 254), (757, 265.5)]),
    ('G', ('limb',), [(848, 294), (850, 302), (853, 310), (854.5, 325), (853, 340), (848, 355), (840, 372), (832, 382)]), ('G', ('limb',), [(119, 378), (119, 384), (120, 392), (123, 404), (127, 416), (132, 428), (136, 437)]),
    ('G', ('row', 7, 0, 6), _L['hoodside']['G']), ('F', ('row', 7, 0, 6), _L['hoodside']['F'][::-1]), ('K', ('row', 7, 0, 5), _L['hoodside']['K']), *_two(('row', 7, 'F', 0), 'hoodfront', 'FG'), *_two(('row', 5, 'F', 0), 'lip', 'FKG'), *_two(('row', 1, 'F', 0), 'paint', 'FG'), *_two(('row', 2, 'F', -1), 'intop', 'FK', .6),
    ('F', ('row', 4, 'F', -2), [(520, 406), (540, 404), (560, 402), (580, 401), (620, 396), (660, 390.5), (700, 384), (740, 375)], .5), ('K', ('row', 4, 'F', -2), [(440, 518.5), (460, 517), (500, 515.5), (560, 512), (600, 510), (660, 505), (700, 502), (740, 498.5)], .5),
    ('F', ('limb',), [(766, 193), (800, 205), (840, 222), (870, 236), (882, 239), (895, 245), (910, 254), (921, 267), (926, 278)]), ('F', ('limb',), [(925, 345), (925, 355), (922, 370), (915, 386), (905, 403), (890, 420), (875, 437), (866, 448)]),
    ('F', ('limb',), [(260, 64), (300, 60), (340, 60), (380, 60.5), (420, 62), (460, 66), (500, 74.5), (520, 84), (540, 98), (560, 114), (580, 131), (600, 150)]),
    ('K', ('limb',), [(213, 425), (214, 445), (217, 460), (218, 480), (221, 505), (228, 545), (238, 590), (250, 620), (262, 645), (280, 670)]), ('K', ('limb',), [(1020, 332), (1035, 345), (1055, 362), (1060, 372), (1067, 382), (1070, 392)]), ('K', ('limb',), [(1072, 440), (1071, 470), (1068, 500), (1062, 525), (1055, 545), (1045, 562)]),
    ('K', ('limb',), [(345, 146), (380, 137), (420, 131), (480, 127), (540, 124), (600, 123), (620, 124.5), (660, 128), (690, 135), (715, 144), (725, 155), (745, 173), (760, 190), (780, 215), (800, 236)]),
    ('F', ('sta', 7, 0, 3), [(280, 177), (320, 173.5), (360, 169.5), (400, 166.5), (440, 165)], .6), ('G', ('sta', 7, 0, 3), [(400, 303.5), (420, 306.5), (440, 310), (460, 313), (480, 316)], .6), ('F', ('sta', 10, 1, 3), [(250, 79), (270, 77), (300, 75), (340, 74), (380, 73.5)], .6), ('G', ('sta', 10, 1, 3), [(480, 240.5), (500, 243), (520, 246.5), (540, 250)], .6),
    ('R', ('row', 1, 20, 'R'), _L['valance']['R']), ('R2', ('row', 1, 20, 'R'), _L['valance']['R']), ('T', ('row', 1, 20, 'R'), _L['valance']['T']), ('T2', ('row', 1, 20, 'R'), _L['valance']['T']), ('T', ('row', 0, 20, 'R'), [(420, 634), (500, 634), (640, 632), (785, 636)]), ('T2', ('row', 0, 20, 'R'), [(420, 634), (215, 628), (60, 628)]),
    ('R', ('row', 4, 20, 'R'), [(352, 345), (360, 352), (370, 355.5), (385, 356), (400, 354), (440, 349), (480, 343), (520, 336), (560, 330), (600, 323), (640, 315.5)]), ('R2', ('row', 4, 20, 'R'), [(620, 319), (660, 311), (700, 303), (740, 293), (780, 283), (820, 273), (850, 263), (858, 260)]),
    ('R', ('row', 5, 20, 'R'), [(368, 240), (380, 238), (400, 235.5), (420, 232.5), (460, 226.5), (500, 222), (540, 217.5), (580, 214), (640, 207)]), ('R2', ('row', 5, 20, 'R'), [(640, 207), (680, 203), (720, 199.5), (760, 196.5), (800, 192), (840, 189)]),
    ('R', ('limb',), [(220, 57), (240, 55), (270, 53.5), (300, 53), (340, 52.5), (400, 56), (440, 59), (480, 63.5), (510, 67), (530, 74), (560, 88), (600, 112), (630, 132)]), ('R', ('limb',), [(862, 205), (866, 230), (872, 252), (878, 268), (879, 280), (877, 300), (872, 320), (864, 340), (855, 355)]),
    ('R', ('sta', 17, 0, 3), [(250, 146), (300, 142), (360, 138.5), (420, 136)], .6), ('R2', ('sta', 17, 0, 3), [(420, 136), (480, 134), (540, 133), (600, 133)], .6), ('R', ('sta', 15, 1, 3), [(250, 67), (270, 64), (300, 62.5), (340, 62), (380, 62)], .6), ('R2', ('sta', 15, 1, 3), [(380, 62), (420, 63), (460, 65), (500, 68.5)], .6),
    ('T', ('limb',), [(247, 119), (270, 103), (300, 92), (350, 79), (420, 70), (500, 68), (600, 69), (660, 72), (690, 76), (720, 84), (740, 98), (760, 121), (780, 151), (795, 176)]), ('T', ('limb',), [(900, 285), (903, 300), (904, 330), (905, 360), (902, 400), (900, 430), (897, 455), (890, 490), (880, 520)]),
]


def shape(V, N): return V


SATIN, step = (25, 25, 27), (lambda t: np.clip(t, 0, 1) ** 2 * (3 - 2 * np.clip(t, 0, 1)))
# outlines in photo pixels: S left side, F front right, T rear, R rear left
ARCHES = [([(128, 422), (131, 402), (134, 385), (140, 368), (150, 352), (165, 339), (180, 333), (200, 331), (220, 333), (240, 341), (255, 353), (265, 365), (272, 385), (278, 405), (282, 423)], 0), ([(645.5, 425), (650, 395), (657, 372), (670, 355), (690, 345), (710, 342), (730, 342), (750, 347), (765, 354), (780, 367), (788, 385), (794, 402), (798, 418.5)], WB)]
DLO = [(354, 294.5), (366, 286), (380, 276.5), (400, 264), (420, 251), (440, 242.8), (453.5, 239), (470, 237.4), (504.5, 236.2), (540, 236.5), (580, 238.5), (595, 240.2), (610, 245), (620, 253), (630, 261), (640, 270), (649, 278.5), (630, 282), (610, 287), (590, 293), (573, 295.6), (500, 296), (440, 295.6), (380, 295)]
DOOR = [(362, 288), (356, 293), (345, 298), (335, 308), (327, 320), (325.5, 325), (325, 360), (326, 380), (328, 400), (331, 415), (334, 430), (556, 432), (562, 410), (567, 392), (572, 370), (576, 340), (577, 325), (575, 310), (573, 294), (573, 250), (420, 250)]
SCREEN = [(222.5, 181), (226, 150), (231, 110), (234, 92), (237, 85), (245, 80), (270, 77), (300, 75), (340, 74), (380, 73.5), (420, 74.5), (460, 76.5), (500, 80), (518, 82.5), (530, 92), (560, 117), (600, 152), (608, 161), (560, 160.5), (520, 161.5), (480, 162.5), (440, 165), (400, 166.5), (360, 169.5), (320, 173.5), (280, 177), (240, 180)]
REAR_GLASS = [(242, 149), (238, 130), (232, 95), (231, 80), (236, 72), (250, 67), (270, 64), (300, 62.5), (340, 62), (380, 62), (420, 63), (460, 65), (500, 68.5), (515, 71), (560, 93), (600, 117), (628, 133.5), (600, 133), (540, 133), (480, 134), (420, 136), (360, 138.5), (300, 141), (250, 143.5)]
HOOD = [(344.5, 311), (330, 291), (314, 270), (300, 254.5), (280, 232.5), (260, 212), (250, 202), (242, 196), (238, 191), (236, 181), (236, 150), (620, 140), (900, 230), (893, 250.5), (840, 254), (760, 260.5), (680, 269.5), (600, 279.2), (540, 286), (500, 291), (460, 296), (420, 301.5), (380, 306.5)]
MASK = [(324, 360), (340, 356.5), (380, 352.5), (440, 346.5), (480, 342), (520, 338.5), (560, 336.5), (600, 333.5), (640, 329.5), (680, 325), (720, 320), (760, 313), (800, 304.5), (840, 295.5), (880, 286.5), (922, 278.5), (923, 285), (922, 300), (921, 320), (918, 333), (910, 341), (895, 347), (880, 352), (858, 351.5), (840, 350), (820, 356), (780, 366), (740, 375), (700, 384), (660, 390.5), (620, 396), (580, 401), (540, 404), (510, 407), (500, 408.5), (490, 414), (482, 419.5), (470, 423.5), (455, 426.5), (430, 429), (400, 431.5), (370, 433), (345, 433.5), (332, 432), (322, 425), (315, 415), (311, 402), (310, 385), (312, 372), (317, 364)]
RECESS = [(350, 533), (357, 528), (365, 525.5), (380, 524), (411, 521.5), (440, 519), (460, 517.5), (500, 512.5), (560, 502), (600, 497), (640, 490), (680, 482.5), (720, 473.5), (760, 461.5), (800, 449), (826, 441), (846, 440), (840, 470), (760, 508), (700, 527), (600, 551), (500, 570), (430, 580), (390, 584), (366, 575), (357, 565), (351, 552)]
INTAKE = [(440, 519), (460, 517.5), (500, 512.5), (560, 502), (600, 497), (640, 490), (680, 482.5), (720, 473.5), (760, 461.5), (800, 449), (824, 441.5), (818, 451), (810, 457), (790, 466), (760, 478), (720, 492), (680, 504), (640, 513), (600, 521), (560, 529.5), (540, 534), (500, 540), (475, 542.5), (462, 541), (452, 534), (446, 527)]
SLOT = [(352, 531), (357, 528), (365, 525.5), (380, 524), (400, 522.5), (411, 522), (416, 524), (416.5, 532), (415, 540), (410, 545.5), (400, 548.5), (385, 549.5), (375, 549), (366, 544), (358, 539.5), (352, 536)]
BAND = [(300, 266), (796, 266), (840, 274), (861, 285), (875, 300), (883, 324), (885, 350), (880, 368), (837, 376), (690, 381.8), (490, 383.5), (300, 383.5)]
LOOP = [(521, 316), (530, 308), (545, 306.5), (680, 304), (820, 303), (838, 306), (848, 316), (854, 335), (855, 345), (850, 353), (840, 357), (780, 359), (680, 361), (560, 364), (540, 363.5), (527, 357), (521, 340)]
INNER = [(540, 324), (546, 320), (680, 317), (820, 315.5), (830, 319), (837, 330), (838, 338), (832, 341), (680, 344.5), (545, 348), (540, 342)]


def below(c, r=1):
    """Field of everything under the paint edge: row r of the cage, looked up along the outline of the car in plan."""
    P = c.band[r]; A, D = P[:-1, [0, 2]], np.diff(P[:, [0, 2]], axis=0)
    def f(m):
        q = m.V[:, None, [0, 2]] - A; t = np.clip((q * D).sum(2) / np.maximum((D * D).sum(1), 1), 0, 1); j = np.argmin(((q - t[..., None] * D) ** 2).sum(2), 1); t = t[np.arange(len(j)), j]; return m.V[:, 1] - (P[j, 1] * (1 - t) + P[j + 1, 1] * t)
    return f


def undercut(B, c, depth=8):
    """The flank falls in right below the shoulder crease, so the crease reads as an edge from the front wheel to the tail."""
    P = c.band[5][c.nf:-c.nf]; o = np.argsort(P[:, 2]); yc = lambda z: np.interp(z, P[o, 2], P[o, 1]); amp = lambda z: np.interp(z, [-300, 300, 700, 2300, 3000, 3500], [0, .8, 1, 1, .7, 0]); f = below(c, 5); zone = B.zone((1, 0, 0), .2, (700, 2000, 480, 960, -320, 3520))
    m = refine(B.shell, lambda m: f(m) + 34, 34, reach=36, where=zone).copy(); d = -f(m); on = (m.N[:, 0] > .3) & (d > 1) & (d < 300) & (m.V[:, 2] > -320) & (m.V[:, 2] < 3520); m.V[:, 0] -= on * depth * amp(m.V[:, 2]) * np.sin(np.clip(d / 40, 0, 1) * np.pi / 2) * np.exp(-np.maximum(0, d - 40) / 90)
    g = Mesh(m.V, m.F); on &= m.N[:, 1] < .35; m.N[on] = g.N[on]; B.shell = m; B.base = m.copy()


def arches(B):
    """Wheel arches with a rolled lip and dark housings."""
    S = B.cam['S']
    for L, zc in ARCHES:
        P = np.array([S.at(u, v, 0, 925)[[2, 1]] for u, v in spline(L, 3)]); P = np.concatenate([[(P[0, 0], -200)], P, [(P[-1, 0], -200)]]); b = (480, 2000, -50, 900, zc - 520, zc + 560)
        f = B.region('side', P); B.arch_lip(P, 32, 8, crest=1.5, box=b, size=26); B.recess(lambda m: f(m) - 32, B.zone((1, 0, 0), .2, b), lambda V: -4.5 * step((V[:, 1] - 330) / 220), size=30, raised=True); B.opening(B.region('side', P), B.zone(None, box=b), 420, size=50, paint_lip=16, direction=(-1, 0, 0)); h = 420
        c = Mesh([(545, 170, zc - h), (545, 520, zc - h), (545, 770, zc - h * .4), (545, 770, zc + h * .4), (545, 520, zc + h), (545, 170, zc + h)], [(0, 1, 2), (0, 2, 3), (0, 3, 4), (0, 4, 5)]); c = c if c.N[0, 0] > 0 else c.flipped(); B.put('Trim', c, color=DARK)


def skirts(B, c):
    """Black lower edge: sills with a blade, the rear valance; the front part gives way to the splitter."""
    a, ea, b, eb = B.take(below(c), None, size=40); z = a.centers()[:, 2]; side = a.keep((z > -380) & (z < 2900)); t = side.inset(-3); B.put('Trim', t, wall(B.shell, eb, 12), color=(20, 20, 22))
    B.put('Trim', blade(B.on(128, [330, 480, 1000, 1500, 2100, 2440, 2560], [1, 5, 5, 5, 5, 4, 1]), 20, 12), color=(18, 18, 20)); return a.keep(z > 2900)


def glasshouse(B):
    """Side windows in one black frame with the slim post, windscreen, rear window."""
    S, F, R = B.cam['S'], B.cam['F'], B.cam['R']; P = soft(DLO, 8, (0, 16)); wz = B.zone((1, .3, 0), .0, (560, 1000, 900, 1420, 700, 2750)); a, _ = B.opening(B.region('S', P), wz, 12, size=60, wall_color=GLOSS)
    glass, frame, _, ef = cut(a.inset(5), B.region('S', P, -px(S, (820, 1100, 1700), 15)), size=60); B.put('Trim', frame, wall(frame, ef, 8), color=GLOSS)
    p, glass, ep, _ = strip(glass, S, [(554, 228), (557, 240), (563, 265), (568, 293), (570, 304)], 7.5, 60); t = p.inset(-2); B.put('Trim', t, wall(t, ep, 6), color=GLOSS); B.put('Glass', glass.inset(3)); out = [(B.region('S', P, 3), B.zone((1, 0, 0), .0))]
    for v, cam, L, n, bx, r, k in (('F', F, SCREEN, (0, 1, 0), (-1, 820, 900, 1420, 260, 1420), 7, 5), ('R', R, REAR_GLASS, (0, 1, .3), (-1, 860, 1040, 1420, 2560, 3500), 8, 5)):
        q = soft(L, r, (0, 1)); z = B.zone(n, .08, bx); a, _ = B.opening(B.region(v, q), z, 12, size=70, wall_color=GLOSS); g, frit, _, _ = cut(a.inset(5), B.region(v, q, -k), size=70); B.put('Trim', frit, color=GLOSS); B.put('Glass', g); out.append((B.region(v, q, 2), z))
    foot = lambda x: np.interp(abs(x), [0, 240, 400, 560, 720], [330, 354, 393, 447, 510])
    for i, (x0, x1) in enumerate(((-600, 20), (-40, 590))):      # wipers rest along the lower edge of the glass
        P = [lookup(B.base, x, foot(x) + 34 + 30 * t) + (0, 13, 0) for t in np.linspace(0, 1, 9) for x in (x0 + (x1 - x0) * t,)]; B.whole['Trim_w%d' % i] = sweep(P, [(-7, -5), (7, -5), (3, 6), (-3, 6)], up=(0, 1, 0)).color(rgb(DARK))
    return out


def bricks(patch, w=44.0, h=19.0, bar=3.6, depth=10.0, color=(30, 30, 32), slope=0.0):
    """Running-bond brick mesh laid over a surface patch, course by course; for B.keep."""
    from scipy.interpolate import LinearNDInterpolator, NearestNDInterpolator
    Q = refine(patch, lambda m: np.zeros(len(m.V)), 30, reach=1e9); X = Q.V[:, :2]; at = LinearNDInterpolator(X, Q.V[:, 2]); on = lambda x, y: np.isfinite(at(x, y)); near = NearestNDInterpolator(X, Q.V[:, 2]); V, F = [], []; x0, x1, y0, y1 = X[:, 0].min(), X[:, 0].max(), X[:, 1].min(), X[:, 1].max(); rows = np.arange(np.ceil(y0 / h) - 1, np.floor(y1 / h) + 2) * h
    def quad(a, b, c, d): n = len(V); V.extend([a, b, c, d]); F.extend([(n, n + 1, n + 2), (n, n + 2, n + 3)])
    for r, y in enumerate(rows):
        xs = np.arange(x0, x1 + 1, 6.0); ok = on(xs, y + slope * xs); i = 0
        while i < len(xs):
            if not ok[i]: i += 1; continue
            j = i
            while j + 1 < len(xs) and ok[j + 1]: j += 1
            if j - i > 3:
                t = np.linspace(xs[i], xs[j], max(2, int((xs[j] - xs[i]) / 150) + 2)); yy = y + slope * t; z = near(t, yy)
                for k in range(len(t) - 1):
                    p, q = np.array([t[k], yy[k], z[k]]), np.array([t[k + 1], yy[k + 1], z[k + 1]]); u = np.array([0, bar / 2, 0]); d = np.array([0, 0, depth]); quad(p - u, q - u, q + u, p + u); quad(p + u, q + u, q + u + d, p + u + d)
            i = j + 1
        for x in np.arange(np.floor(x0 / w), np.ceil(x1 / w) + 1) * w + (r % 2) * w / 2:
            a, b = y + slope * x, y + h + slope * x
            if on(x, a + h * .5):
                lo, hi = (a if on(x, a) else a + h * .4), (b if on(x, b) else b - h * .4); z = near([x, x], [lo, hi]); quad((x - bar / 2, lo, z[0]), (x + bar / 2, lo, z[0]), (x + bar / 2, hi, z[1]), (x - bar / 2, hi, z[1]))
    m = Mesh(np.array(V, float), np.array(F)); f = m.N[:, 2] > .5; m = m.flipped() if f.sum() > len(f) / 2 else m; return facet(m, 30).color(rgb(color))


def nose(B):
    """Black mask between the lamps with its deep shelf, brick mesh, four round lamps, pressed lower intake."""
    F = B.cam['F']; fz = B.zone((.25, 0, -1), -.05, (-1, 960, 100, 800, -1200, -560))
    a, _ = B.opening(B.region('F', soft(MASK, 3)), fz, 260, size=30, wall_color=SATIN, paint_lip=7, direction=(0, 0, 1))
    back = lambda x: np.interp(x, [0, 293, 526, 640, 900], [-785, -752, -712, -690, -680]); X = np.array([0, 60, 150, 293, 410, 526.])
    sheet = lambda dz, x, y0=540, y1=756: grid(np.array([np.stack([x, 0 * x + y, back(x) + dz], 1) for y in np.linspace(y0, y1, 4)]), toward=(300, 650, -3000)); B.put('Trim', sheet(26, X), color=(7, 7, 8)); B.put('Trim', sheet(4, np.array([536, 600, 700, 800, 872.])), color=(19, 19, 21)); B.keep('Trim', bricks(sheet(0, np.linspace(0, 534, 20), 578, 754), color=(52, 52, 55)))
    B.put('Trim', box((9, 200, 60), (534, 652, back(530) + 24)), color=SATIN)
    for x, outer in ((789, 1), (609, 0)): lamp(B, np.array([x, 678., -712]), outer)
    # pressed lower intake: flat floor under it runs out to the paint edge
    def sunk(V): y = np.interp(V[:, 0], [0, 400, 640, 760, 830], [196, 194, 180, 182, 230]); return 34 * step((V[:, 1] - y) / 85) * (1 - .55 * np.exp(-((V[:, 0] - 684) / 13) ** 2))
    B.recess(B.region('F', soft(RECESS, 5)), fz, sunk, size=26)
    for L, r in ((INTAKE, 7), (SLOT, 5)):
        a, _ = B.opening(B.region('F', soft(L, r)), fz, 60, size=30, wall_color=(18, 18, 19)); B.put('Trim', a.inset(58), color=(6, 6, 7)); B.keep('Trim', bricks(a.inset(24), 50, 17.5, 3.4, 9, (52, 52, 55)))


def lamp(B, c, outer):
    """Round lamp in a black tube: white ring light, bowl, projector; the inner one is darker and holds the turn signal."""
    q = lambda p, seg=30: (lambda m: m if m.N[:, 2].mean() < 0 else m.transform(np.diag([1., 1, -1])))(lathe(p, seg).transform(rot('y', 90))).moved(c)
    B.put('Trim', q([(-40, 91), (2, 90), (6, 87), (5, 82), (-6, 80)]), color=(15, 15, 17)); B.put('HeadR', q([(-6, 79.5), (1, 78), (3, 72), (0, 66), (-8, 64.5)])); B.put('Trim', q([(-8, 64.5), (-16, 60), (-30, 52)]), color=(28, 29, 31))
    if outer: B.put('Metal', q([(-28, 53), (-40, 38), (-46, 30)]), color=(120, 123, 129)); B.put('Trim', q([(-30, 33), (-24, 31), (-24, 27), (-30, 26)], 24), color=(14, 14, 16)); B.put('HeadR', q([(-32, 27), (-22, 22), (-16, 13), (-14, .5)], 20))
    else: B.put('Metal', q([(-28, 53), (-46, 40), (-54, 26)]), color=(70, 72, 77)); B.put('Metal', q([(-54, 26), (-48, 17), (-44, 15)], 20), color=(70, 72, 77)); B.put('IndicatorFR', q([(-48, 15), (-42, 13), (-38, 7), (-37, .5)], 16))


# paint edge (top) and lower outline of the splitter, from the middle to the front wheel
SPLIT_T = [(0, 193, -884), (240, 193, -873), (400, 188, -843), (480, 183, -819), (560, 175, -790), (640, 168, -760), (720, 167, -732), (800, 176, -700), (850, 184, -600), (880, 188, -430), (884, 190, -380)]
SPLIT_L = [(0, 118, -923), (240, 116, -906), (400, 118, -888), (480, 127, -890), (560, 121, -889), (640, 104, -870), (720, 100, -838), (790, 106, -812), (850, 121, -782), (896, 129, -690), (906, 134, -560), (904, 134, -400)]


def splitter(B):
    """Black lip under the bumper with the step and the wide flared ends that run back to the wheel."""
    f = lambda P: np.interp(np.linspace(0, 1, 34)[:, None] * [1, 1, 1], [0, 1], [0, 1]) * 0 + np.stack([np.interp(np.linspace(0, 1, 34), (lambda L: L / L[-1])(np.r_[0, np.cumsum(np.linalg.norm(np.diff(np.array(P, float), axis=0), axis=1))]), np.array(P, float)[:, i]) for i in range(3)], 1)
    U, L = f(spline(SPLIT_T, 3)), f(spline(SPLIT_L, 3)); a = np.pi / 2 * np.clip(L[:, :1] / 906, 0, 1) ** 4; o = np.concatenate([np.sin(a), 0 * a, -np.cos(a)], 1); h = np.interp(L[:, 0], [0, 400, 480, 640, 800, 900], [40, 40, 36, 34, 30, 34])[:, None] * (0, 1, 0)
    rows = [U - o * 14 + (0, 9, 0), U + o * 3 + (0, 3, 0), U * .5 + (L + h) * .5 + (0, 3, 0), L + h - o * 12, L + h - o * 3 - (0, 4, 0), L + o * 1 + (0, 8, 0), L - o * 1, L * (.97, 1, 1) - o * 90 * (.3, 1, 1) + (0, 4, 0)]; B.put('Trim', grid(np.array(rows), (30, 30, 32), hard=34, toward=(300, 160, -4000)))


# heights of the bonnet, measured in photos F, G and K: crowned dome with its shoulder at 205 mm, flat planes beside it
HOOD_X = [0, 110, 204, 300, 430, 560, 690, 803]
HOOD_Y = {-700: (888, 886, 880, 874, 866, 852, 832, 805), -615: (922, 917, 903, 893, 882, 868, 849, 828), -530: (945, 940, 924, 908, 893, 880, 861, 840), -405: (972, 966, 948, 926, 902, 886, 871, 857),
          -318: (983, 977, 962, 937, 909, 889, 877, 870), -227: (991, 985, 972, 947, 916, 897, 882, 882), -85: (999, 994, 982, 960, 925, 908, 892, 897), 22: (1003, 999, 988, 967, 930, 913, 898, 908), 122: (1007, 1003, 993, 973, 934, 919, 906, 917)}
RIDGE, IN, OUT = ([-790, -679, -619, -524, -450], [72, 149, 176, 208, 215]), ([-405, -277, -153, -51, 122, 220], [436, 418, 412, 402, 374, 360]), ([-227, -198, -162, -85, 22, 84, 200], [677, 690, 698, 700, 694, 690, 676])      # (z, x) of the edges
LIP = [(436, -405), (470, -381), (555, -316), (640, -254), (676, -226)]      # front edge of the vent, runs outwards and back


def bonnet(B):
    """Dome that starts at the mesh-filled scoop, trough between two ridges in front of it, two sunk vents that open to the rear, shut line."""
    from scipy.interpolate import RegularGridInterpolator as Grid
    F = B.cam['F']; hz = B.zone((0, 1, -.1), .2, (-1, 900, 560, 1060, -960, 760)); m = B.groove(B.region('F', soft(HOOD, 4, (0, 9, 10, 11, 12))), hz, 4.5 * F.scale((500, 850, -600)), 14, 90)
    m = refine(m, lambda q: np.zeros(len(q.V)), 19); mouth = lambda x: -478 - 52 * (np.abs(x) / 204) ** 2; Zs = sorted(HOOD_Y); T = Grid((np.array(Zs, float), np.array(HOOD_X, float)), np.array([HOOD_Y[z] for z in Zs], float), method='pchip')
    def d(V):
        x, z = np.abs(V[:, 0]), V[:, 2]; t = T(np.stack([np.clip(z, Zs[0], Zs[-1]), np.clip(x, 0, 803)], 1)); out = np.clip(V[:, 1] - t, 0, None) * step((z + 800) / 110) * step((340 - z) / 215) * step((800 - x) / 140); y = V[:, 1] - out
        roll = 18 * np.clip(1 - (x / 204) ** 2, 0, 1) * np.exp(-np.clip(z - mouth(x), 0, 999) / 42) * (z >= mouth(x)); floor = np.interp(z, [-800, -700, -615, -500], [860, 875, 881, 884]); ridge = np.interp(z, *RIDGE)
        ramp = np.clip(y - floor, 0, None) * step((ridge - x) / 30) * (z < mouth(x)); s = z - np.interp(x, [p[0] for p in LIP], [p[1] for p in LIP])
        inner, outer = np.interp(z, *IN), np.interp(z, *OUT); vent = np.where((s > 0) & (x > 340), np.interp(s, [0, 60, 170, 320, 540], [31, 29, 18, 10, 0]) * step((x - inner) / 26) * step((outer - x) / 26 + (z < -224)), 0); return out + ramp + roll + vent
    # three pieces: behind the mouth, in front of it, and the vents behind their lips, so that every edge stays sharp
    X = np.linspace(0, 206, 15); front = [(-20, mouth(0))] + [(x, mouth(x)) for x in X] + [(176, -619), (149, -679), (72, -790), (40, -830), (-20, -830)]; low, hi, _, _ = cut(m, B.region('top', front), size=17)
    lip = LIP; back = spline(lip, 4).tolist() + [(690, -198), (698, -162), (700, -85), (694, 22), (690, 84), (676, 200), (560, 290), (366, 170), (374, 122), (402, -51), (412, -153), (418, -277)]; sunk, hi, es, eh = cut(hi, B.region('top', back), size=18)
    edge = lambda q, z, x: np.abs(np.abs(q.V[:, 0]) - np.interp(q.V[:, 2], z, x)); sunk = refine(sunk, lambda q: np.minimum(edge(q, IN[0], IN[1]), edge(q, OUT[0], OUT[1])) - 15, 8, reach=9); low = refine(low, lambda q: edge(q, RIDGE[0], RIDGE[1]) - 17, 9, reach=9)
    a, b, c = press(low, lambda V: d(V - (0, 0, .5))), press(hi, lambda V: d(np.where((np.abs(V[:, :1]) < 206) & (V[:, 2:] < -440), V + (0, 0, .6), V - (0, 0, .6)))), press(sunk, lambda V: d(V + (0, 0, .6)))
    # wall behind the vent lip
    from scipy.interpolate import NearestNDInterpolator as I
    p = np.array(spline(lip, 4)); y = lambda M, q: I(M.V[:, [0, 2]], M.V[:, 1])(q[:, 0], q[:, 1]); y1, y0 = y(b, p - (0, 1)), y(c, p + (0, 1)); ok = y1 - y0 > 1.5; p, y1, y0 = p[ok], y1[ok], y0[ok]; L = lambda yy, dz: np.stack([p[:, 0], yy, p[:, 1] + dz], 1); B.put('Trim', grid(np.array([L(y1, 0), L(y1 - 5, -3), L(y0 + 1, -26)]), (10, 10, 11), toward=(600, 1100, 900))); B.put('Trim', grid(np.array([L(y0, 1), L(y0, -27)]), (10, 10, 11), toward=(600, 2000, -400)))
    t = np.linspace(443, 673, 18); w = np.interp(t, [443, 456, 480, 560, 640, 673], [90, 150, 170, 150, 105, 30]); lz = np.interp(t, p[:, 0], p[:, 1]); hole, c, eh, ec = cut(c, B.region('top', np.concatenate([np.stack([t, lz - 4], 1), np.stack([t, lz + w], 1)[::-1]])), size=14); B.put('Body_hood', b, c); B.put('Trim', wall(c, ec, 90), hole.inset(88), color=(6, 6, 7))
    # mouth: rounded upper lip, slanted opening with the brick mesh down to the front end of its floor
    Z = mouth(X); y1, y0 = I(b.V[:, [0, 2]], b.V[:, 1])(X, Z + 3), I(a.V[:, [0, 2]], a.V[:, 1])(X, Z - 3); x0 = X * 152 / 206; zf = -606 + 0 * X; yf = I(a.V[:, [0, 2]], a.V[:, 1])(x0 * .9, zf); L = lambda *q: np.stack([np.stack(p, 1) for p in q], 1)
    B.put('Body_hood', grid(L((X, y1, Z), (X, y1 - 6, Z - 2), (X, y1 - 10, Z + 3)), toward=(0, 950, -900))); face = lambda k, h: (X * (1 - k) + x0 * k, (y1 - 9) * (1 - k) + (yf + 2) * k - h, (Z + 2) * (1 - k) + zf * k + h * .6)
    pit, a, _, ea = cut(a, B.region('top', [(-20, -606), (150, -606), (180, -548), (184, -400), (-20, -400)]), size=12); B.put('Body_hood', a); B.put('Trim', wall(a, ea, 46), pit.inset(44), color=(6, 6, 7)); B.keep('Trim', bricks(grid(L(*[face(k, 24) for k in np.linspace(1, 0, 5)]), toward=(0, 1500, -900)), 40, 15, 3.2, 8, (20, 20, 22)))


def sides(B):
    """Doors with flush handles, bumper seams, side markers, fuel door on the left."""
    S = B.cam['S']; side = B.zone((1, 0, 0), .15); k = px(S, (900, 600, 1200), 1); B.put('Body_door', B.groove(B.region('S', soft(DOOR, 4, (0, 9, 10, 17, 18, 19))), side, 5.5 * k, 14, 90))
    cup, d, _, ec = cut(join(*B.parts['Body_door']), B.region('S', soft([(535, 314.6), (561.5, 313.8), (562.5, 317), (558, 320.5), (549, 321), (540, 318.5)], 1.2)), size=22); B.parts['Body_door'] = [d]; top = S(d.V[ec].mean(1))[:, 1] < 315.6; B.put('Trim', wall(d, ec[top], 20), color=DARK); B.put('Body_door', wall(d, ec[~top], 1.5)); y = cup.V[:, 1]; B.put('Body_door', press(cup, lambda V: 1.5 + 18 * step((V[:, 1] - y.min() - 2) / (np.ptp(y) - 4))))
    B.seam('G', [(294, 364.5), (300, 365.5), (306, 369), (315, 382), (322, 398), (328, 413), (332, 421), (338, 426), (348, 425), (366, 423)], 5 * px(B.cam['G'], (850, 650, -600), 1), B.zone(None, box=(640, 1000, 450, 880, -800, -330)), size=36)
    B.seam('S', [(872, 300), (870, 325), (866, 350), (860, 365), (852, 370), (820, 372), (785, 373.5)], 4 * k, B.zone((.8, .2, .1), .1, (700, 1000, 420, 950, 3250, 3900)), size=36)
    for L, part, c, bx in (([(89, 378), (123, 379), (122, 383), (91, 383)], 'IndicatorFR', None, (600, 1000, 330, 480, -760, -380)), ([(816, 382), (852, 380), (850, 384.5), (818, 386)], 'Trim', (150, 20, 18), (600, 1000, 430, 620, 3300, 3860))):
        a, _ = B.opening(B.region('S', soft(L, .5)), B.zone((1, 0, 0), .1, bx), 5, size=20, wall_color=DARK); B.put(part, a.inset(1), color=c)
    c = pierce(B.base, 3042, 987, (2, 1)); i = np.argmin(np.linalg.norm(B.base.V - c, axis=1)); n = B.base.N[i]; M = rot('z', np.degrees(np.arctan2(n[1], n[0]))) @ rot('y', -np.degrees(np.arctan2(n[2], np.hypot(n[0], n[1])))); w = [q if q.N[:, 0].mean() > 0 else q.flipped() for q in (lathe([(-8, 73), (7, 72), (11, 68), (11, 61), (5, 58)], 32).color(rgb((24, 24, 26))), lathe([(5, 58), (8, 54), (10, 20), (10, .5)], 28).color(rgb((17, 17, 19))), box((8, 13, 62), (12, 0, 0), 4).color(rgb((44, 44, 47))))]
    f = join(*w).transform(M).moved(c); f.V[:, 0] *= -1; f.N[:, 0] *= -1; f.F = f.F[:, ::-1]; B.whole['Trim_fuel'] = f


def tail(B, val):
    """Black band with the two glowing loops, boot shut lines, plate hollow, valance with flat tail pipes."""
    T = B.cam['T']; rz = B.zone((.3, 0, 1), -.05, (-1, 960, 640, 1010, 3640, 4200)); a, _ = B.opening(B.region('T', soft(BAND, 6, (0, 11))), rz, 46, size=26, wall_color=GLOSS); a = a.inset(42); P, Q = soft(LOOP, 3), soft(INNER, 2)
    pod, band, ep, _ = cut(a, B.region('T', P, 8), size=22); B.put('Trim', band, color=(21, 21, 23)); pod = pod.inset(-4); B.put('Trim', wall(pod, ep, 5), color=GLOSS); lens, rim, el, er = cut(pod, B.region('T', P), size=16); B.put('Trim', rim, wall(rim, er, 5), color=GLOSS)
    gap, lens, eg, eb = strip(lens.inset(3), T, [(690, 290), (692, 306), (687.5, 330), (688, 361), (686, 380)], 3.2, 16); B.put('Trim', gap.inset(8), wall(lens, eb, 8), color=(4, 4, 5)); core, ring, ec, ek = cut(lens, B.region('T', Q), size=14); mid = lambda m: T(m.centers())[:, 0] > 689; ring = ring.inset(-4); B.put('Trim', wall(ring, ek, 9), color=(60, 12, 12))
    B.put('TailR', ring.keep(mid(ring))); B.put('BrakeR', ring.keep(~mid(ring))); core = core.inset(4); bar, core, eb, _ = cut(core, B.region('T', Q, -7.5), size=12); out = mid(bar); B.put('Trim', core, color=(26, 15, 17)); B.put('IndicatorRR', bar.keep(out)); B.put('ReverseR', bar.keep(~out))
    dz = B.zone((0, 1, .3), .0, (-1, 900, 890, 1200, 3000, 3990)); B.seam('T', [(797, 225), (796, 247), (794, 287)], 5 * px(T, (670, 930, 3900), 1), B.zone(None, box=(600, 760, 890, 1010, 3700, 3990)), size=30); B.seam('top', [(-10, 3330), (400, 3308), (640, 3262), (700, 3262), (706, 3330), (700, 3560), (690, 3760), (680, 3880)], 5, dz, size=40)
    H = [(-20, 440), (252, 440), (249, 452), (229, 487), (205, 543), (189, 562), (163, 568), (-20, 568)]; B.recess(B.region('rear', soft(H, 10, (0, 1, 2, 7))), B.zone((0, 0, 1), .1, (-1, 400, 380, 640, 3800, 4200)), lambda V: hollow(V[:, 0], V[:, 1], 446, 44 / 120, (249, 452, .87, .49)), size=22)
    # valance: reflectors, arches for the pipes, sensors
    r = val.copy(); f = B.region('rear', soft([(404, 443), (622, 449), (622, 431), (424, 418)], 4)); lens, r, el, er = cut(r, f, size=22); B.put('Trim', lens.inset(3), wall(r, er, 4), color=(140, 14, 16)); lip = B.region('rear', soft([(384, 180), (384, 283), (396, 309), (422, 325), (498, 330), (599, 331), (621, 321), (636, 296), (640, 180)], 5)); r = refine(r, lambda m: np.abs(lip(m) - 6) - 14, 9, reach=9)
    r = press(r, lambda V: -11 * step(1 - np.abs(lip(Mesh(V, r.F, r.N)) - 6) / 15)); hole, r, _, er = cut(r, lip, size=20); B.put('Trim', r, color=(33, 33, 35)); B.put('Trim', wall(r, er, 170, direction=(0, 0, -1)), color=(12, 12, 13)); flat_tip(B)
    for x, y in ((236, 392), (662, 402)): i = np.argmin(np.hypot(r.V[:, 0] - x, r.V[:, 1] - y) + 1e6 * (r.V[:, 2] < 3600)); p, n = r.V[i], r.N[i]; B.put('Trim', lathe([(0, 11.5), (1.6, 11), (1.2, 9.5)], 14).transform(rot('y', np.degrees(np.arctan2(n[0], n[2])) - 90)).moved(p), color=(18, 18, 20))


def flat_tip(B):
    """Wide flat tail pipe with a rolled edge, dark inside."""
    P = rounded([(418, 288), (421, 308), (438, 311), (589, 317), (604, 313), (613, 290), (609, 277), (429, 267)], 7, 2); c = P.mean(0); n = len(P); R = [np.c_[c + (P - c) * k, np.full(n, z) + (P[:, 1] - 290) * .25] for k, z in ((.97, 3750), (1.0, 3934), (.985, 3941), (.95, 3939), (.93, 3904), (.92, 3790))]; G = np.array(R)[:, list(range(n)) + [0]]
    m = grid(G[:3], hard=40); q = m.V[:, :2] - c; m = m if (m.N[:, :2] * q).sum() > 0 else m.flipped(); B.put('Metal', m, color=(112, 113, 118)); m = grid(G[2:], hard=40); q = m.V.copy(); q[:, :2] -= c; m = m if (m.N[:, :2] * q[:, :2]).sum() < 0 else m.flipped(); B.put('Trim', m.keep(m.centers()[:, 2] < 3924), color=(9, 9, 10)); B.put('Metal', m.keep(m.centers()[:, 2] >= 3924), color=(112, 113, 118))
    e = R[-1]; d = Mesh(np.r_[[e.mean(0)], e], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Trim', d if d.N[0, 2] > 0 else d.flipped(), color=(3, 3, 4))


# spoiler: upper edge, ends as a ridge falling to the low corner on the wing; lower edge (x, height); foot on the deck (x, z); height of the crest above the edge
SPOILER = [((0, 1064, 3922), (0, 966), (0, 3624), 5), ((300, 1062, 3912), (300, 966), (290, 3612), 5), ((560, 1055, 3888), (570, 966), (530, 3594), 5), ((622, 1050, 3877), (650, 965), (612, 3584), 4), ((650, 1042, 3871), (688, 965), (668, 3581), 3), ((676, 1026, 3864), (710, 964), (712, 3596), 1), ((700, 1008, 3856), (727, 964), (738, 3640), 0), ((727, 986, 3847), (741, 964), (751, 3715), 0), ((749, 970, 3838), (750, 964), (753, 3800), 0)]


def spoiler(B):
    """Black boot spoiler over the full width: concave face, sharp edge, flat ramps at the ends outside the falling ridge."""
    f = lambda i, n=3: np.concatenate([a + (b - a) * np.linspace(0, 1, n, endpoint=False)[:, None] for L in (np.array([s[i] for s in SPOILER], float).reshape(len(SPOILER), -1),) for a, b in zip(L[:-1], L[1:])] + [np.array(SPOILER[-1][i], float).reshape(1, -1)]); U, L, foot, crest = (f(i) for i in range(4)); G = []; m = B.base
    W = np.array([pierce(m, x, y, (0, 1)) for x, y in L]); W[-1] = (752, 964, 3836); W[-3:-1] = [W[-4] + (W[-1] - W[-4]) * t for t in (1 / 3, 2 / 3)]; d = np.gradient(U, axis=0); n = norm(np.stack([-d[:, 2], 0 * d[:, 0], d[:, 0]], 1)); n[0] = (0, 0, 1); a3 = np.stack([foot[:, 0], 0 * foot[:, 0], foot[:, 1]], 1)
    for u, w, a, h, k in zip(U, W, a3, crest[:, 0], n):
        e = min(1., (u[1] - 960) / 60); on = lambda s: lookup(m, *(a * (1 - s) + u * s)[[0, 2]])[1]; y0 = on(0) + 4; at = lambda s, dy=0: (a * (1 - s) + u * s) * (1, 0, 1) + (0, max(y0 + (u[1] - y0) * s, on(s) + 3) + dy, 0)
        G.append([at(0, -14) * (.984, 1, 1), at(0, 0), at(.35, h * .7), at(.65, h), at(.9, h * .5), u, u + k * 2 * e - (0, 6 * e, 0), u - k * 6 * e - (0, 13 * e, 0), u * .5 + w * .5 - k * 3 * e, w + k * 12 * e + (0, 6 * e, 0), w + k * 8 * e, w - k * 14 - (0, 2, 0)])
    B.put('Trim', grid(np.array(G), (27, 27, 29), hard=44, toward=(0, 1500, 4600)))


def wing_mirror(B):
    """Egg-shaped housing in body colour on a conical foot, glass to the rear."""
    c = np.array([1012., 1003, 1126]); n, R = 18, []; a = np.arange(n) * 2 * np.pi / n; ring = lambda s, z, dy=0: np.stack([c[0] + 112 * s * np.cos(a) * (1 - .10 * np.sin(a)), c[1] + dy + 66 * s * np.sin(a), np.full(n, c[2] + z) + 22 * np.cos(a) * -s * .8], 1)
    P = [(-92, .12), (-84, .36), (-66, .62), (-36, .84), (4, .97), (44, 1), (66, .97)]; G = np.array([ring(s, z) for z, s in P])[:, list(range(n)) + [0]]; B.put('Body_mirror', grid(G, hard=50)); m = B.parts['Body_mirror'][-1]; B.parts['Body_mirror'][-1] = m if ((m.V - c) * m.N).sum() > 0 else m.flipped(); o = ring(.12, -92); q = Mesh(np.r_[[o.mean(0) - (0, 0, 3)], o], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Body_mirror', q if q.N[0, 2] < 0 else q.flipped())
    e, g = ring(.97, 66), ring(.88, 58); close = list(range(n)) + [0]; l = grid(np.array([e, g])[:, close]); B.put('Trim', l if l.N[:, 2].mean() > 0 else l.flipped(), color=GLOSS); d = Mesh(np.r_[[g.mean(0)], g], [(0, i + 1, (i + 1) % n + 1) for i in range(n)]); B.put('Metal', d if d.N[0, 2] > 0 else d.flipped(), color=(120, 134, 150))
    foot = pierce(B.base, 1062, 893, (2, 1)); pt = [foot + (-6, -4, 0), foot + (14, 6, 4), (932, 926, 1086), (972, 958, 1112)]; o = rounded([(-44, -25), (44, -25), (44, 25), (-44, 25)], 22, 3); B.put('Body_mirror', sweep(spline(pt, 3), o, up=(0, 1, 0), scale=np.interp(np.linspace(0, 1, 10), [0, .3, 1], [1.12, 1.0, .82]))); B.put('Trim', sweep([foot + (-10, -7, 0), foot + (3, 1, 1)], o, up=(0, 1, 0), scale=[1.26, 1.24]), color=DARK)


def wheels():
    """Modelled as right-hand wheels: hub centre at the origin, outer face towards +x."""
    out = {}
    for n in ('Wheel', 'Rear'):
        ty = tyre(364, 285, 272, 40); ri, cap = y7_wheel(272, 250); d, c = brake(272, disc=.76, color=(168, 22, 20), angle=0 if n == 'Wheel' else 180); out[n + 'Tire'], out[n + 'Rim'], out[n + 'Disc'], out[n + 'Caliper'] = [m.moved((285 / 2, 0, 0)) for m in (ty, ri, d, join(c, cap))]
    return out


def y7_wheel(rim, width, n=7, bevel=(.026, 8), thick=30, size=13):
    """Seven broad spokes that fork halfway: fourteen even ends at the rim, five bright nuts round a small cap. One seventh is cut, then repeated."""
    gap = [(.962, 14.6), (.80, 13.9), (.66, 12.9), (.54, 12.6), (.44, 14.0), (.385, 18.0), (.36, 25.7)]; gap += [(r, 51.43 - a) for r, a in gap[-2::-1]]; fork = [(.962, 11.2), (.80, 8.6), (.68, 5.2), (.60, 2.6), (.575, 0)]; fork += [(r, -a) for r, a in fork[-2::-1]]
    R = rim - 12; st = 2 * np.pi / n; pr = np.array([(1, 5), (.92, 7), (.72, 14), (.50, 24), (.32, 30), (.24, 31), (.10, 31)], float); r = np.linspace(1, .10, 16); d = np.interp(-r, -pr[:, 0], pr[:, 1]); disc = lathe(np.stack([-d, r * R], 1), n * 8); disc = disc if disc.N[:, 0].mean() > 0 else disc.flipped(); c = disc.centers(); disc = disc.keep((np.arctan2(c[:, 2], c[:, 1]) > 0) & (np.arctan2(c[:, 2], c[:, 1]) < st))
    P = [np.array([(q * R * np.cos(np.radians(a) + t), q * R * np.sin(np.radians(a) + t)) for q, a in w]) for w, t in ((gap, 0), (fork, 0), (fork, st))]; f = lambda m: np.min([sd_poly(m.V[:, 1:], p) for p in P], 0); b = bevel[0] * R; ring, face, _, _ = cut(disc, lambda m: f(m) - b, size=size); _, ring, _, e = cut(ring, f, size=size)
    V = ring.V.copy(); V[:, 0] -= np.clip(1 - f(ring) / b, 0, 1) * bevel[1]; edge = Mesh(V, ring.F); one = join(face, edge, wall(edge, e, thick, direction=(-1, 0, 0))); m = join(rim_barrel(rim, width), *[one.transform(rot('x', np.degrees(k * st))) for k in range(n)]); m.C = None
    nuts = [lathe([(-34, 14), (-19, 13), (-13, 9), (-12, .5)], 8).moved((0, R * .205 * np.cos(a), R * .205 * np.sin(a))).color(rgb((190, 192, 198))) for a in np.radians(np.arange(5) * 72 + 10)]; return m, join(lathe([(-36, .115 * R), (-24, .115 * R), (-20, .10 * R), (-20, .5)], 22).color(rgb((34, 35, 38))), *nuts)


def cabin(B, glassy):
    import brawler
    from interior import Cabin, build as interior
    c = Cabin(kit=brawler, driver=-372, wheel_at=(882, 1112), wheel_tilt=24., wheel_r=186, dash_top=985, dash_z0=640, dash_z1=965, dash_half=742, door_x=762, belt=945, seat_y=490, seat_z=1610, head=1190, rear_z=2420, tunnel_w=250, console_y=600, lever_at=(-30, 612, 1215), lining_error=2.2, cluster=(300, 112), screen=(172, 126), cowl=(575, 700), seat_color=(28, 28, 30), seat_mid=(104, 22, 24), trim=(96, 97, 101), line_to=2800, shelf=(500, 1030, 3150), bright=(170, 171, 175))
    parts, B.empties = interior(c, B.base, glassy, header=(1335, 1255), doors=(720, 2090), end=2720); B.whole.update(parts); B.cabin = c


def build(levels=2):
    c = cage(); B = Builder(c.surface(levels, shape=shape)); B.cam = cameras(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fury_cams.json'))
    undercut(B, c); arches(B); val = skirts(B, c); glassy = glasshouse(B); nose(B); bonnet(B); splitter(B); sides(B); tail(B, val); spoiler(B); wing_mirror(B); plates(B, (0, 455, -976), rot('x', 2) @ rot('y', 180), (0, 476, 4004), rot('x', 6)); cabin(B, glassy)
    y = lookup(B.base, 0, 2560)[1]; B.whole['Body_roof'] = facet(hull(np.array([(sx * w, y + h, z) for sx in (-1, 1) for w, h, z in ((28, -8, 2475), (33, -8, 2540), (28, -8, 2640), (22, 7, 2520), (15, 17, 2560), (8, 25, 2596), (8, 25, 2612), (17, 8, 2632))])), 40)
    u = Mesh([(-600, 205, -790), (600, 205, -790), (560, 190, 440), (800, 165, 440), (800, 180, 2500), (560, 200, 2500), (600, 300, 3900), (-600, 300, 3900), (-560, 200, 2500), (-800, 180, 2500), (-800, 165, 440), (-560, 190, 440)], [(0, 1, 2), (0, 2, 11), (10, 3, 4), (10, 4, 9), (8, 5, 6), (8, 6, 7)]); u = u if u.N[0, 1] < 0 else u.flipped(); B.whole['Trim_under'] = u.color(rgb(DARK))
    B.empties.update({'LightbarMount': ((0, lookup(B.base, 0, 1820)[1], 1820), (0, 1, 0)), 'ExhaustL': ((-515, 292, 3955), (0, 0, 1)), 'ExhaustR': ((515, 292, 3955), (0, 0, 1)), 'SpoilerMount': (tuple(lookup(B.base, 0, 3740)), (0, 1, 0)), 'PushbarMount': ((0, 420, -985), (0, 0, -1))})
    B.wheels = wheels(); return B


RED_SIGNALS = True
SLIM = {**{n: dict(error=1.6, bend=4) for n in ('Body', 'Body_door')}, 'Body_hood': dict(error=1.8, bend=5), 'Trim': dict(error=3.4, angle=28), 'Interior': dict(error=1.45), 'WheelTire': 1.6, 'RearTire': 1.6, 'Metal': dict(error=1.6), 'HeadR': 1.6, 'WheelRim': 2, 'RearRim': 2, 'Body_mirror': 1.6}   # triangle reduction
AXLES = {'F': (1625 / 2, 364, 0), 'R': (1618 / 2, 364, WB)}
