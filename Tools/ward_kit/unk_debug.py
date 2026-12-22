# quick look at one sculpt without baking: blender -b --factory-startup --python unk_debug.py -- oni|cart
import sys, os
WK = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, WK)
import spell_unknown as SU
from unknown_lib import *
which = sys.argv[-1]
N.clear()
if which == "oni":
    red = m_lacquer("LacRed", (0.36, 0.030, 0.020), under=(0.05, 0.035, 0.03), chip=0.75, rough=(0.20, 0.40))
    objs = [sculpt("oni", (-2.0, -2.0, -1.75), (2.0, 2.0, 1.0), 0.03, SU.oni_mask, red, 15500)]
else:
    objs = [sculpt("face", (-1.75, -1.75, -1.75), (1.75, 1.75, 0.85), 0.03, SU.cart_face, m_skin("CartSkin"), 16800)]
print(shot("_dbg_" + which, objs, (0.12, 1.0, 0.02), 640, 1.25))
