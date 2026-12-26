# m29 - Smith & Wesson Model 29 style .44 Magnum (Dec 24 2026). magnum3's frame, cylinder, hammer and grip in deep blue-black
# with wood grips, and the real gun's front: a round tapered barrel under a solid rib, shrouded ejector rod, red ramp sight.
import jp3, magnum3, bpy
CNAME = "Magnum"
MAP = {"satin": "jp_slide", "blued": "jp_steel", "polished": "jp_slide", "paint_red": "jp_red", "rubber_hogue": "jp_wood"}
MUZ, FF, CZ = magnum3.MUZ, magnum3.FF, magnum3.CZ


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    with jp3.restyle(G, MAP):
        magnum3.build(G, finish=False)
        c = bpy.data.collections["Magnum"]
        for o in list(c.objects):
            if o.name.startswith(("SteelShroud", "SteelTube", "SteelHousing", "SteelWeb", "SteelRibTop", "SteelSightF", "Vents", "Dark", "Handle", "End")): bpy.data.objects.remove(o, do_unlink=True)
        k = G["_kit"](c, K=magnum3.K, GX=magnum3.GX, GZ=magnum3.GZ)
        n = jp3.NS(**vars(k)); n.G, n.c, n.k = G, c, k
        for a in ("cut", "both", "fuse", "join", "M", "marker", "loft_plan", "loft_rings", "revolve"): setattr(n, a, G[a])
        S, F, L, RV, B, PIN, cut, both, join = n.S, n.F, n.L, n.RV, n.B, n.PIN, n.cut, n.both, n.join
        SL, BR = "jp_slide", "jp_bright"
        br = L("SteelBarrel", [(FF - 0.10, 0.50), (FF + 0.30, 0.50), (MUZ - 0.06, 0.445), (MUZ, 0.40)], mat=SL, segs=48)
        cut(br, L("t", [(MUZ - 0.9, 0.215), (MUZ + 0.3, 0.215)], segs=32)); cut(br, L("t", [(MUZ - 0.05, 0.215), (MUZ + 0.06, 0.34)], segs=32))
        S("SteelRib", [(FF - 0.10, 0.36), (MUZ - 0.02, 0.36), (MUZ - 0.02, 0.62, 0.05), (MUZ - 0.10, 0.66), (FF - 0.10, 0.78)], 0.40, mat=SL, bev=0.005)
        B("SteelRibTop", (0.26, MUZ - FF - 0.5, 0.014), (MUZ + FF) / 2 - 0.1, 0.728, mat=n.M(SL, ribs=55.0), bev=0.001); 
        for v in c.objects["SteelRibTop"].data.vertices: v.co.z -= n.u(0.012) * 0
        # shroud for the ejector rod, open on the underside, rounded at the front
        sh = S("SteelShroud", [(FF - 0.10, -0.20), (FF + 3.05, -0.20), (FF + 3.05, -0.66, 0.30), (FF + 2.70, -0.90, 0.25), (FF - 0.10, -0.90, 0.05)], 0.62, mat=SL, bev=0.006, n=8)
        both(sh, F("t", [(-0.31, 0.0), (0.31, 0.0), (0.31, -0.62, 0.20), (0.22, -0.92, 0.12), (-0.22, -0.92, 0.12), (-0.31, -0.62, 0.20)], FF - 0.4, FF + 4, n=8))
        cut(sh, S("t", [(FF + 0.10, -0.62, 0.05), (FF + 2.55, -0.62, 0.10), (FF + 2.55, -1.2), (FF + 0.10, -1.2)], 0.36))
        L("SteelEjector", [(FF, 0.10), (FF + 2.10, 0.10), (FF + 2.12, 0.15), (FF + 2.48, 0.15), (FF + 2.52, 0.11)], Z=CZ - 0.02, mat=BR, segs=20)
        PIN("SteelBarrelPin", 0.05, 1.30, FF - 0.22, 0.42, mat=BR, segs=12)
        # ramp sight with a red insert
        S("SteelSightF", [(MUZ - 1.75, 0.66), (MUZ - 0.12, 0.60), (MUZ - 0.12, 0.70, 0.03), (MUZ - 0.42, 1.03, 0.04), (MUZ - 0.62, 1.05, 0.03), (MUZ - 1.55, 0.74, 0.1)], 0.14, mat="jp_steel", bev=0.003)
        S("Vents", [(MUZ - 0.70, 0.90), (MUZ - 0.56, 0.90), (MUZ - 0.56, 1.056), (MUZ - 0.70, 1.022)], 0.146, mat="jp_red", bev=0.0)
        L("Dark", [(MUZ - 0.62, 0.218), (MUZ - 0.52, 0.218)], mat="dark", bev=0.0, segs=24)
        jp3.mark(n, "TxtA", "44 MAGNUM", FF + 3.6, 0.06, -0.492, 0.17, mat="jp_steelmark"); jp3.mark(n, "TxtB", "SMITH & WESSON", FF + 3.5, 0.06, 0.492, 0.155, mat="jp_steelmark")
        n.marker("Handle", c, (0, 0, 0)); n.marker("End", c, (0, n.Y(MUZ), n.Zc(0.0)), 0.05)
        jp3.mounts(n, sight=(2.2, 0.80))
        return jp3.finish(n, {"Steel": "Steel", "Cylinder": "Cylinder", "Hammer": "Hammer", "Grip": "Grip", "Vents": "Vents", "Text": "Txt", "Dark": "Dark"}, "Magnum.fbx", finish, bake, size, sub)
