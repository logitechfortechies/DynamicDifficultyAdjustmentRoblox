# sw_heli.py (Jan 2 2027) - two helicopters that fell out of the sky (SWARM). Takes our own gunships, breaks the tail off, bends the rotor, lays them in the earth.
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
exec(compile(open(os.path.join(HERE, "town_kit.py"), encoding="utf-8").read().split('if __name__ == "__main__":')[0], "town_kit.py", "exec"), globals())
SMOOTH8.update({"TK_WreckA", "TK_WreckH"})
SRC = {"A": "/mnt/user-data/uploads/Trailer/raw/apache_mesh.glb", "H": "/mnt/user-data/uploads/Trailer/raw/hind_mesh.glb"}
CUT = {"A": 16.5, "H": 20.0}
# where the front, the tail and the main rotor end up
POSE = {"A": (T(0, 2, 0.2) @ Rz(8) @ Ry(24) @ Rx(-9), T(13, 10, -5.2) @ Rz(-34) @ Ry(-62), T(-4, 0, -5) @ Rz(20) @ Ry(9)),
        "H": (T(0, 2, -1.4) @ Rz(-6) @ Ry(-27) @ Rx(-9), T(-12, 9, -3.5) @ Rz(26) @ Ry(48), T(5, -2, -3.6) @ Rz(-31) @ Ry(-7))}
def load(path):
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=path); new = [o for o in bpy.data.objects if o not in before]; out = {}
    for o in new:
        if o.type != "MESH": continue
        b = bmesh.new(); b.from_mesh(o.data); b.transform(o.matrix_world); n = o.name.split("_", 2)[2]; out[n] = b
    for o in new: bpy.data.objects.remove(o, do_unlink=True)
    return out
def jagcut(b, y, keep_front, seed):
    r = random.Random(seed); o = [r.uniform(-1, 1) for _ in range(40)]
    dead = []
    for f in b.faces:
        c = f.calc_center_median(); a = (math.atan2(c.x, c.z - 7) / math.tau) % 1; lim = y + (o[int(a * 40)] * 0.9 + o[int(a * 13)] * 0.9)
        if (c.y > lim) == keep_front: dead.append(f)
    bmesh.ops.delete(b, geom=dead, context='FACES')
def put(k, name, b, M):
    b.transform(M); bmesh.ops.triangulate(b, faces=b.faces[:]); fs = len(b.faces); outs = []
    if fs < 8: return outs
    me = bpy.data.meshes.new(k.name + "_" + name); b.to_mesh(me); b.free(); me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(38)); o = bpy.data.objects.new(k.name + "_" + name, me); bpy.context.scene.collection.objects.link(o); me.materials.clear(); me.materials.append(mat8()); return [o]
def mat8():
    m = bpy.data.materials.get("SW8") or bpy.data.materials.new("SW8"); m.diffuse_color = (0.16, 0.17, 0.15, 1); return m
def wreck(key):
    k = Kit("TK_Wreck" + key, 91 if key == "A" else 92); r = k.rnd; G = load(SRC[key]); F, TL, RO = POSE[key]; objs = []
    s = 1 if key == "A" else -1
    berm(k, r, -6, 6, -28, -20, 40, 2.8); berm(k, r, -7, 7, -17, 14, 46, 1.5); berm(k, r, min(s * 9, s * 21), max(s * 9, s * 21), 24, 40, 30, 1.0)
    for _ in range(26):                                         # torn sheet around it
        x, y = r.uniform(-26, 26), r.uniform(-26, 34); a = r.uniform(0.5, 1.7); k.push(T(x, y, 0.12) @ Rz(r.uniform(0, 360)) @ Rx(r.uniform(-14, 14))); b = bmesh.new(); q = [b.verts.new((u * a, v * a, 0.1 * math.sin(u * 3 + v))) for u, v in ((-1, -0.6), (0.2, -0.9), (1.1, -0.2), (0.7, 0.8), (-0.7, 0.7))]; b.faces.new(q); b2 = b.copy(); bmesh.ops.reverse_faces(b2, faces=b2.faces[:]); k.merge("Scorch", b); k.merge("Scorch", b2); k.pop()
    lo = lambda M, n, c=None: min((M @ v.co).z for b in [G[q] for q in G if q.startswith(n)] for v in b.verts if c is None or c(v.co))
    cut = CUT[key]; F = T(0, 0, -0.9 - lo(F, 'Body_Hull', lambda c: c.y < cut and abs(c.x) < 2.6 and c.z > 2.4)) @ F; TL = T(0, 0, -0.9 - lo(TL, 'Body_Hull', lambda c: c.y > cut + 1)) @ TL; GUN = T(s * -10, -16, 0) @ Rz(33); GUN = T(0, 0, 0.1 - lo(GUN, 'Turret')) @ GUN
    base, tris = WK["build_objects"](k); objs += base; cut = CUT[key]
    for n, b in G.items():
        if n.startswith("Mark") or n.startswith("Missile") and r.random() < 0.55: b.free(); continue
        if n.startswith("RotorMain"):
            hub = Vector((0, 0, 12.2)); dead = []
            for f in b.faces:
                c = f.calc_center_median(); R = math.hypot(c.x, c.y); a = int((math.degrees(math.atan2(c.y, c.x)) % 360) // 90)
                if R > (13.5 if a == 0 else 9 if a == 2 else 99) + math.sin(c.x * 4 + c.y * 3) * 0.6: dead.append(f)
            bmesh.ops.delete(b, geom=dead, context='FACES')
            for v in b.verts:
                R = math.hypot(v.co.x, v.co.y); a = int((math.degrees(math.atan2(v.co.y, v.co.x)) % 360) // 90); t = max(0, R - 4) / 20; v.co.z -= (5.5 if a == 1 else 3.2) * t * t
            objs += put(k, "Rotor" + key + "1", b, F @ RO @ T(0, 0, 0)); continue
        if n.startswith("RotorTail"): objs += put(k, "Rotor" + key + "2", b, TL); continue
        g = "".join(c for c in n.split("_")[-1] if not c.isdigit()); i = len(objs)
        if g == "Hull":
            if key == "A": bmesh.ops.delete(b, geom=[f for f in b.faces if f.calc_center_median().z > 14.6 and abs(f.calc_center_median().y) < 5], context='FACES')
            t = b.copy(); jagcut(b, cut, True, 5); jagcut(t, cut + 1.2, False, 6)
            for v in b.verts:                                   # the nose is pushed in
                if v.co.y < -19 - (2 if key == "H" else 0): d = (-19 - (2 if key == "H" else 0)) - v.co.y; v.co.y += d * 0.45; v.co.z += 0.5 * math.sin(v.co.x * 2.1) * min(1, d / 3)
            objs += put(k, "Hull" + key + str(i), b, F); objs += put(k, "Hull" + key + str(i + 50), t, TL); continue
        if g == "Glass" and r.random() < 0.0: b.free(); continue
        M = F
        if n.startswith("Turret"): M = GUN
        objs += put(k, ("CarGlass" if g == "Glass" else g + key) + str(i), b, M)
    for c, sz in (((0, -8, 5.0), (6.5, 32, 9)), ((0, 8, 7.0), (5, 18, 7))): k.push(F); k.col(c, sz); k.pop()
    k.push(TL); k.col((0, 29, 9), (2.5, 24, 5)); k.col((0, 36, 13), (1.5, 6, 12)); k.pop(); k.push(F); k.col((0, 1, 5), (20, 5, 1.6)); k.pop()
    k.anchor("smoke", (s * -2, 4, 11)); k.anchor("fire", (s * 1.5, 7, 10))
    return k, objs, tris
if __name__ == "__main__":
    WK["clear_scene"](); allo = []; data = {}; first = True
    for key in ("A", "H"):
        for o in allo: o.hide_render = True
        k, objs, tris = wreck(key); real = [o for o in objs if "_Mark" not in o.name]; WK["preview"](k, real, "", (-0.7, -1.0, 0.4), 0.8); WK["preview"](k, real, "_b", (0.9, 0.9, 0.35), 0.8)
        for o in objs:
            if "_Mark" in o.name:
                if first: o.name = "PACK_" + o.name.split("_")[-1]; allo.append(o)
                else: bpy.data.objects.remove(o, do_unlink=True)
            else: allo.append(o)
        first = False; data[k.name] = {"colliders": k.colliders, "anchors": k.anchors, "groups": {o.name: len(o.data.polygons) for o in real}}; print(k.name, data[k.name]["groups"])
    for o in allo: o.hide_render = False
    class Q: name = "TOWN_SH"
    p = WK["export"](Q, allo); json.dump(data, open(os.path.join(WK["MAN"], "TOWN_SH.json"), "w")); print("PACK", os.path.getsize(p) // 1024, "kb")
