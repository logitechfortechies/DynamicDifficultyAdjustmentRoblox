# ally_lite.py (Nov 21 2026): performance exports of the ally cast.
#   blender -b --factory-startup -P ally_lite.py -- <names|all> [palette]
# Same characters as ally_r6.py (Soldier) and ally_cast.py (the rest), but instead of one MeshPart
# per "<Limb>_<Tail>" colour group (23-52 parts per ally = that many draw calls), every limb is ONE
# mesh whose faces sample a shared colour palette (AllyPalette_*.png: colour / roughness / metalness),
# so an ally is 6 MeshParts (+ a Neon part for lamps). Heavy gear groups are decimated so no ally
# goes much over ~11k triangles. Output: out_lite/AKL_<Name>.fbx, groups "<Limb>_Body" / "<Limb>_Lamp",
# plus the MarkO / MarkUp / MarkFwd markers AllyKit uses to find body space.
# The palette is mirrored top/bottom so it reads the same whichever way an importer flips V.
import os, sys, json, math

HERE = os.path.dirname(os.path.abspath(__file__))
C = {"__name__": "ally_cast_lib", "__file__": os.path.join(HERE, "ally_cast.py")}
exec(open(os.path.join(HERE, "ally_cast.py"), encoding="utf-8").read(), C)
L = C["L"]
CAST = dict(C["CAST"])
CAST["Soldier"] = L["soldier"]
exec(open(os.path.join(HERE, "ally_masks.py"), encoding="utf-8").read(), C)   # Nov 21: masks
MASKS = C["MASKS"]
import bpy, bmesh
from mathutils import Vector

OUT = os.path.join(HERE, "out_lite")
PREV = os.path.join(HERE, "preview_lite")
TARGET_TRIS = 11000
SPECIAL = {"Lamp"}             # tails that stay separate parts (Neon)
NEVER_DECIMATE = {"Skin", "Face", "Glint", "Brow", "Hair", "Grey", "Sun", "Patch", "Gold", "Lens", "Lamp"}

# tail -> (r, g, b, roughness, metalness); colours are the Roblox AllyKit.STYLE colours (sRGB)
FAB, PLA, MET, LEA, RUB, WOO = (0.92, 0.0), (0.55, 0.0), (0.38, 0.9), (0.7, 0.0), (0.9, 0.0), (0.75, 0.0)
def P(rgb, rm): return (rgb[0], rgb[1], rgb[2], rm[0], rm[1])
PALETTE = {
    "Uniform": P((112, 118, 82), FAB), "CamoG": P((52, 72, 42), FAB), "CamoB": P((96, 72, 48), FAB),
    "Gear": P((78, 86, 58), FAB), "Strap": P((62, 60, 48), FAB), "Pack": P((92, 86, 64), FAB),
    "Pad": P((52, 54, 48), RUB), "Mag": P((30, 30, 32), MET), "Helmet": P((84, 92, 62), FAB),
    "Glove": P((22, 22, 22), LEA), "Boot": P((34, 28, 24), LEA),
    "Skin": P((234, 184, 146), (0.62, 0.0)), "Face": P((24, 20, 20), PLA), "Glint": P((250, 250, 250), (0.3, 0.0)),
    "Brow": P((36, 30, 28), PLA), "Grey": P((176, 174, 170), PLA), "Hair": P((30, 24, 26), (0.6, 0.0)),
    "Patch": P((236, 236, 230), FAB), "Sun": P((196, 24, 32), FAB),
    "Metal": P((98, 100, 104), MET), "Rubber": P((18, 18, 18), RUB),
    "Lens": P((40, 70, 70), (0.08, 0.3)), "Yellow": P((240, 186, 24), PLA),
    "Black": P((22, 22, 24), PLA), "White": P((236, 236, 232), PLA),
    "Orange": P((250, 110, 20), FAB), "Red": P((190, 30, 30), PLA),
    "Paper": P((226, 220, 198), PLA), "Wood": P((150, 110, 70), WOO),
    "Gold": P((214, 170, 64), (0.35, 0.9)), "Leather": P((84, 54, 34), LEA),
    "ShoeBlack": P((20, 20, 22), (0.45, 0.0)), "Reflect": P((205, 205, 205), (0.25, 0.7)),
    "Green": P((40, 140, 72), PLA), "Lamp": P((255, 240, 200), PLA),
    "Navy": P((32, 40, 66), FAB), "Hiviz": P((196, 222, 46), FAB),
    "Turnout": P((38, 44, 62), FAB), "Work": P((52, 56, 66), FAB),
    "Khaki": P((150, 134, 98), FAB), "Tabi": P((34, 36, 52), FAB),
    "Cotton": P((228, 226, 214), FAB), "RubberRed": P((168, 40, 32), RUB),
    "Coat": P((242, 242, 238), FAB), "Scrub": P((64, 138, 140), FAB),
    "Latex": P((120, 170, 220), (0.35, 0.0)), "SurgMask": P((176, 204, 224), FAB),
    "Lanyard": P((40, 70, 150), FAB),
    "Silk": P((244, 242, 234), (0.8, 0.0)), "Hakama": P((98, 60, 112), FAB),
    "HakamaDark": P((74, 44, 88), FAB), "Lacquer": P((14, 14, 16), (0.2, 0.0)),
}
ORDER = sorted(PALETTE)        # stable cell order for every ally
COLS, ROWS, CELL = 32, 4, 16   # 4 logical rows, mirrored -> 8 physical rows: 512 x 128 px
W, H = COLS * CELL, ROWS * 2 * CELL
assert len(ORDER) <= COLS * ROWS


def cell_uv(tail):
    i = ORDER.index(tail) if tail in PALETTE else ORDER.index("Grey")
    c, r = i % COLS, i // COLS
    return ((c + 0.5) / COLS, (r + 0.5) / (ROWS * 2))   # bottom half; the top half mirrors it


def write_palette():
    from PIL import Image
    os.makedirs(OUT, exist_ok=True)
    imgs = {k: Image.new("RGB" if k == "Color" else "L", (W, H)) for k in ("Color", "Rough", "Metal")}
    for i, tail in enumerate(ORDER):
        r, g, b, ro, me = PALETTE[tail]
        c, row = i % COLS, i // COLS
        for prow in (row, ROWS * 2 - 1 - row):          # logical row and its mirror
            y0 = H - (prow + 1) * CELL                 # PIL rows start at the top
            box = (c * CELL, y0, (c + 1) * CELL, y0 + CELL)
            imgs["Color"].paste((r, g, b), box)
            imgs["Rough"].paste(int(ro * 255), box)
            imgs["Metal"].paste(int(me * 255), box)
    paths = {}
    for k, im in imgs.items():
        p = os.path.join(OUT, "AllyPalette_%s.png" % k)
        im.save(p)
        paths[k] = p
    return paths


def bm_tris(b):
    return sum(len(f.verts) - 2 for f in b.faces)


def decimate_bm(b, ratio):
    """collapse-decimate one single-colour group (its UVs are one point, so nothing smears)"""
    me = bpy.data.meshes.new("_dec")
    b.to_mesh(me)
    ob = bpy.data.objects.new("_dec", me)
    bpy.context.scene.collection.objects.link(ob)
    mod = ob.modifiers.new("D", 'DECIMATE')
    mod.decimate_type = 'COLLAPSE'
    mod.ratio = ratio
    mod.use_collapse_triangulate = False
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    m2 = bpy.data.meshes.new_from_object(ev)
    out = bmesh.new()
    out.from_mesh(m2)
    bpy.data.objects.remove(ob, do_unlink=True)
    bpy.data.meshes.remove(me)
    bpy.data.meshes.remove(m2)
    return out


def build_lite(name):
    G = L["G"]
    for b in G.values():
        bmesh.ops.remove_doubles(b, verts=b.verts, dist=1e-6)
    before = {g: bm_tris(b) for g, b in G.items()}
    total = sum(before.values())
    # trim: decimate the big non-face groups until the ally is near TARGET_TRIS
    if total > TARGET_TRIS * 1.08:
        fixed = sum(t for g, t in before.items() if g.split("_")[-1] in NEVER_DECIMATE or t < 120
                    or (g.startswith("Head_") and not g.endswith("_Helmet")))
        flex = total - fixed
        ratio = max(0.45, min(1.0, (TARGET_TRIS - fixed) / max(1, flex)))
        for g in list(G):
            tail = g.split("_")[-1]
            if tail not in NEVER_DECIMATE and before[g] >= 120 and (not g.startswith("Head_") or tail == "Helmet"):
                nb = decimate_bm(G[g], ratio)
                G[g].free()
                G[g] = nb
    # merge per limb, UVs at the tail's palette cell
    limbs = {}
    for g, b in G.items():
        limb, tail = g.split("_")[0], g.split("_")[-1]
        key = limb + ("_" + tail if tail in SPECIAL else "_Body")
        dst = limbs.setdefault(key, bmesh.new())
        uvl = b.loops.layers.uv.verify()
        u, v = cell_uv(tail)
        for f in b.faces:
            for l in f.loops:
                l[uvl].uv = (u, v)
        tmp = bpy.data.meshes.new("_m")
        b.to_mesh(tmp)
        dst.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    col = bpy.context.scene.collection
    nm = "AKL_" + name
    objs, tris = [], {}
    pal_img = bpy.data.images.get("AllyPalette_Color.png") or bpy.data.images.load(os.path.join(OUT, "AllyPalette_Color.png"))
    mat = bpy.data.materials.get("AllyPalette")
    if not mat:
        mat = bpy.data.materials.new("AllyPalette")
        mat.use_nodes = True
        nt = mat.node_tree
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = pal_img
        tex.interpolation = 'Closest'
        nt.links.new(tex.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
    for key, b in limbs.items():
        tris[key] = bm_tris(b)
        me = bpy.data.meshes.new(nm + "_" + key)
        b.to_mesh(me)
        b.free()
        me.materials.append(mat)
        ob = bpy.data.objects.new(nm + "_" + key, me)
        col.objects.link(ob)
        objs.append(ob)
    marks = []
    for (mk, p) in (("MarkO", (0, 0, 0)), ("MarkUp", (0, 0, 10)), ("MarkFwd", (0, -10, 0))):
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=0.2)
        for vv in b.verts:
            vv.co += Vector(p)
        me = bpy.data.meshes.new(nm + "_" + mk)
        b.to_mesh(me)
        b.free()
        ob = bpy.data.objects.new(nm + "_" + mk, me)
        col.objects.link(ob)
        marks.append(ob)
    return objs, marks, tris, total


def render_tex(path, objs, dirv, dist=10.5, target=(0, 0, -0.3), res=(600, 740)):
    scn = bpy.context.scene
    L["render"](path, objs, dirv, dist=dist, target=target, res=res)  # sets camera / world
    sh = scn.display.shading
    sh.color_type = 'TEXTURE'
    bpy.ops.render.render(write_still=True)


def build(name):
    L["clear_scene"]()
    L["G"].clear()
    L["NAME"] = "AK_" + name
    CAST[name]()
    if name in MASKS:
        MASKS[name]()
    objs, marks, tris, before = build_lite(name)
    os.makedirs(OUT, exist_ok=True)
    L["OUT_FBX"] = os.path.join(OUT, "AKL_" + name + ".fbx")
    L["export"](objs + marks)
    os.makedirs(PREV, exist_ok=True)
    render_tex(os.path.join(PREV, "AKL_" + name + ".png"), objs, (-0.55, -1.0, 0.25))
    render_tex(os.path.join(PREV, "AKL_" + name + "_face.png"), objs, (-0.45, -1.0, 0.1), dist=4.6, target=(0, 0, 1.55), res=(520, 480))
    with open(os.path.join(OUT, "AKL_" + name + ".json"), "w") as f:
        json.dump({"name": "AKL_" + name, "groups": tris, "before": before}, f)
    print("LITE", name, "tris", before, "->", sum(tris.values()), "parts", len(tris))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ["all"]
    os.makedirs(OUT, exist_ok=True)
    write_palette()
    names = list(CAST) if "all" in argv else [a for a in argv if a in CAST]
    for n in names:
        build(n)
