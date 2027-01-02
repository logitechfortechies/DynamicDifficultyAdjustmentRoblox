# blocks.py (Jan 2 2027, Alex: "still they should look blocky, like roblox") - the same ideas in Roblox blocks
import numpy as np
from sdf import Field
V = lambda *a: np.array(a, float)
def Rx(d): c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array(((1, 0, 0), (0, c, -s), (0, s, c)))
def Ry(d): c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array(((c, 0, s), (0, 1, 0), (-s, 0, c)))
def Rz(d): c, s = np.cos(np.radians(d)), np.sin(np.radians(d)); return np.array(((c, -s, 0), (s, c, 0), (0, 0, 1)))
def skin(F, amp=.006, seed=1):
    w = 1 - np.abs(F.noise(2.2, seed + 5, 2)) * 2.4; bone = F.m[..., 1]
    F.d += (amp * F.noise(2.4, seed, 3) - .010 * np.clip(w - .78, 0, 1) * 3) * (1 - bone)
def spike(F, a, b, w, k=.03, mat='k', tip=.08): F.add(F.bar(a, b, w, w, .012, tip=tip), k, mat)
def tooth(F, a, b, w=.115, mat='b'): F.add(F.bar(a, b, w, w * .8, .012, up=(0, 0, 1), tip=.22), .012, mat)
def sockets(F, y=.10, x=.23, z=-.60, s=(.135, .10, .16), slant=14, mat='d'):
    for q in (-1, 1): F.cut(F.box((q * x, y, z), s, .03, Rz(q * slant)), .025, mat)
def neckblock(F, y0=-.5, y1=-.85, w=.44): F.add(F.box((0, (y0 + y1) / 2, .10), (w / 2, (y0 - y1) / 2 + .08, w / 2), .07), .06)

def head_kuchi(h=.014):
    """cut through from ear to ear: the lower half of the block hangs open"""
    F = Field((-.85, -1.35, -1.15), (.85, .85, .9), h)
    F.add(F.drum((0, .16, 0), .61, .49, .20), .02); F.cut(F.box((0, -.42, 0), (.9, .12, .9), .01), .03, 'r') # upper block, flat below
    F.add(F.box((0, .33, -.55), (.40, .055, .10), .04), .08) # brow
    sockets(F)
    for q in (-1, 1): F.cut(F.box((q * .055, -.11, -.62), (.028, .06, .08), .012), .02, 'd')
    R = Rx(-27); jc = V(0, -.80, -.14)
    F.add(F.drum(jc, .57, .17, .11, R), .02); F.cut(F.drum(jc + R @ V(0, .13, -.03), .42, .13, .05, R), .04, 'r')
    for q in (-1, 1): F.add(F.bar((q * .50, -.22, .18), (q * .49, -.72, .12), .16, .26, .05), .06); F.add(F.bar((q * .50, -.25, -.10), (q * .47, -.74, -.14), .05, .09, .02), .05, 'r')
    F.tube([V(0, -.62, .1), V(.02, -.72, -.38), V(.07, -.94, -.78), V(.05, -1.22, -.86)], [.15, .15, .12, .05], .04, 'd', (1.2, .55, 1))
    for i, a in enumerate(np.linspace(-82, 82, 11)):
        q = np.radians(a); p = V(np.sin(q) * .50, -.30, -np.cos(q) * .50); L = (.20, .27, .18)[i % 3]; tooth(F, p, p + V(0, -L, 0))
    for i, a in enumerate(np.linspace(-78, 78, 10)):
        q = np.radians(a); p = jc + R @ V(np.sin(q) * .475, .12, -np.cos(q) * .475); tooth(F, p, p + R @ V(0, (.22, .16, .25)[i % 3], 0))
    neckblock(F, -.55, -1.25, .46); skin(F, seed=3); return F.mesh()

def head_rokuro(h=.015):
    """the long neck: square bones, one after the other, and the block head hangs in front"""
    F = Field((-.8, -1.0, -.85), (.8, .85, 2.1), h); F.add(F.drum((0, .10, 0), .60, .55, .20), .02); F.add(F.box((0, .30, -.55), (.40, .05, .10), .04), .08); sockets(F, .08, slant=-16)
    F.cut(F.box((0, -.30, -.56), (.30, .12, .22), .03), .02, 'd')
    for i, x in enumerate(np.linspace(-.24, .24, 5)): tooth(F, (x, -.16, -.55), (x, -.30 - .04 * (i % 2), -.56), .10)
    for i, x in enumerate(np.linspace(-.19, .19, 4)): tooth(F, (x, -.44, -.55), (x, -.31, -.56), .10)
    P = [V(0, -.10, .50), V(0, .02, .86), V(0, .04, 1.20), V(0, -.08, 1.50), V(0, -.36, 1.72), V(0, -.70, 1.82)]
    for i in range(5): F.add(F.bar(P[i], P[i + 1], .26, .26, .05), .03)
    for i in range(5):
        c = (P[i] + P[i + 1]) / 2; d = P[i + 1] - P[i]; d /= np.linalg.norm(d); n = np.cross((1, 0, 0), d); n = n if n[1] > 0 else -n
        F.add(F.bar(c - d * .09, c + d * .09, .42, .42, .05), .02); F.add(F.bar(c + n * .15, c + n * .36, .13, .15, .02, tip=.5), .02, 'b')
    F.add(F.box((0, -.78, 1.78), (.30, .12, .28), .05), .05); skin(F, seed=11); return F.mesh()

EYES_H = [(-.25, .18, .085), (.22, .26, .07), (.0, .45, .055), (-.42, .42, .05), (.44, .02, .055), (-.08, -.06, .065), (.20, -.20, .05), (-.40, -.16, .045), (.36, .50, .045)]
def head_hyaku(h=.014):
    """no mouth, no nose: the block opens in square eyes"""
    F = Field((-.85, -1.0, -.85), (.85, 1.1, .85), h); F.add(F.drum((0, .10, 0), .61, .57, .20), .02)
    F.add(F.box((.30, .58, .10), (.30, .22, .32), .07, Rz(-12)), .05); F.add(F.box((-.40, .36, .34), (.26, .26, .24), .07, Ry(20)), .05)
    for (x, y, z), hf, r in (((.30, .84, .1), (.13, .12, .13), -12), ((-.48, .66, .36), (.11, .10, .11), 16)): F.add(F.box((x, y, z), hf, .03, Rz(r)), .02, 'k')
    F.eyes = []
    for x, y, r in EYES_H:
        i = ((np.array([x, y, 0]) - F.lo) / F.h).astype(int); line = F.d[i[0], i[1], :]; z = F.lo[2] + np.argmax(line < 0) * F.h
        F.add(F.box((x, y, z + .01), (r * 1.5, r * 1.35, .05), .02), .02); F.cut(F.box((x, y, z - .03), (r * 1.08, r * .85, .09), .015), .012, 'd'); F.eyes.append((x, y, z + .025, r * .82))
    F.cut(F.box((0, -.36, -.62), (.26, .016, .09), .008), .02, 'd')
    for x in np.linspace(-.21, .21, 6): F.add(F.bar((x, -.29, -.585), (x + .01, -.43, -.585), .035, .03, .008), .01, 'd')
    neckblock(F, -.4, -.85); skin(F, seed=21); M = F.mesh(); M['eyes'] = F.eyes; return M

def head_wareta(h=.015):
    """the block split from the top: two halves open like a book, teeth on both edges"""
    F = Field((-1.25, -.95, -1.0), (1.25, 1.0, .85), h); F.eyes = []
    for q in (-1, 1):
        R = Rz(-q * 15) @ Ry(-q * 24); c = V(q * .40, .16, -.05); d = F.drum(c - R @ V(q * .30, 0, 0), .62, .56, .20, R); px, _, _ = F.frame(c - R @ V(q * .30, 0, 0), R); half = np.maximum(d, .07 - q * px); F.add(half, .02)
        F.cut(F.box(c - R @ V(q * .14, .02, .10), (.13, .42, .40), .04, R), .03, 'r')
        for i, y in enumerate(np.linspace(-.42, .46, 7)):
            p = c + R @ V(-q * .22, y, -.50 + .05 * (i in (0, 6))); tooth(F, p + R @ V(q * .05, 0, 0), p + R @ V(-q * (.20 if i % 2 else .27), 0, -.03), .12)
        for i, z in enumerate((-.28, -.04, .2)): p = c + R @ V(-q * .22, .52, z); tooth(F, p + R @ V(q * .05, 0, 0), p + R @ V(-q * .2, .03, 0), .12)
        e = c + R @ V(q * .12, .10, -.57); F.cut(F.box(e, (.12, .085, .13), .025, R @ Rz(q * 12)), .02, 'd'); F.eyes.append((e[0], e[1], e[2] + .07, .062))
    F.add(F.box((0, -.34, .12), (.42, .14, .36), .07), .05); neckblock(F, -.4, -.85, .48)
    F.tube([V(0, -.3, .15), V(.04, 0, -.1), V(-.05, .25, -.42), V(.03, .52, -.56)], [.14, .11, .08, .03], .04, 'd'); skin(F, seed=31); M = F.mesh(); M['eyes'] = F.eyes; return M

def claws(F, c, s, n=4, L=.62, w=.17, spread=.27, mat='k', z=-.08):
    for i in range(n):
        u = (i / (n - 1) - .5) * 2; l = L * (1 - .16 * abs(u)); a = c + V(u * spread, 0, 0); b = a + V(u * .07, -l * .5, z); d = b + V(-u * .02, -l * .62, -z * 1.2)
        F.add(F.bar(a, b, w, w, .03), .015); F.add(F.bar(b + V(0, .03, 0), d, w * .86, w * .86, .015, tip=.12), .012, mat)
def arm_long(side=1, h=.018, seed=41):
    """three blocks instead of two: the fist ends up at the ankles"""
    F = Field((-.95, -2.95, -.85), (.95, 1.3, .8), h); s = side; X = lambda x, y, z: V(x * s, y, z)
    F.add(F.box(X(0, .32, 0), (.46, .68, .46), .08, taper=.16), .02); F.add(F.box(X(.02, -.45, .03), (.33, .16, .33), .05), .03, 'd') # elbow: dark joint
    F.add(F.box(X(.02, -1.18, -.03), (.37, .66, .37), .07, Rx(5), taper=.12), .02); F.add(F.box(X(.01, -1.96, -.08), (.36, .20, .27), .06), .03)
    F.cut(F.box(X(.36, -1.15, -.05), (.10, .40, .17), .02), .02, 'd'); F.add(F.bar(X(.30, -.84, -.04), X(.30, -1.48, -.08), .13, .15, .02), .01, 'b') # the bone shows
    claws(F, X(0, -2.08, -.08), s); F.add(F.bar(X(-.34, -1.88, -.06), X(-.52, -2.12, -.16), .15, .15, .03), .02); F.add(F.bar(X(-.51, -2.09, -.15), X(-.50, -2.48, -.10), .13, .13, .015, tip=.12), .012, 'k')
    spike(F, X(.04, -.45, .25), X(.10, -.20, .74), .20); spike(F, X(.1, -.62, .25), X(.22, -.52, .60), .14)
    F.add(F.box(X(.28, .86, .10), (.26, .20, .28), .04, Rz(-s * 16)), .03, 'k'); F.add(F.box(X(.40, .52, .18), (.15, .16, .22), .03), .03, 'k')
    spike(F, X(.26, .95, .08), X(.42, 1.27, .16), .20); spike(F, X(.42, .76, .12), X(.84, 1.02, .22), .18); spike(F, X(.42, .46, .2), X(.78, .54, .42), .14)
    skin(F, seed=seed); return F.mesh()
def arm_dead(side=1, h=.017, seed=51):
    """thin, drawn up, a slab of Kegare grows out of it like a blade"""
    F = Field((-.85, -2.5, -1.2), (.85, 1.2, .75), h); s = side; X = lambda x, y, z: V(x * s, y, z)
    F.add(F.box(X(0, .68, 0), (.38, .32, .38), .07), .02); F.add(F.bar(X(0, .5, 0), X(.06, -.42, .18), .40, .40, .06), .03); F.add(F.box(X(.06, -.46, .18), (.23, .18, .23), .04), .02, 'b')
    F.add(F.bar(X(.06, -.46, .18), X(.0, -1.16, -.48), .30, .30, .05), .03); F.add(F.box(X(0, -1.24, -.56), (.20, .15, .17), .04), .02)
    for x in (-.13, 0, .13): a = X(x, -1.32, -.60); b = a + V(x * s * .5, -.24, -.14); F.add(F.bar(a, b, .11, .11, .02), .01); F.add(F.bar(b, b + V(0, -.32, .08), .10, .10, .01, tip=.12), .01, 'k')
    F.add(F.bar(X(.16, -.55, .16), X(.20, -1.50, -.04), .20, .52, .02, up=(1, 0, 0)), .03, 'k'); F.add(F.bar(X(.20, -1.44, -.02), X(.14, -2.40, -.36), .17, .46, .015, up=(1, 0, 0), tip=.10), .02, 'k')
    spike(F, X(.14, -.45, .32), X(.28, -.22, .70), .16); spike(F, X(.25, .85, .1), X(.48, 1.16, .26), .18); F.add(F.box(X(.24, .78, .08), (.2, .18, .24), .03, Rz(-s * 14)), .03, 'k')
    skin(F, seed=seed); return F.mesh()
def back_hump(h=.022, seed=61):
    """square vertebrae stand out of the back, the ribs are bars that close round the block from behind"""
    F = Field((-1.45, -1.25, -.90), (1.45, 1.75, 1.6), h)
    F.add(F.box((.06, .72, .60), (.72, .42, .30), .10, Rx(-14)), .04); F.add(F.box((-.30, .98, .42), (.44, .28, .34), .08, Rz(10)), .05); F.add(F.box((0, -.20, .55), (.26, .84, .12), .05), .05)
    F.add(F.box((.56, 1.02, .30), (.30, .24, .32), .05, Rz(-14)), .03, 'k'); F.add(F.box((-.66, .88, .44), (.22, .2, .24), .04, Rz(12)), .03, 'k')
    for i in range(7):
        y = 1.02 - i * .33; z = .66 + .26 * np.exp(-((y - .7) / .5) ** 2); l = .24 + .30 * np.exp(-((y - .75) / .55) ** 2); F.add(F.box((0, y, z), (.16, .10, .14), .03), .02, 'b'); F.add(F.bar((0, y, z + .05), (0, y + .08, z + l), .16, .13, .02, tip=.35), .01, 'b')
    for q in (-1, 1):
        for i in range(4):
            y = .58 - i * .36; w = .15 - .01 * i; P = [V(q * .14, y + .06, .62), V(q * 1.12, y + .0, .58), V(q * 1.12, y - .10, -.58), V(q * (.52 - .06 * i), y - .16, -.60)]
            for a, b, t in ((P[0], P[1], 1), (P[1], P[2], 1), (P[2], P[3], .3)): F.add(F.bar(a, b, w, w, .025, tip=t), .012, 'b')
    for a, b, w in ((V(.52, 1.1, .3), V(.78, 1.68, .46), .24), (V(.74, .98, .36), V(1.26, 1.26, .66), .2), (V(.34, 1.0, .6), V(.40, 1.52, .98), .2), (V(-.64, .98, .46), V(-.92, 1.42, .78), .18)): spike(F, a, b, w)
    skin(F, .008, seed); return F.mesh()
def torso_husk(h=.020, seed=71):
    """the block itself: ribs are slots cut into it, the belly is an empty box with the spine in it"""
    F = Field((-1.2, -1.2, -.8), (1.2, 1.35, 1.1), h); F.add(F.box((0, 0, 0), (1.0, 1.0, .5), .08), .01)
    F.cut(F.box((0, -.46, -.16), (.66, .34, .52), .05), .02, 'd'); F.cut(F.box((0, -.44, 0), (1.2, .22, .26), .05), .02, 'd')
    F.add(F.box((0, -.44, .22), (.16, .44, .14), .03), .02, 'b')
    for i in range(3): F.add(F.box((0, -.72 + i * .27, .20), (.22, .085, .19), .03), .01, 'b')
    for i in range(4): y = .66 - i * .24; F.cut(F.box((0, y, -.50), (.84, .058, .17), .02), .014, 'd'); [F.cut(F.box((q * 1.0, y, -.06), (.14, .058, .34), .02), .014, 'd') for q in (-1, 1)]
    F.add(F.box((0, .32, -.47), (.10, .52, .06), .02), .01) # breastbone
    F.cut(F.box((.48, .30, -.46), (.30, .34, .26), .04), .02, 'd'); F.add(F.box((.48, .30, -.30), (.20, .22, .12), .04), .02, 'k')
    for i in range(3): F.add(F.bar((.14, .52 - i * .22, -.47), (.82, .50 - i * .22, -.47), .10, .09, .02), .008, 'b')
    for i in range(7): y = .86 - i * .28; F.add(F.box((0, y, .50), (.15, .085, .10), .025), .02, 'b'); F.add(F.bar((0, y, .55), (0, y + .05, .84), .13, .11, .015, tip=.35), .01, 'b')
    F.add(F.box((.62, .98, .18), (.28, .2, .28), .04, Rz(-12)), .03, 'k'); spike(F, V(.6, 1.0, .18), V(.78, 1.34, .30), .2); spike(F, V(-.4, .8, .46), V(-.5, 1.05, .9), .18)
    skin(F, .008, seed); return F.mesh()
def leg_thin(side=1, h=.018, seed=81):
    """knee in front, heel behind, on block toes"""
    F = Field((-.65, -1.1, -1.0), (.65, 1.1, .75), h); s = side; X = lambda x, y, z: V(x * s, y, z)
    F.add(F.bar(X(0, .98, .02), X(.0, .02, -.24), .74, .80, .08, tip=.66), .02); F.add(F.box(X(0, -.02, -.28), (.27, .20, .26), .05), .03); F.add(F.bar(X(0, .0, -.22), X(0, -.56, .26), .40, .40, .05, tip=.8), .03)
    F.add(F.bar(X(0, -.50, .24), X(0, -.96, -.02), .32, .32, .04), .03); spike(F, X(0, -.46, .3), X(0, -.22, .66), .18)
    for x in (-.19, 0, .19): F.add(F.bar(X(x * .7, -.94, .0), X(x, -.96, -.40), .17, .17, .03), .02); F.add(F.bar(X(x, -.96, -.36), X(x * 1.2, -1.02, -.68), .14, .13, .012, tip=.2), .01, 'k')
    F.cut(F.box(X(.34, .46, -.02), (.10, .26, .14), .02), .02, 'd'); F.add(F.bar(X(.28, .68, 0), X(.26, .24, -.06), .12, .12, .02), .01, 'b')
    skin(F, seed=seed); return F.mesh()
PARTS = dict(head_kuchi=head_kuchi, head_rokuro=head_rokuro, head_hyaku=head_hyaku, head_wareta=head_wareta, arm_long_r=lambda: arm_long(1), arm_long_l=lambda: arm_long(-1, seed=42), arm_dead_r=lambda: arm_dead(1), arm_dead_l=lambda: arm_dead(-1, seed=52), back_hump=back_hump, torso_husk=torso_husk, leg_r=lambda: leg_thin(1), leg_l=lambda: leg_thin(-1, seed=82))
EYES = dict(head_kuchi=[(-.23, .10, -.50, .072), (.23, .10, -.50, .072)], head_rokuro=[(-.23, .08, -.49, .072), (.23, .08, -.49, .072)])

# (Alex: "match those so it looks like roblox arms", "but like longer and claws") the arm is the Roblox arm: one straight block. Same mesh for both sides
def _claws(F, y, L=.58):
    for i in range(4):
        u = (i - 1.5) / 1.5; l = L * (1 - .10 * abs(u)); a = V(u * .36, y + .06, -.10); b = V(u * .375, y - l * .46, -.15); d = V(u * .36, y - l, .02)
        F.add(F.bar(a, b, .205, .22, .03), .012); F.add(F.bar(b + V(0, .05, 0), d, .17, .19, .014, tip=.10), .01, 'k')
def arm_full(h=.018, seed=41):
    F = Field((-.95, -2.35, -.75), (.95, 1.45, .75), h); F.add(F.box((0, -.32, 0), (.5, 1.32, .5), .07), .01)
    F.cut(F.box((.5, -.62, -.02), (.10, .42, .16), .02), .02, 'd'); F.cut(F.box((-.5, -.62, -.02), (.10, .42, .16), .02), .02, 'd')
    for q in (-1, 1): F.add(F.bar((q * .44, -.26, -.02), (q * .44, -.98, -.02), .11, .15, .02), .008, 'b')
    F.add(F.box((.10, .98, .06), (.40, .16, .38), .04, Rz(-6)), .03, 'k'); F.add(F.box((-.22, .92, .30), (.24, .20, .22), .04, Rz(9)), .03, 'k')
    for a, b, w in ((V(.22, 1.05, .1), V(.42, 1.40, .18), .2), (V(-.16, 1.05, .25), V(-.34, 1.36, .44), .18), (V(.05, .95, .4), V(.10, 1.14, .72), .17)): spike(F, a, b, w)
    _claws(F, -1.62); skin(F, seed=seed); return F.mesh()
def arm_ext(h=.016, seed=45):
    """under the sleeve: the arm goes on for half its length, then the claws"""
    F = Field((-.8, -2.3, -.75), (.8, -.70, .75), h); F.add(F.box((0, -1.26, 0), (.49, .38, .49), .06), .01)
    F.add(F.box((0, -1.0, 0), (.535, .055, .535), .02), .02, 'k') # a black ring where the cloth ends
    g = np.random.default_rng(seed)
    for q, ax in ((-1, 0), (1, 0), (-1, 1), (1, 1)): # it runs down from the ring
        for u in g.uniform(-.4, .4, 3): l = g.uniform(.10, .34); p = V(q * .50, -1.02, u) if ax == 0 else V(u, -1.02, q * .50); F.add(F.bar(p, p + V(0, -l, 0), .09, .09, .03, tip=.5), .03, 'k')
    _claws(F, -1.58); skin(F, seed=seed); return F.mesh()
def blade_ext(h=.016, seed=48):
    """under the other sleeve: no hand, a blade of Kegare"""
    F = Field((-.8, -2.75, -.95), (.8, -.70, .85), h); F.add(F.box((0, -1.10, 0), (.49, .20, .49), .06), .01); F.add(F.box((0, -1.0, 0), (.535, .055, .535), .02), .02, 'k')
    F.add(F.box((0, -1.34, 0), (.40, .14, .42), .04), .03, 'k'); F.add(F.bar((0, -1.28, .02), (0, -1.95, -.04), .24, .80, .02, up=(1, 0, 0), tip=.86), .02, 'k'); F.add(F.bar((0, -1.90, -.03), (0, -2.66, -.22), .20, .68, .012, up=(1, 0, 0), tip=.06), .012, 'k')
    for a, b, w in ((V(.25, -1.3, .1), V(.62, -1.48, .24), .17), (V(-.25, -1.34, -.1), V(-.60, -1.58, -.16), .16), (V(0, -1.5, .36), V(.02, -1.66, .72), .15)): spike(F, a, b, w)
    skin(F, seed=seed); return F.mesh()
PARTS.update(arm_full=arm_full, arm_ext=arm_ext, blade_ext=blade_ext)
