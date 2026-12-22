"""`warden`: Dodge Charger R/T Scat Pack (2015 to 2023)."""
import numpy as np
from warden_body import *
from warden_body import cage, shape
from kit import brake, cast_wheel, honeycomb, tyre


def build(levels=2):
    B = start(cage(), levels); base = B.shell.copy()
    sides(B); glassy = screens(B); rear_lamps(B); shut_lines(B); mirrors(B)
    B.wheels = wheels(); return B


def wheels():
    W = [[(.33, 180), (.47, 165), (.72, 158.5), (.955, 158), (.955, 202), (.72, 201.5), (.47, 195)], [(.44, 0), (.50, -6), (.72, -9.5), (.955, -10.5), (.955, 10.5), (.72, 9.5), (.50, 6)]]
    ri, cap = cast_wheel(280, 235, W, 5, lug=.26, turn=0); ty = tyre(364, 245, 280); d, c = brake(280, color=(120, 14, 16), inset=88); s = 245 / 2; m = lambda x: x.moved((s, 0, 0)); return {'WheelTire': m(ty), 'WheelRim': m(ri), 'WheelDisc': m(join(d, cap)), 'WheelCaliper': m(c)}
