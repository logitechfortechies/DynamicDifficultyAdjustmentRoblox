# spell_kit_forbidden.py - high-poly remakes of the two 0.5% forbidden spells (Dec 19 2026)
# The in-game SK_Amaterasu / SK_Tsukuyomi were 40 / 53 Studio primitive blocks, almost all Neon. These use the
# HQ spell kit (hq_spell_lib) like the other 17 spells: solid parts bake to a PBR atlas (finalize_piece), glow parts
# go through spell_glow.py (colour + emissive mask). Importing this module registers both in spell_kit_hq.SPELLS.
#   blender -b --factory-startup --python spell_kit_forbidden.py -- SK_Amaterasu SK_Tsukuyomi
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix, Euler, noise
WK = os.path.dirname(os.path.abspath(__file__))
if WK not in sys.path: sys.path.insert(0, WK)
import hq_spell_lib as H
import spell_kit_hq as K
R = math.radians


def custom_mat(key, colA, colB, crev, metal, r_lo, r_hi, n_scale, bump):
    """Mat_<key> (hq_spell_lib.make_pbr_material reuses an existing Mat_<key>): two-tone noise, AO crevices, bump."""
    old = bpy.data.materials.get("Mat_" + key)
    if old: bpy.data.materials.remove(old)
    m = bpy.data.materials.new("Mat_" + key); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    out = N.new("ShaderNodeOutputMaterial"); b = N.new("ShaderNodeBsdfPrincipled"); L.new(b.outputs[0], out.inputs[0])
    tc = N.new("ShaderNodeTexCoord")
    nz = N.new("ShaderNodeTexNoise"); nz.inputs["Scale"].default_value = n_scale; nz.inputs["Detail"].default_value = 8.0
    nz.inputs["Roughness"].default_value = 0.6; L.new(tc.outputs["Object"], nz.inputs["Vector"])
    cr = N.new("ShaderNodeValToRGB"); L.new(nz.outputs["Fac"], cr.inputs["Fac"])
    cr.color_ramp.elements[0].position = 0.35; cr.color_ramp.elements[0].color = (*colA, 1)
    cr.color_ramp.elements[1].position = 0.70; cr.color_ramp.elements[1].color = (*colB, 1)
    ao = N.new("ShaderNodeAmbientOcclusion"); ao.inputs["Distance"].default_value = 0.25
    mx = N.new("ShaderNodeMix"); mx.data_type = 'RGBA'
    inv = N.new("ShaderNodeMath"); inv.operation = 'SUBTRACT'; inv.inputs[0].default_value = 1.0
    L.new(ao.outputs["AO"], inv.inputs[1]); L.new(inv.outputs[0], mx.inputs[0])
    L.new(cr.outputs["Color"], mx.inputs[6]); mx.inputs[7].default_value = (*crev, 1)
    L.new(mx.outputs[2], b.inputs["Base Color"])
    rr = N.new("ShaderNodeMapRange"); rr.inputs["To Min"].default_value = r_lo; rr.inputs["To Max"].default_value = r_hi
    L.new(nz.outputs["Fac"], rr.inputs["Value"]); L.new(rr.outputs["Result"], b.inputs["Roughness"])
    b.inputs["Metallic"].default_value = metal
    bp = N.new("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = 0.02
    nz2 = N.new("ShaderNodeTexNoise"); nz2.inputs["Scale"].default_value = n_scale * 3.0; nz2.inputs["Detail"].default_value = 10.0
    L.new(tc.outputs["Object"], nz2.inputs["Vector"]); L.new(nz2.outputs["Fac"], bp.inputs["Height"])
    L.new(bp.outputs["Normal"], b.inputs["Normal"])
    return m


def ring_pts(radius, n=97, M=None, wobble=0.0, seed=0):
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / (n - 1)
        r = radius * (1 + wobble * math.sin(a * 7 + seed))
        v = Vector((r * math.cos(a), 0.0, r * math.sin(a)))
        pts.append(M @ v if M is not None else v)
    return pts


# =====================================================================
# AMATERASU: Yata no Kagami solar mirror
# =====================================================================
def build_amaterasu():
    custom_mat("MirrorBronze", (0.20, 0.13, 0.055), (0.36, 0.25, 0.10), (0.05, 0.10, 0.08), 0.92, 0.26, 0.55, 6.0, 0.35)
    toY = Matrix.Rotation(R(90), 4, 'X')            # lathe axis Z -> Y: the mirror faces -Y, stands in XZ
    # bronze body: front rim, back relief rings and a central knob
    prof = [(1.20, 0.07), (1.24, 0.13), (1.34, 0.13), (1.40, 0.03), (1.38, -0.08), (1.30, -0.13), (1.08, -0.13),
            (1.04, -0.18), (0.92, -0.18), (0.88, -0.13), (0.62, -0.13), (0.58, -0.19), (0.50, -0.19), (0.46, -0.13),
            (0.26, -0.13), (0.22, -0.26), (0.12, -0.31), (0.0, -0.32)]
    H.lathe_mesh("Bronze", prof, segs=112, cap0=False, cap1=False, M=toY, mat="MirrorBronze")
    # polished gold mirror face (slightly convex)
    face = [(1.21, 0.07), (1.0, 0.085), (0.7, 0.10), (0.4, 0.108), (0.0, 0.112)]
    H.lathe_mesh("MirrorFace", face, segs=112, cap0=False, cap1=False, M=toY, mat="SacredGold")
    # sun core dome (glow), with a bronze bezel ring round it
    core = [(0.34, 0.11), (0.31, 0.16), (0.23, 0.205), (0.12, 0.225), (0.0, 0.23)]
    H.lathe_mesh("SunCore", core, segs=64, cap0=True, cap1=False, M=toY, mat="GlowGold", role="glow")
    bez = [(0.33, 0.10), (0.36, 0.16), (0.42, 0.17), (0.46, 0.12), (0.46, 0.10)]
    H.lathe_mesh("Bronze", bez, segs=64, cap0=False, cap1=False, M=toY, mat="MirrorBronze")
    # 8 magatama-like bosses on the bronze rim
    for i in range(8):
        a = 2 * math.pi * i / 8 + R(22.5)
        c = Vector((1.29 * math.cos(a), -0.12, 1.29 * math.sin(a)))
        boss = [(0.075, 0.0), (0.07, 0.03), (0.05, 0.055), (0.0, 0.065)]
        H.lathe_mesh("Bronze", boss, segs=20, cap0=True, cap1=False,
                     M=Matrix.Translation(c) @ toY, mat="SacredGold")
    # 16 sun rays, alternating long / short, gold
    for i in range(16):
        a = 2 * math.pi * i / 16 + R(11.25)
        d = Vector((math.cos(a), 0.0, math.sin(a)))
        long = (i % 2 == 0)
        H.crystal_spike("Rays", d * 1.30, d, 1.75 if long else 1.0, 0.20 if long else 0.14, sides=6, steps=5,
                        seed=40 + i, lean=0.0, chip=0.05, mat="SacredGold")
    # halo ring and an outer fine ring
    H.gnarled_tube("Halo", ring_pts(2.25), [0.075] * 97, segs=12, bark_amp=0.0, cap0=False, cap1=False, mat="SacredGold")
    H.gnarled_tube("Halo", ring_pts(1.52), [0.05] * 97, segs=10, bark_amp=0.0, cap0=False, cap1=False, mat="MirrorBronze")
    # solar flame tongues licking outward between the rays (glow): tapered, curling, flat to the mirror plane
    rnd = random.Random(5)
    for k in range(16):
        a0 = 2 * math.pi * k / 16
        ln = rnd.uniform(0.55, 0.95)
        curl = rnd.choice((-1, 1)) * rnd.uniform(R(10), R(24))
        pts, w = [], []
        for j in range(12):
            t = j / 11.0
            a = a0 + curl * t * t
            r = 1.42 + ln * t
            pts.append(Vector((r * math.cos(a), -0.02 - 0.06 * t, r * math.sin(a))))
            w.append(0.17 * (1 - t) ** 0.8 * min(1.0, t * 5 + 0.25) + 0.008)
        H.ribbon_curl("Corona", pts, w, thick=0.022, rolls=[R(90)] * 12, segs_w=3, mat="GlowGold", role="glow")


# =====================================================================
# TSUKUYOMI: blood moon, silver crescent, time-stop clock ring
# =====================================================================
def build_tsukuyomi():
    custom_mat("BloodMoon", (0.085, 0.012, 0.011), (0.24, 0.04, 0.03), (0.02, 0.004, 0.005), 0.0, 0.72, 0.95, 3.2, 0.55)
    custom_mat("MoonSilver", (0.50, 0.52, 0.56), (0.74, 0.76, 0.80), (0.10, 0.10, 0.12), 0.86, 0.26, 0.48, 9.0, 0.22)
    rnd = random.Random(77)
    # cratered moon: smooth sphere, gentle mare noise, sharp-rimmed craters
    p = bmesh.new()
    bmesh.ops.create_uvsphere(p, u_segments=112, v_segments=56, radius=1.35)
    craters = [(Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized(), rnd.uniform(0.07, 0.30)) for _ in range(34)]
    for v in p.verts:
        n = v.co.normalized()
        h = noise.fractal(n * 2.2, 0.7, 2.0, 3) * 0.010
        for c, cr in craters:
            d = (n - c).length
            if d < cr * 1.5:
                x = d / cr
                if x < 1:
                    h += -0.055 * (cr / 0.25) * (1 - x ** 4)          # flat-floored bowl
                else:
                    h += 0.022 * (cr / 0.25) * math.exp(-((x - 1.05) / 0.16) ** 2)   # raised rim
        v.co = n * (1.35 + h)
    H.set_smooth(p, True)
    H.merge_bm("Moon", p, mat_key="BloodMoon")
    # thin crimson veins over the surface (glow)
    for k in range(13):
        axis = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1))).normalized()
        start = axis.orthogonal().normalized()
        pts, w = [], []
        span = rnd.uniform(R(35), R(85))
        for j in range(16):
            t = j / 15.0
            q = Matrix.Rotation(span * t, 4, axis)
            pv = (q @ start).normalized()
            jit = Vector((noise.noise(pv * 5 + Vector((k, 0, 0))), noise.noise(pv * 5 + Vector((0, k, 0))), 0)) * 0.05
            pv = (pv + jit).normalized()
            pts.append(pv * 1.36)
            w.append(0.055 * math.sin(math.pi * t) + 0.008)
        H.ribbon_curl("MoonVeins", pts, w, thick=0.012, segs_w=2, mat="GlowCrimson", role="glow")
    # silver crescent moon blade behind the blood moon: outer circle minus offset inner circle, bevelled slab
    Ro, Ri, dx, th = 2.05, 1.80, 0.62, 0.14
    # intersection of the two circles (tips)
    xt = (Ro * Ro - Ri * Ri + dx * dx) / (2 * dx)
    at_o = math.acos(max(-1.0, min(1.0, xt / Ro)))
    at_i = math.acos(max(-1.0, min(1.0, (xt - dx) / Ri)))
    N = 72
    outer, inner = [], []
    for j in range(N + 1):
        t = j / N
        ao = at_o + t * (2 * math.pi - 2 * at_o)
        ai = at_i + t * (2 * math.pi - 2 * at_i)
        outer.append(Vector((Ro * math.cos(ao), Ro * math.sin(ao))))
        inner.append(Vector((dx + Ri * math.cos(ai), Ri * math.sin(ai))))
    pc = bmesh.new()
    layers = []
    for (yy, sc) in ((-th * 0.5, 0.0), (-th * 0.5 - 0.035, 0.035), (th * 0.5 + 0.035, 0.035), (th * 0.5, 0.0)):
        row = []
        for j in range(N + 1):
            o, i_ = outer[j], inner[j]
            mid = (o + i_) * 0.5
            o2 = o + (mid - o).normalized() * sc if (mid - o).length > 1e-4 else o
            i2 = i_ + (mid - i_).normalized() * sc if (mid - i_).length > 1e-4 else i_
            row.append((pc.verts.new((o2.x, 0.9 + yy, o2.y)), pc.verts.new((i2.x, 0.9 + yy, i2.y))))
        layers.append(row)
    # ring of 4 profile points per station: outer-back, outer-front, inner-front, inner-back (via the 4 layers)
    def vq(a, b, c, d):
        try: pc.faces.new((a, b, c, d))
        except ValueError: pass
    L0, L1, L2, L3 = layers   # back edge, back face, front face, front edge
    for j in range(N):
        vq(L0[j][0], L0[j + 1][0], L3[j + 1][0], L3[j][0])         # outer wall
        vq(L3[j][1], L3[j + 1][1], L0[j + 1][1], L0[j][1])         # inner wall
        vq(L1[j][0], L1[j + 1][0], L0[j + 1][0], L0[j][0])         # back bevel outer
        vq(L0[j][1], L0[j + 1][1], L1[j + 1][1], L1[j][1])         # back bevel inner
        vq(L1[j][1], L1[j + 1][1], L1[j + 1][0], L1[j][0])         # back face
        vq(L3[j][0], L3[j + 1][0], L2[j + 1][0], L2[j][0])         # front bevel outer
        vq(L2[j][1], L2[j + 1][1], L3[j + 1][1], L3[j][1])         # front bevel inner
        vq(L2[j][0], L2[j + 1][0], L2[j + 1][1], L2[j][1])         # front face
    bmesh.ops.remove_doubles(pc, verts=pc.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(pc, faces=pc.faces)
    H.set_smooth(pc, True)
    H.merge_bm("Crescent", pc, mat_key="MoonSilver")
    # tilted time-stop clock ring with 12 hour spikes and a crimson rune ring (glow)
    tilt = Matrix.Rotation(R(18), 4, 'X') @ Matrix.Rotation(R(90), 4, 'X')
    H.gnarled_tube("ClockRing", ring_pts(2.85, M=tilt), [0.085] * 97, segs=14, bark_amp=0.0, cap0=False, cap1=False, mat="MoonSilver")
    H.gnarled_tube("ClockRing", ring_pts(3.05, M=tilt), [0.04] * 97, segs=10, bark_amp=0.0, cap0=False, cap1=False, mat="SacredGold")
    for i in range(12):
        a = 2 * math.pi * i / 12
        d = tilt @ Vector((math.cos(a), 0.0, math.sin(a)))
        big = (i % 3 == 0)
        H.crystal_spike("HourMarks", d * 2.85, -d, 0.55 if big else 0.32, 0.11 if big else 0.07, sides=4, steps=3,
                        seed=90 + i, chip=0.04, mat="SacredGold" if big else "MoonSilver")
    for k in range(12):
        a0 = 2 * math.pi * k / 12 + R(6)
        pts, w = [], []
        for j in range(6):
            t = j / 5.0
            a = a0 + t * R(18)
            pts.append(tilt @ Vector((2.55 * math.cos(a), 0.0, 2.55 * math.sin(a))))
            w.append(0.16 * math.sin(math.pi * t) + 0.02)
        H.ribbon_curl("TimeRunes", pts, w, thick=0.02, segs_w=2, mat="GlowCrimson", role="glow")


K.SPELLS["SK_Amaterasu"] = (build_amaterasu, (-0.30, -1.0, 0.20), 2.2, True)
K.SPELLS["SK_Tsukuyomi"] = (build_tsukuyomi, (-0.45, -1.0, 0.30), 2.2, True)

if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["SK_Amaterasu", "SK_Tsukuyomi"]
    for nm in argv:
        fn, cam_dir, dist_mult, do_bake = K.SPELLS[nm]
        H.finalize_piece(nm, fn, cam_dir=cam_dir, dist_mult=dist_mult, tex_size=1024, bake=do_bake)
