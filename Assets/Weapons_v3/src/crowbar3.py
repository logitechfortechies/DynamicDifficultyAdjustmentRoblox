# crowbar3 - wrecking bar v3 (Crowbar, Dec 18 2026), reworked from hq_guns.build_crowbar.
# v3: red paint chipped back to bright steel at the edges and both working ends, a black cloth-tape grip band
# with raised turns, a smoother gooseneck (10 degree steps), a longer claw with a real V nail slot.
# Same layout and Handle (X = 4.5 along the bar). Groups: Bar, Claw, Chisel, Tape, Handle, End.
import bpy, math
CNAME = "Crowbar"


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    import kit3; kit3.add_kinds(G)
    G["KINDS"]["paint_red_chipped"] = dict(base=(0.40, 0.032, 0.022), wear=(0.46, 0.47, 0.49), metal=0, rough=0.55,
                                           edge=1.0, scratch=0.9, patch=1.5)
    coll, clear_coll, marker = G["coll"], G["clear_coll"], G["marker"]
    cut, join, M, loft_rings = G["cut"], G["join"], G["M"], G["loft_rings"]
    c = coll(CNAME, G["W"]); clear_coll(c)
    k = G["_kit"](c, GX=4.5, GZ=0.0)
    u, Y, Zc = k.u, k.Y, k.Zc
    RV6 = 0.375 / math.cos(math.radians(30))          # 3/4" hex, vertex radius

    def hexring(X, Z, tX, tZ, rl, rn):
        L_ = math.hypot(tX, tZ); tX, tZ = tX / L_, tZ / L_
        nX, nZ = -tZ, tX
        out = []
        for i in range(6):
            a = math.radians(30 + 60 * i)
            lx, ln = math.cos(a) * rl, math.sin(a) * rn
            out.append((u(lx), Y(X + ln * nX), Zc(Z + ln * nZ)))
        return out

    # ---- bar: straight hex, then the gooseneck in 10 degree steps
    rings = [hexring(X, 0.0, 1, 0, RV6, RV6) for X in (0.9, 1.4, 2.0, 7.0, 12.0, 18.0, 24.0, 25.0)]
    CX, CZ, R = 25.0, -1.95, 1.95
    for th in list(range(80, -71, -10)) + [-75]:
        a = math.radians(th)
        rings.append(hexring(CX + R * math.cos(a), CZ + R * math.sin(a), math.sin(a), -math.cos(a), RV6, RV6))
    loft_rings("Bar", c, rings, mat="paint_red_chipped", bev=0.004)

    # ---- tape grip band around the Handle (X 2.2 .. 6.8), raised turns at each end
    tape = [hexring(X, 0.0, 1, 0, RV6 * 1.07, RV6 * 1.07) for X in (2.2, 3.0, 4.0, 5.0, 6.0, 6.8)]
    loft_rings("Tape", c, tape, mat=M("fabric_black", ribs=9.0), bev=0.002)
    for X0 in (2.1, 6.55):
        loft_rings("TapeTurn", c, [hexring(X, 0.0, 1, 0, RV6 * 1.11, RV6 * 1.11) for X in (X0, X0 + 0.35)], mat="fabric_black", bev=0.002)

    # ---- claw: longer taper, flattening and widening, with a V nail slot
    a = math.radians(-75.0); tX, tZ = math.sin(a), -math.cos(a)
    X0, Z0 = CX + R * math.cos(a), CZ + R * math.sin(a)
    claw = []
    for s, rl, rn in ((0.0, RV6, RV6), (0.5, RV6 * 1.04, RV6 * 0.88), (1.0, RV6 * 1.12, RV6 * 0.66), (1.5, RV6 * 1.22, RV6 * 0.44),
                      (1.95, RV6 * 1.30, RV6 * 0.24), (2.25, RV6 * 1.30, RV6 * 0.10), (2.35, RV6 * 1.22, RV6 * 0.04)):
        claw.append(hexring(X0 + tX * s, Z0 + tZ * s, tX, tZ, rl, rn))
    cw = loft_rings("Claw", c, claw, mat="steel", bev=0.002)
    # V nail slot: one triangular prism (root point -> wide at the tip), through the claw's thickness
    import bmesh
    nX, nZ = -tZ, tX
    def P(px, s, h):
        return (u(px), Y(X0 + tX * s + nX * h), Zc(Z0 + tZ * s + nZ * h))
    vs = [P(0.0, 0.95, -0.6), P(0.2, 2.7, -0.6), P(-0.2, 2.7, -0.6), P(0.0, 0.95, 0.6), P(0.2, 2.7, 0.6), P(-0.2, 2.7, 0.6)]
    me = bpy.data.meshes.new("tslot")
    me.from_pydata(vs, [], [(0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)])
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    sl = bpy.data.objects.new("tslot", me); c.objects.link(sl)
    cut(cw, sl)

    # ---- chisel end
    ch = []
    for X, Z, rl, rn in ((0.9, 0.0, RV6, RV6), (0.6, 0.05, RV6 * 1.06, RV6 * 0.72), (0.25, 0.12, RV6 * 1.16, RV6 * 0.34), (0.0, 0.16, RV6 * 1.16, RV6 * 0.10)):
        ch.append(hexring(X, Z, -1.0, 0.16, rl, rn))
    loft_rings("Chisel", c, ch, mat="steel", bev=0.002)

    marker("Handle", c, (0, 0, 0)); marker("End", c, (0, Y(X0 + tX * 2.3), Zc(Z0 + tZ * 2.3)), 0.04)
    groups = {"Bar": ["Bar"], "Claw": ["Claw"], "Chisel": ["Chisel"], "Tape": ["Tape"], "Handle": ["Handle"], "End": ["End"]}
    if finish:
        return G["finish_hq"](c, groups, "Crowbar.fbx", sub=sub, size=size, bake=bake)
    ms = [o for o in c.objects if o.type == 'MESH']
    return {"objects": len(ms), "tris": G["tris"](ms), "left": [o.name for o in ms if o.name.startswith("t")]}
