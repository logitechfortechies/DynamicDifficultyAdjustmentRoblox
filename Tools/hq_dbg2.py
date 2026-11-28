import bpy, json
G = {}; exec(open(r"C:\Users\ACER\Documents\TheLastNoobian\Tools\hq_guns2.py", encoding="utf-8").read(), G)
coll, clear_coll, _kit, cut, join, M = G["coll"], G["clear_coll"], G["_kit"], G["cut"], G["join"], G["M"]
W = G["W"]
c = coll("USP", W); clear_coll(c)
k = _kit(c, GX=0.75, GZ=-3.2)
S, B = k.S, k.B
POLY = M("polymer")
tg = S("PolymerGuard", [(1.95, -1.20), (4.45, -1.20), (4.45, -2.00, 0.10), (4.20, -2.42, 0.25), (2.25, -2.42, 0.25), (1.95, -2.05, 0.10)], 0.46, mat=POLY, bev=0.004)
a = len(tg.data.polygons)
cut(tg, S("t", [(2.25, -1.10), (4.18, -1.10), (4.18, -1.95, 0.08), (3.95, -2.15, 0.18), (2.50, -2.15, 0.18), (2.25, -1.95, 0.10)], 1.0))
b = len(tg.data.polygons)
res = [a, b]
for i in range(3):
    cut(tg, B("t", (1.0, 0.07, 0.5), 4.30, -2.1 - i * 0.14))
    res.append(len(tg.data.polygons))
tg2 = S("G2", [(1.95, -1.20), (4.45, -1.20), (4.45, -2.00, 0.10), (4.20, -2.42, 0.25), (2.25, -2.42, 0.25), (1.95, -2.05, 0.10)], 0.46, mat=POLY, bev=0.004)
cut(tg2, join([B("t", (1.0, 0.07, 0.5), 4.30, -2.1 - i * 0.14) for i in range(3)]))
res.append(("joined-first", len(tg2.data.polygons)))
tg3 = S("G3", [(1.95, -1.20), (4.45, -1.20), (4.45, -2.00, 0.10), (4.20, -2.42, 0.25), (2.25, -2.42, 0.25), (1.95, -2.05, 0.10)], 0.46, mat=POLY, bev=0.004)
cut(tg3, join([B("t", (0.6, 0.07, 0.5), 4.30, -2.1 - i * 0.14) for i in range(3)]))
res.append(("narrow", len(tg3.data.polygons)))
print("HQ_DEBUG", json.dumps(res))
