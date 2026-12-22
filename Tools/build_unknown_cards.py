"""build_unknown_cards.py - tarot card faces for the five ??? spells, in the same gilded frame as the other twenty
(studio + helpers from build_spell_cards_blender.py; the models are the game's own FBX + baked PBR maps).
  blender.exe -b --factory-startup --python Tools\\build_unknown_cards.py [-- Hyakki Susanoo ...]
  -> Assets\\Shop\\Spell_Cards\\SpellCard_<Id>.png (512x768)
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Matrix, Vector, Euler
import build_spell_cards_blender as B

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_Unknown"
OUT = B.OUT_CARDS
FIRE = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\SpellFX\tex\fx_fire_flip8.png"
GROUPS = {
    "SK_Hyakki": {"Standard": "a", "Mask": "b", "Drum": "c"},
    "SK_Katashiro": {"Body": "a", "ArmR": "b", "ArmL": "b"},
    "SK_Gashadokuro": {"Skull": "a", "Jaw": "a", "Spine": "b", "Ribs": "b", "UpperArm": "c", "ForeArm": "c", "HandR": "c", "HandL": "c"},
    "SK_Oboroguruma": {"Cart": "a", "Face": "b", "Wheel": "c", "Roof": "d"},
    "SK_Susanoo": {"Kusanagi": "a", "Magatama": "b", "Trunk": "b", "Slab": "c", "Rail": "c", "Sign": "c"},
}


def T(x, y, z):  # Roblox studs (y up, -z front) -> Blender (z up; our FBX files face +y)
    return Matrix.Translation((x, -z, y))


def RX(a): return Matrix.Rotation(math.radians(a), 4, 'X')    # Roblox pitch about x
def RY(a): return Matrix.Rotation(math.radians(a), 4, 'Z')    # yaw
def RZ(a): return Matrix.Rotation(math.radians(-a), 4, 'Y')   # roll


def sprite(name, png, loc, size, cell=(0, 0, 1), em=1.0, tint=(255, 255, 255), rot=0):
    """one cell of a flipbook sheet on an upright plane: cell = (column, row, columns per side)"""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out, mix = nt.nodes.new("ShaderNodeOutputMaterial"), nt.nodes.new("ShaderNodeMixShader")
    tr, e, tex = nt.nodes.new("ShaderNodeBsdfTransparent"), nt.nodes.new("ShaderNodeEmission"), nt.nodes.new("ShaderNodeTexImage")
    tex.image = bpy.data.images.load(png, check_existing=True)
    mul = nt.nodes.new("ShaderNodeMix"); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs["Factor"].default_value = 1
    mul.inputs[7].default_value = (*B.srgb_to_lin(tint), 1)
    e.inputs["Strength"].default_value = em
    L = nt.links.new
    L(tex.outputs["Color"], mul.inputs[6]); L(mul.outputs[2], e.inputs["Color"]); L(tex.outputs["Alpha"], mix.inputs[0])
    L(tr.outputs[0], mix.inputs[1]); L(e.outputs[0], mix.inputs[2]); L(mix.outputs[0], out.inputs["Surface"])
    if hasattr(m, "surface_render_method"):
        m.surface_render_method = 'BLENDED'
    me = bpy.data.meshes.new(name)
    h = size / 2
    me.from_pydata([(-h, 0, -h), (h, 0, -h), (h, 0, h), (-h, 0, h)], [], [(0, 1, 2, 3)])
    uv = me.uv_layers.new()
    c, r, n = cell
    for i, (u, v) in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))):
        uv.data[i].uv = ((c + u) / n, 1 - (r + 1 - v) / n)
    o = bpy.data.objects.new(name, me)
    o.location, o.rotation_euler = loc, (0, math.radians(rot), 0)
    me.materials.append(m)
    bpy.context.scene.collection.objects.link(o)
    return o


MATS = {}


def assemble(name, poses):
    """poses: { group: [matrix, ...] } in joint space; returns the placed mesh objects"""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "fbx", name + ".fbx"))
    added = [o for o in bpy.data.objects if o not in before]
    out = []
    for o in added:
        if o.type != 'MESH' or o.name.startswith("Handle"):
            continue
        g = o.name.split(".")[0]
        if g.endswith("_2") or g.endswith("_3"):
            g = g[:-2]
        for m in poses.get(g, []):
            c = bpy.data.objects.new(g, o.data)
            bpy.context.scene.collection.objects.link(c)
            tag = GROUPS[name][g]
            key = name + tag
            if key not in MATS:
                MATS[key] = B.make_fbx_pbr_mat("U_" + key, f"{name}_{tag}", tex_dir=os.path.join(ROOT, "tex"), rough_mul=0.9)
            if not c.data.materials:
                c.data.materials.append(MATS[key])
            else:
                c.data.materials[0] = MATS[key]
            c.matrix_world = m @ o.matrix_world
            out.append(c)
    for o in added:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()
    return out


def arcs(name, mat, specs):
    bm = bmesh.new()
    for c, R, r, rot, deg in specs:
        B.add_ring_torus(bm, c, R, r, maj_seg=56, min_seg=10, rot_deg=rot, arc_deg=deg, taper=deg < 359)
    return B.make_mesh_obj(name, bm, mat)


def halo(col, z=0.2, R=0.62):
    g = B.make_pbr_mat("Halo", col, metallic=0.7, roughness=0.3, emission=col, em_str=0.5)
    bm = bmesh.new()
    B.add_ring_torus(bm, (0, 2.2, z), R, 0.014, maj_seg=72, min_seg=10)
    B.add_ring_torus(bm, (0, 2.2, z), R * 0.87, 0.007, maj_seg=72, min_seg=8)
    for a in range(16):
        t = math.radians(a * 22.5)
        B.add_box(bm, (math.cos(t) * R * 0.935, 2.18, z + math.sin(t) * R * 0.935), (0.028, 0.014, 0.028), rot_deg=(0, a * 22.5 + 45, 0))
    B.make_mesh_obj("HaloRing", bm, g)


def moon(col, z=0.35, R=0.52, em=0.9):
    m = B.make_pbr_mat("Moon", col, roughness=0.8, emission=col, em_str=em, noise_var=0.25)
    bm = bmesh.new()
    B.add_cyl(bm, (0, 2.45, z), R, 0.02, segs=72, rot_deg=(90, 0, 0))
    B.make_mesh_obj("MoonDisc", bm, m)


def finish(sc, id_):
    sc.render.filepath = os.path.join(OUT, f"SpellCard_{id_}.png")
    bpy.ops.render.render(write_still=True)
    print("CARD", id_, flush=True)


I = Matrix.Identity(4)


def Hyakki():
    sc = B.build_tarot_card_studio("Hyakki", (74, 20, 26), (28, 10, 16), (86, 26, 32), (226, 66, 62))
    moon((168, 34, 34), z=0.42, R=0.60, em=0.55)
    o = assemble("SK_Hyakki", {"Standard": [I], "Mask": [I], "Drum": [I]})
    B.fit_objects_to_window(o, target_center=(0, 0.6, -0.06), target_height=2.28, rot_deg=(-4, 0, 194))
    B.add_card_lights([((-1.5, -2.6, 1.5), (0, 0.6, 0.2), (255, 226, 200), 150, 1.4), ((1.7, -1.8, -0.4), (0, 0.6, 0), (255, 96, 70), 90, 1.4), ((0, 2.0, 1.6), (0, 0.6, 0.2), (255, 120, 90), 110, 1.2)])
    finish(sc, "Hyakki")


def Katashiro():
    sc = B.build_tarot_card_studio("Katashiro", (52, 66, 44), (22, 30, 24), (70, 84, 56), (196, 206, 140))
    halo((214, 188, 116), z=0.42, R=0.60)
    def man(x, z, s, yaw):
        m = T(x, 0, z) @ RY(yaw) @ Matrix.Scale(s, 4)
        return {"Body": [m], "ArmR": [m @ T(0.98, 4.34, 0)], "ArmL": [m @ T(-0.98, 4.34, 0)]}
    P = {"Body": [], "ArmR": [], "ArmL": []}
    for a in (man(0, 0, 1, 24), man(-3.6, 5.5, 0.98, 30), man(3.8, 5.0, 0.98, 14)):
        for k, v in a.items():
            P[k] += v
    o = assemble("SK_Katashiro", P)
    B.fit_objects_to_window(o, target_center=(0.0, 0.9, -0.16), target_height=2.2, rot_deg=(-8, 0, 180))
    B.add_card_lights([((-1.5, -2.6, 1.7), (0, 0.8, 0), (255, 244, 220), 165, 1.5), ((1.8, -1.8, -0.4), (0, 0.8, 0), (196, 220, 150), 85, 1.4), ((0, 2.3, 1.4), (0, 0.9, 0.3), (240, 220, 160), 95, 1.2)])
    finish(sc, "Katashiro")


def Gashadokuro():
    sc = B.build_tarot_card_studio("Gashadokuro", (62, 48, 36), (24, 18, 16), (80, 62, 46), (226, 196, 150))
    moon((206, 178, 128), z=0.44, R=0.56, em=0.6)
    b = T(0, 12.8, 0) @ RX(-9)
    skull = b @ T(0, 5.2, -1.4) @ RX(-4) @ RY(-12)
    P = {"Spine": [b], "Ribs": [b], "Skull": [skull], "Jaw": [skull @ T(0, -0.72, 0.2) @ RX(-16)], "UpperArm": [], "ForeArm": [], "HandR": [], "HandL": []}
    for s, up, fwd, bend, roll in ((1, 100, 0, 58, -8), (-1, 34, 0, 84, 30)):
        a = b @ T(s * 6.64, -0.2, 0) @ RZ(roll * s) @ RX(up)
        f = a @ T(0, -9.2, 0) @ RX(bend)
        h = f @ T(0, -8.2, 0) @ RX(22)
        P["UpperArm"].append(a); P["ForeArm"].append(f); P["HandR" if s == 1 else "HandL"].append(h)
    o = assemble("SK_Gashadokuro", P)
    B.fit_objects_to_window(o, target_center=(0.0, 0.7, -0.12), target_height=2.2, rot_deg=(0, 0, 190))
    B.add_card_lights([((-1.6, -2.6, 1.6), (0, 0.7, 0.2), (255, 240, 214), 160, 1.4), ((1.8, -1.6, -0.6), (0, 0.7, 0), (255, 170, 96), 80, 1.4), ((0, 2.2, 1.4), (0, 0.7, 0.4), (255, 226, 170), 105, 1.2)])
    finish(sc, "Gashadokuro")


def Oboroguruma():
    sc = B.build_tarot_card_studio("Oboroguruma", (76, 34, 16), (30, 14, 10), (92, 42, 20), (255, 142, 62))
    o = assemble("SK_Oboroguruma", {"Cart": [I], "Roof": [I], "Face": [I], "Wheel": [T(4.62, 4.2, 0.2), T(-4.62, 4.2, 0.2)]})
    B.fit_objects_to_window(o, target_center=(0.0, 0.8, 0.02), target_height=1.7, rot_deg=(-8, 0, 214))
    import random
    r = random.Random(5)
    for k in range(22):  # ghost fire round the wheels and along the road
        x = -0.72 + 1.44 * k / 21
        back = k % 2 == 0
        sz = r.uniform(0.46, 0.8) if back else r.uniform(0.26, 0.42)
        sprite("Fire%d" % k, FIRE, (x, 1.7 if back else 0.1, -0.60 + sz * 0.36 + r.uniform(-0.05, 0.05)), sz, (r.randrange(8), r.randrange(2, 5), 8), em=1.7 if back else 1.35, tint=(255, 150, 70))
    B.add_card_lights([((-1.5, -2.6, 1.6), (0, 0.8, 0), (255, 232, 206), 160, 1.4), ((1.7, -1.8, -0.8), (0, 0.8, -0.2), (255, 128, 52), 120, 1.4), ((0, 2.2, 1.2), (0, 0.8, 0.2), (255, 150, 70), 120, 1.2)])
    finish(sc, "Oboroguruma")


def Susanoo():
    sc = B.build_tarot_card_studio("Susanoo", (30, 58, 78), (12, 24, 36), (44, 76, 96), (140, 200, 236))
    P = {"Kusanagi": [T(0, 0, 0)], "Magatama": [], "Trunk": [T(-5.4, 3.4, 5) @ RZ(38)], "Slab": [T(5.4, 2.4, 5) @ RZ(-24)], "Sign": [T(5.2, 10.6, 5.5) @ RZ(-16)], "Rail": [T(-5.4, 11.4, 6) @ RZ(24)]}
    for i in range(6):
        t = math.radians(i * 60 + 12)
        P["Magatama"].append(T(math.cos(t) * 3.2, 10.4 + 0.3 * math.sin(i * 2), math.sin(t) * 3.2) @ RY(-math.degrees(t) + 90) @ Matrix.Scale(1.15, 4))
    o = assemble("SK_Susanoo", P)
    B.fit_objects_to_window(o, target_center=(0.0, 0.8, 0.0), target_height=2.15, rot_deg=(-4, 0, 180))
    # the storm wall itself: our funnel mesh with its cloud sheet
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "fbx", "SK_SusanooStorm.fbx"))
    m = bpy.data.materials.new("Funnel")
    m.use_nodes = True
    nt = m.node_tree
    bs = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    tx = nt.nodes.new("ShaderNodeTexImage")
    tx.image = bpy.data.images.load(os.path.join(ROOT, "src", "funnel_rgba.png"), check_existing=True)
    nt.links.new(tx.outputs["Color"], bs.inputs["Base Color"])
    fade = nt.nodes.new("ShaderNodeMath"); fade.operation = 'MULTIPLY'; fade.inputs[1].default_value = 0.62
    nt.links.new(tx.outputs["Alpha"], fade.inputs[0]); nt.links.new(fade.outputs[0], bs.inputs["Alpha"])
    nt.links.new(tx.outputs["Color"], bs.inputs["Emission Color"]); bs.inputs["Emission Strength"].default_value = 0.35
    bs.inputs["Roughness"].default_value = 0.9
    if hasattr(m, "surface_render_method"):
        m.surface_render_method = 'DITHERED'
    walls = []
    for q in [x for x in bpy.data.objects if x not in before]:
        if q.type == 'MESH' and q.name.startswith("Wall"):
            q.data.materials.clear(); q.data.materials.append(m); walls.append(q)
        else:
            bpy.data.objects.remove(q, do_unlink=True)
    root = bpy.data.objects.new("StormRoot", None)
    bpy.context.scene.collection.objects.link(root)
    for q in walls:
        q.parent = root
    root.scale = (0.046, 0.046, 0.054)
    root.location = (0, 1.3, -1.12)
    B.add_card_lights([((-1.5, -2.6, 1.6), (0, 0.8, 0), (226, 240, 255), 160, 1.4), ((1.8, -1.7, -0.5), (0, 0.8, 0), (120, 190, 235), 95, 1.4), ((0, 2.4, 1.4), (0, 0.9, 0.3), (170, 220, 255), 110, 1.2)])
    finish(sc, "Susanoo")


if __name__ == "__main__":
    want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for f in (Hyakki, Katashiro, Gashadokuro, Oboroguruma, Susanoo):
        if not want or f.__name__ in want:
            MATS.clear()
            f()
    print("CARDS_DONE", flush=True)
