# whmv - our own Humvee (Assets\Props\Vehicles\hmv.blend), burnt out: no glass, rims on the ground, two doors gone, one open,
# roof caved in, rust and soot. Baked small (x 0.15); the game puts it back to size.
import bpy, math, os, random, jp3
from mathutils import Matrix, Vector, noise
CNAME = "WreckHMV"
SRC = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Props\Vehicles\hmv.blend"
SC = 0.15


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    n = jp3.start(G, CNAME, GX=0.0, GZ=0.0)
    K = G["KINDS"]
    K["tk_char"] = dict(base=(0.030, 0.026, 0.023), wear=(0.215, 0.090, 0.036), metal=0, rough=0.92, edge=1.0, scratch=0.25, patch=2.0, mottle=1.0)
    K["tk_rust"] = dict(base=(0.150, 0.062, 0.026), wear=(0.055, 0.044, 0.038), metal=0, rough=0.92, edge=0.6, patch=2.0, mottle=1.0)
    K["tk_ash"] = dict(base=(0.110, 0.100, 0.090), wear=(0.035, 0.030, 0.028), metal=0, rough=0.95, edge=0.5, patch=1.4, mottle=1.0)
    with bpy.data.libraries.load(SRC) as (a, b): b.objects = [o for o in a.objects if o.startswith("TLN_HMV") and "Glass" not in o and "Mark" not in o and "Neon" not in o]
    take = {o.name: o for o in b.objects}
    def add(src, name, mat, keep=1.0, tf=None):
        o = take[src]; me = o.data.copy(); me.transform(o.matrix_world); me.materials.clear()
        while me.uv_layers: me.uv_layers.remove(me.uv_layers[0])
        w = bpy.data.objects.new(name, me); n.c.objects.link(w); w["bev"] = 0.0
        if tf: me.transform(tf)
        if keep < 1:
            m = w.modifiers.new("d", 'DECIMATE'); m.ratio = keep
            dg = bpy.context.evaluated_depsgraph_get(); me2 = bpy.data.meshes.new_from_object(w.evaluated_get(dg)); w.modifiers.clear(); w.data = me2; me2.materials.clear()
        for v in w.data.vertices:                                                     # heat has pulled the panels out of true
            p = v.co; d = noise.noise_vector(p * 0.35) * 0.16; roof = max(0.0, (p.z - 6.6) / 1.9); cen = max(0.0, 1 - (p.x / 4.2) ** 2) * max(0.0, 1 - ((p.y - 1.5) / 6.0) ** 2)
            v.co = p + Vector((d.x * 0.6, d.y * 0.6, d.z)) - Vector((0, 0, roof * cen * 0.95))
        w.data.transform(Matrix.Translation((0, 0, -0.78))); w.data.transform(Matrix.Scale(SC, 4)); w.data.materials.append(n.M(mat))
        return w
    add("TLN_HMV_Body_Body1", "BodyA", "tk_char"); add("TLN_HMV_Body_Body2", "BodyB", "tk_char"); add("TLN_HMV_Body_Cabin", "CabinA", "tk_rust")
    add("TLN_HMV_DoorRL_Body", "DoorRL", "tk_char")
    pv = Vector((-4.3, -2.7, 0)); add("TLN_HMV_DoorFR_Body", "DoorFR", "tk_char", tf=Matrix.Translation(pv) @ Matrix.Rotation(math.radians(-62), 4, 'Z') @ Matrix.Rotation(math.radians(4), 4, 'X') @ Matrix.Translation(-pv))
    # bare rims with a crust of burnt rubber on the lower side
    u, Yb = n.u, None
    def rim(x, y):
        q = 1.0 / (0.232)                                                             # kit units -> studs before the scale
        o = n.RV("WheelRim", [(-0.55 * q, 1.02 * q), (-0.55 * q, 1.18 * q), (0.55 * q, 1.18 * q), (0.55 * q, 1.02 * q), (0.30 * q, 0.95 * q), (0.22 * q, 0.35 * q), (0.34 * q, 0.30 * q), (0.34 * q, 0.0), (0.14 * q, 0.0), (0.10 * q, 0.95 * q)], mat="tk_rust", segs=36, bev=0.0)
        n.cut(o, n.join([n.B("t", (0.30 * q, 1.4 * q, 0.30 * q), 0.15 * q, 0.64 * q * math.cos(math.radians(a)), x=0.64 * q * math.sin(math.radians(a))) for a in range(0, 360, 45)]))
        s = 1 if x > 0 else -1
        o.data.transform(Matrix.Translation(o.location)); o.location = (0, 0, 0); o.data.transform(Matrix.Rotation(math.radians(-90 if s > 0 else 90), 4, 'Z')); o.data.transform(Matrix.Translation((x, y, 1.18))); o.data.transform(Matrix.Scale(SC, 4))
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=10, radius=1.0); a_ = bpy.context.object
        for c in a_.users_collection: c.objects.unlink(a_)
        n.c.objects.link(a_); a_.name = "WheelAsh"; a_["bev"] = 0.0
        for v in a_.data.vertices:
            p = v.co; r = 1 + 0.35 * noise.noise(p * 2.3 + Vector((x, y, 0))); v.co = Vector((p.x * 1.25 * r + x, p.y * 1.75 * r + y, max(0.0, p.z) * 0.42 * r + 0.0)) * SC
        a_.data.materials.append(n.M("tk_ash"))
    for x, y in ((3.55, -6.6), (-3.55, -6.6), (3.55, 6.6), (-3.55, 6.6)): rim(x, y)
    n.marker("Handle", n.c, (0, 0, 0)); n.marker("End", n.c, (0, u(3.0), 0), 0.04)
    return jp3.finish(n, {"Body": ["Body", "Door"], "Cabin": "Cabin", "Wheels": "Wheel"}, CNAME + ".fbx", finish, bake, size, sub)
