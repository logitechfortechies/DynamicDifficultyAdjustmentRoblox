# hmv_wheel.py - new wheel for TLN_HMV (Dec 23 2026). The old tyre was a solid disc, so the rim never showed.
#   blender -b --factory-startup --python hmv_wheel.py
# One wheel, centre at the origin, outboard = +X (Blender). Bakes TLN_HMV_Wheel2_* at 1024.
import os, sys
V = os.path.dirname(os.path.abspath(__file__))
if not os.path.exists(os.path.join(V, "veh_kit.py")):
    V = os.path.join(os.path.dirname(V), "vehicles")
_s = open(os.path.join(V, "veh_kit.py"), encoding="utf-8").read().rsplit('if __name__ == "__main__":', 1)[0]
exec(compile(_s, "veh_kit.py", "exec"))
KINDS.update({
    "tyre2": dict(base=(0.020, 0.020, 0.020), wear=(0.070, 0.064, 0.055), metal=0, rough=0.90, stipple=0.3, edge=0.55, scratch=0.15, patch=0.6, dirt=0.75, dirtz=2.6, mud=(0.085, 0.068, 0.046)),
    "rim2": dict(base=(0.075, 0.088, 0.052), wear=(0.22, 0.21, 0.19), metal=0, rough=0.62, edge=0.9, scratch=0.45, patch=0.7, dirt=0.65, dirtz=2.6, mud=(0.080, 0.064, 0.044)),
    "hard2": dict(base=(0.060, 0.064, 0.050), wear=(0.24, 0.225, 0.20), metal=0, rough=0.56, edge=1.0, scratch=0.4, patch=0.6, dirt=0.4, dirtz=2.6),
})
for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
c = coll("W2"); clear_coll(c)
P = "WheelFL"
n = lambda w: nm(P, "Wheel", w)
Z = WR
kw = dict(x=0, z=Z, axis="X")
# carcass: open tube, bead tucked behind the rim, buttressed shoulder
prof = [(-0.120, 0.215), (-0.145, 0.235), (-0.160, 0.275), (-0.168, 0.330), (-0.162, 0.385), (-0.150, 0.420), (-0.128, 0.441), (-0.085, 0.450), (0.0, 0.452), (0.085, 0.450), (0.128, 0.441), (0.150, 0.420),
        (0.162, 0.385), (0.168, 0.330), (0.160, 0.275), (0.145, 0.235), (0.120, 0.215), (0.060, 0.205), (-0.060, 0.205)]
revolve(n("tire"), c, prof, 96, mat="tyre2", **kw)
for s in (-1, 1):                                    # sidewall rings
    for a, r in ((0.1675, 0.352), (0.1655, 0.292)):
        revolve(n("ring"), c, [(s * (a - 0.006), r - 0.007), (s * (a + 0.0035), r - 0.004), (s * (a + 0.0035), r + 0.004), (s * (a - 0.006), r + 0.007)], 96, mat="tyre2", **kw)
N_ = 30
for i in range(N_):                                  # directional mud tread: long bars, shoulder blocks, stone ribs
    ang = 360.0 * i / N_
    for row in (-1, 1):
        off = (180.0 / N_ if row > 0 else 0)
        b = box(n("lug"), c, (0.125, 0.044, 0.030), (row * 0.066, 0, Z + 0.460), mat="tyre2", bev=0.006, rot=(0, 0, R(row * 28)))
        about(b, (0, 0, Z), (1, 0, 0), ang + off)
        b = box(n("lug"), c, (0.036, 0.052, 0.050), (row * 0.143, 0, Z + 0.440), mat="tyre2", bev=0.007, rot=(0, R(row * 32), 0))
        about(b, (0, 0, Z), (1, 0, 0), ang + off + 5.2)
        b = box(n("lug"), c, (0.012, 0.030, 0.060), (row * 0.163, 0, Z + 0.396), mat="tyre2", bev=0.005, rot=(0, R(row * 9), 0))
        about(b, (0, 0, Z), (1, 0, 0), ang + off + 5.2)
# two-piece rim
lathe(n("rimdish"), c, [(0.010, 0.0), (0.010, 0.070), (0.016, 0.085), (0.012, 0.100), (-0.022, 0.128), (-0.036, 0.150), (-0.030, 0.172), (0.030, 0.192), (0.060, 0.200), (0.105, 0.206), (0.128, 0.215), (0.140, 0.232), (0.132, 0.236), (0.100, 0.222), (-0.120, 0.214), (-0.140, 0.232), (-0.148, 0.226), (-0.130, 0.200), (-0.060, 0.186), (-0.056, 0.0)], 80, mat="rim2", bev=0.0, **kw)
revolve(n("beadlock"), c, [(0.118, 0.198), (0.118, 0.262), (0.146, 0.262), (0.153, 0.254), (0.153, 0.206), (0.146, 0.198)], 80, mat="rim2", **kw)
for i in range(16):                                  # beadlock bolts with washers
    for (r0, L, a, sg) in ((0.0145, 0.006, 0.155, 16), (0.0100, 0.012, 0.162, 6)):
        bo = cylx(n("bolt"), c, r0, L, 0, Z + 0.230, x=a, segs=sg, mat="hard2")
        about(bo, (0, 0, Z), (1, 0, 0), 22.5 * i)
for i in range(8):                                   # vent slots round the dish
    v = box(n("vent"), c, (0.012, 0.046, 0.016), (0.004, 0, Z + 0.182), mat="tyre2", bev=0.005, rot=(0, R(-72), 0))
    about(v, (0, 0, Z), (1, 0, 0), 45 * i + 22.5)
# geared hub: drum, cover with its own bolts, grease cap
lathe(n("hub"), c, [(0.0, 0.0), (0.0, 0.082), (0.052, 0.078), (0.060, 0.070), (0.060, 0.050), (0.086, 0.046), (0.094, 0.036), (0.094, 0.0)], 48, mat="hard2", **kw)
for i in range(8):
    nut = cylx(n("nut"), c, 0.0155, 0.026, 0, Z + 0.108, x=0.018, segs=6, mat="hard2"); about(nut, (0, 0, Z), (1, 0, 0), 45 * i)
    st = cylx(n("stud"), c, 0.0080, 0.044, 0, Z + 0.108, x=0.024, segs=10, mat="hard2"); about(st, (0, 0, Z), (1, 0, 0), 45 * i)
for i in range(6):
    b = cylx(n("hbolt"), c, 0.0070, 0.010, 0, Z + 0.061, x=0.064, segs=6, mat="hard2"); about(b, (0, 0, Z), (1, 0, 0), 60 * i + 15)
# tyre inflation line from the hub to the valve
for k in range(9):
    f0, f1 = k / 9, (k + 1) / 9
    p = lambda f: (0.078 + 0.045 * math.sin(f * math.pi), 0.040 + 0.030 * math.sin(f * 2.6), Z + 0.030 + 0.165 * f)
    cyl_between(n("ctis"), c, p(f0), p(f1), 0.0075, segs=10, mat="tyre2")
S = S_DEFAULT
objs = [o for o in c.objects if o.type == 'MESH']
for o in objs:
    apply_all(o); bevel_obj(o)
j = join(objs, "TLN_HMV2_Wheel"); shade(j)
HQ["cap_ok"] = True
_unwrap([j])
paths = HQ["bake_set"]([j], "TLN_HMV_Wheel2", 1024, sub=os.path.join("Props", "Vehicles"))
bm_ = baked_material("TLN_HMV_Wheel2", paths); j.data.materials.clear(); j.data.materials.append(bm_)
for v in j.data.vertices: v.co = (-v.co.x, -v.co.y, v.co.z - Z)   # turned round: the importer turns it back
j.scale = (S, S, S); apply_all(j)
print("TRIS", sum(len(p.vertices) - 2 for p in j.data.polygons))
if sum(len(p.vertices) - 2 for p in j.data.polygons) > 19500:
    m = j.modifiers.new("d", 'DECIMATE'); m.ratio = 19000 / sum(len(p.vertices) - 2 for p in j.data.polygons)
    bpy.context.view_layer.objects.active = j; bpy.ops.object.modifier_apply(modifier=m.name)
_select([j])
bpy.ops.export_scene.fbx(filepath=os.path.join(OUT, "TLN_HMV_Wheel2.fbx"), use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
try:
    print("PREV", previews(c, "TLN_HMV_Wheel2", [("front", (1.0, -0.55, 0.18), 1.15, (0, 0, 0), 45)], engine="CYCLES", res=(900, 900)))
except Exception as e: print("PREV_ERR", e)
print("WHEEL_DONE", paths)
