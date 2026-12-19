# render_item_icons_real.py — Re-render 9 inventory/shop item icons (512x512 RGBA)
# directly from the actual in-game FBX/Blend models with their real baked PBR maps
# and in-game material palettes. Run headless:
#   "D:\SteamLibrary\steamapps\common\Blender\blender.exe" --background --python Tools/render_item_icons_real.py

import bpy
import math
import os
from mathutils import Vector, Euler, Matrix

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
ASSETS = os.path.join(ROOT, "Assets")
OUT_DIR = os.path.join(ASSETS, "Shop")
os.makedirs(OUT_DIR, exist_ok=True)


def setup_scene(accent_rgb=(0.95, 0.90, 0.82), samples=48, res=512):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = 'CYCLES'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    try:
        prefs = bpy.context.preferences.addons['cycles'].preferences
        for dev_type in ('OPTIX', 'CUDA'):
            try:
                prefs.compute_device_type = dev_type
                prefs.get_devices()
                devs = [d for d in prefs.devices if d.type == dev_type]
                if devs:
                    for d in prefs.devices:
                        d.use = (d.type == dev_type)
                    sc.cycles.device = 'GPU'
                    break
            except Exception:
                pass
    except Exception:
        sc.cycles.device = 'CPU'

    sc.render.resolution_x = res
    sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = True
    sc.render.image_settings.file_format = 'PNG'
    sc.render.image_settings.color_mode = 'RGBA'
    sc.view_settings.view_transform = 'AgX'
    sc.view_settings.look = 'AgX - Medium High Contrast'
    sc.view_settings.exposure = 0.2

    w = bpy.data.worlds.new("IconWorld")
    sc.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background")
    if bg:
        bg.inputs[0].default_value = (0.14, 0.16, 0.20, 1.0)
        bg.inputs[1].default_value = 0.85

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 65
    cam_d.clip_start = 0.05
    cam_d.clip_end = 200
    cam = bpy.data.objects.new("Cam", cam_d)
    sc.collection.objects.link(cam)
    cam.location = Vector((0.0, -5.2, 0.35))
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam

    def add_area(name, loc, color, energy, size=2.6):
        ld = bpy.data.lights.new(name, type='AREA')
        ld.color = color
        ld.energy = energy
        ld.size = size
        lo = bpy.data.objects.new(name, ld)
        sc.collection.objects.link(lo)
        lo.location = Vector(loc)
        lo.rotation_euler = (Vector((0, 0, 0)) - lo.location).to_track_quat('-Z', 'Y').to_euler()
        return lo

    # Balanced high-readability studio rig so dark tactical gear reads cleanly on dark UI slots
    add_area("Key", (-2.6, -3.6, 3.2), (1.0, 0.96, 0.91), 380, 2.8)
    add_area("Fill", (3.0, -3.2, 1.4), (0.76, 0.86, 1.0), 190, 3.4)
    add_area("RimTop", (0.4, 2.8, 3.0), accent_rgb, 360, 2.4)
    add_area("RimLow", (-1.8, 2.2, -2.0), (0.85, 0.90, 1.0), 160, 2.4)
    return sc, cam


def make_mat(name, color, metallic=0.0, roughness=0.4, emission=None, emit_strength=0.0,
             transmission=0.0, ior=1.45, alpha=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Alpha"].default_value = alpha
    if transmission > 0:
        if "Transmission Weight" in bsdf.inputs:
            bsdf.inputs["Transmission Weight"].default_value = transmission
        elif "Transmission" in bsdf.inputs:
            bsdf.inputs["Transmission"].default_value = transmission
        bsdf.inputs["IOR"].default_value = ior
    if emission and emit_strength > 0:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emit_strength
    return m


def make_pbr_tex_mat(name, tex_dir, prefix):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = nt.nodes.get("Principled BSDF")

    def load_img(suffix, colorspace='sRGB'):
        p = os.path.join(tex_dir, f"{prefix}_{suffix}.png")
        if not os.path.exists(p):
            return None
        img = bpy.data.images.load(p, check_existing=True)
        img.colorspace_settings.name = colorspace
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        return n

    c = load_img("color", 'sRGB')
    if c:
        nt.links.new(c.outputs["Color"], bsdf.inputs["Base Color"])
    r = load_img("rough", 'Non-Color')
    if r:
        nt.links.new(r.outputs["Color"], bsdf.inputs["Roughness"])
    mt = load_img("metal", 'Non-Color')
    if mt:
        nt.links.new(mt.outputs["Color"], bsdf.inputs["Metallic"])
    nm = load_img("normal", 'Non-Color')
    if nm:
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(nm.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def import_fbx(filepath, tag, skip_substr=("Mark", "_End", "_Handle"), skip_exact=("Handle", "End", "Root")):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=filepath)
    added = [o for o in bpy.data.objects if o not in before]
    keep = []
    for o in added:
        base = o.name.split(".")[0]
        skip = (o.type != 'MESH') or any(s in base for s in skip_substr) or (base in skip_exact)
        if skip:
            bpy.data.objects.remove(o, do_unlink=True)
        else:
            keep.append(o)
    parent = bpy.data.objects.new(tag, None)
    bpy.context.scene.collection.objects.link(parent)
    for o in keep:
        o.parent = parent
    print(f"[{tag}] imported {len(keep)} meshes:", [o.name for o in keep])
    return parent, keep


def append_blend(blend_path, tag, skip_substr=("Mark", "Root", "Collider", "Anchor", "Handle", "End")):
    with bpy.data.libraries.load(blend_path, link=False) as (data_from, data_to):
        data_to.objects = [n for n in data_from.objects if not any(s in n for s in skip_substr)]
    parent = bpy.data.objects.new(tag, None)
    bpy.context.scene.collection.objects.link(parent)
    keep = []
    for o in data_to.objects:
        if o is None:
            continue
        bpy.context.scene.collection.objects.link(o)
        if o.type == 'MESH':
            o.parent = parent
            keep.append(o)
        else:
            bpy.data.objects.remove(o, do_unlink=True)
    print(f"[{tag}] appended {len(keep)} meshes:", [o.name for o in keep])
    return parent, keep


def fit_to_camera(parent, meshes, cam, rot_steps=(), fill=0.82):
    """Center meshes on origin, apply ordered world-axis rotations [('Z', deg), ...], then fit cleanly to camera."""
    bpy.context.view_layer.update()
    mn = Vector((1e9, 1e9, 1e9))
    mx = Vector((-1e9, -1e9, -1e9))
    for o in meshes:
        for v in o.bound_box:
            w = o.matrix_world @ Vector(v)
            for i in range(3):
                mn[i] = min(mn[i], w[i])
                mx[i] = max(mx[i], w[i])
    ctr = (mn + mx) * 0.5
    for o in meshes:
        o.matrix_world.translation -= ctr
    bpy.context.view_layer.update()

    rot_m = Matrix.Identity(4)
    for axis, deg in rot_steps:
        rot_m = Matrix.Rotation(math.radians(deg), 4, axis) @ rot_m
    parent.rotation_euler = rot_m.to_euler('XYZ')
    bpy.context.view_layer.update()

    # Project actual vertices into camera NDC to fit cleanly inside 512x512!
    from bpy_extras.object_utils import world_to_camera_view
    sc = bpy.context.scene

    def ndc_bounds():
        xs, ys = [], []
        for o in meshes:
            mw = o.matrix_world
            # sample vertices (all for small meshes, strided for large)
            verts = o.data.vertices
            step = max(1, len(verts) // 600)
            for i in range(0, len(verts), step):
                co = world_to_camera_view(sc, cam, mw @ verts[i].co)
                xs.append(co.x)
                ys.append(co.y)
        return min(xs), max(xs), min(ys), max(ys)

    # First rough scale to ~2.0 world span
    span = max((mx - mn).x, (mx - mn).y, (mx - mn).z, 1e-4)
    s = 2.0 / span
    parent.scale = (s, s, s)
    bpy.context.view_layer.update()

    # 3 quick iterations of perspective-accurate framing & centering
    for _ in range(3):
        x0, x1, y0, y1 = ndc_bounds()
        cur_w = max(x1 - x0, 1e-4)
        cur_h = max(y1 - y0, 1e-4)
        k = fill / max(cur_w, cur_h)
        s *= k
        parent.scale = (s, s, s)
        bpy.context.view_layer.update()

        x0, x1, y0, y1 = ndc_bounds()
        cx = (x0 + x1) * 0.5
        cy = (y0 + y1) * 0.5
        # shift parent along camera right / up to put projection center at (0.5, 0.5)
        cam_m = cam.matrix_world.to_3x3()
        right = cam_m @ Vector((1, 0, 0))
        up = cam_m @ Vector((0, 1, 0))
        dist = (parent.location - cam.location).length
        fov = cam.data.angle
        vis_span = 2.0 * dist * math.tan(fov * 0.5)
        parent.location += right * ((0.5 - cx) * vis_span) + up * ((0.5 - cy) * vis_span)
        bpy.context.view_layer.update()


def render_out(filename):
    path = os.path.join(OUT_DIR, filename)
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    print("RENDERED:", path)


# ============================================================================
# 1. CombatKnife (BowieKnife.fbx + baked PBR) — crisp diagonal side profile
# ============================================================================
def do_combat_knife():
    sc, cam = setup_scene(accent_rgb=(0.82, 0.90, 1.0))
    p, ms = import_fbx(os.path.join(ASSETS, "Weapons", "BowieKnife.fbx"), "CombatKnife")
    mat = make_pbr_tex_mat("BowiePBR", os.path.join(ASSETS, "Weapons", "tex"), "BowieKnife")
    for o in ms:
        o.data.materials.clear()
        o.data.materials.append(mat)
    # Local Y is length (+Y = blade tip, -Y = grip). Rotate Z=-90 -> blade right; Y=-38 -> diagonal up-right; slight 3/4 tilt
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -90), ('Y', -42), ('Z', 14), ('X', 10)], fill=0.86)
    render_out("item_CombatKnife.png")


# ============================================================================
# 2. FireAxe / Tactical Axe (TacAxe.fbx + baked PBR) — crisp diagonal side profile
# ============================================================================
def do_fire_axe():
    sc, cam = setup_scene(accent_rgb=(1.0, 0.68, 0.48))
    p, ms = import_fbx(os.path.join(ASSETS, "Weapons", "TacAxe.fbx"), "TacAxe")
    mat = make_pbr_tex_mat("TacAxePBR", os.path.join(ASSETS, "Weapons", "tex"), "TacAxeHQ")
    for o in ms:
        o.data.materials.clear()
        o.data.materials.append(mat)
    # Local Y is shaft (+Y = axe head, -Y = grip). Rotate Z=-90 -> head right; Y=-42 -> diagonal up-right
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -90), ('Y', -42), ('Z', 14), ('X', 10)], fill=0.86)
    render_out("item_FireAxe.png")


# ============================================================================
# 3. Crowbar (Crowbar.fbx + baked PBR) — crisp diagonal side profile
# ============================================================================
def do_crowbar():
    sc, cam = setup_scene(accent_rgb=(1.0, 0.52, 0.42))
    p, ms = import_fbx(os.path.join(ASSETS, "Weapons", "Crowbar.fbx"), "Crowbar")
    mat = make_pbr_tex_mat("CrowbarPBR", os.path.join(ASSETS, "Weapons", "tex"), "Crowbar")
    for o in ms:
        o.data.materials.clear()
        o.data.materials.append(mat)
    # Local Y is bar (+Y = curved claw hook). Rotate Z=-90 -> claw right; Y=-42 -> diagonal up-right
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -90), ('Y', -42), ('Z', 14), ('X', 10)], fill=0.86)
    render_out("item_Crowbar.png")


# ============================================================================
# 4. Grenade (grenade.blend — actual ribbed JGSDF frag grenade with PBR)
# ============================================================================
def do_grenade():
    sc, cam = setup_scene(accent_rgb=(0.85, 0.95, 0.55))
    p, ms = append_blend(os.path.join(ASSETS, "Props", "Vehicles", "grenade.blend"), "Grenade")
    fit_to_camera(p, ms, cam, rot_steps=[('X', 14), ('Y', -18), ('Z', -32)], fill=0.80)
    render_out("item_Grenade.png")


# ============================================================================
# 5. Kegare (KegareVial.fbx — dark obsidian-crimson ichor vial)
# ============================================================================
def do_kegare():
    sc, cam = setup_scene(accent_rgb=(0.85, 0.16, 0.22))
    p, ms = import_fbx(os.path.join(ASSETS, "Props", "KegareVial.fbx"), "Kegare")
    cap_m = make_mat("Cap", (0.16, 0.17, 0.19), metallic=0.90, roughness=0.26)
    glass_m = make_mat("Glass", (0.86, 0.90, 0.92), metallic=0.04, roughness=0.05, transmission=0.88, ior=1.48)
    ichor_m = make_mat("Ichor", (0.015, 0.004, 0.008), metallic=0.15, roughness=0.12,
                       emission=(0.38, 0.018, 0.045), emit_strength=0.28)
    label_m = make_mat("Label", (0.72, 0.66, 0.54), metallic=0.0, roughness=0.82)
    seal_m = make_mat("Seal", (0.44, 0.03, 0.025), metallic=0.05, roughness=0.32)
    for o in ms:
        o.data.materials.clear()
        ln = o.name.lower()
        if "cap" in ln:
            o.data.materials.append(cap_m)
        elif "glass" in ln:
            o.data.materials.append(glass_m)
        elif "ichor" in ln:
            o.data.materials.append(ichor_m)
        elif "seal" in ln:
            o.data.materials.append(seal_m)
        else:
            o.data.materials.append(label_m)
    fit_to_camera(p, ms, cam, rot_steps=[('X', 12), ('Y', -16), ('Z', -22)], fill=0.80)
    render_out("item_Kegare.png")


# ============================================================================
# 6. TaintedSpecimen (TaintedSpecimen.fbx — sealed horror specimen jar)
# ============================================================================
def do_tainted_specimen():
    sc, cam = setup_scene(accent_rgb=(0.88, 0.14, 0.20))
    p, ms = import_fbx(os.path.join(ASSETS, "Props", "TaintedSpecimen.fbx"), "TaintedSpecimen")
    cork_m = make_mat("Cork", (0.50, 0.34, 0.19), metallic=0.0, roughness=0.86)
    glass_m = make_mat("Glass", (0.86, 0.90, 0.92), metallic=0.04, roughness=0.05, transmission=0.86, ior=1.48)
    growth_m = make_mat("Growth", (0.24, 0.025, 0.035), metallic=0.08, roughness=0.24,
                        emission=(0.55, 0.03, 0.05), emit_strength=0.35)
    ichor_m = make_mat("Ichor", (0.015, 0.004, 0.008), metallic=0.15, roughness=0.12,
                       emission=(0.30, 0.015, 0.03), emit_strength=0.22)
    label_m = make_mat("Label", (0.72, 0.66, 0.54), metallic=0.0, roughness=0.82)
    string_m = make_mat("String", (0.44, 0.08, 0.06), metallic=0.0, roughness=0.84)
    wax_m = make_mat("WaxSeal", (0.42, 0.025, 0.025), metallic=0.05, roughness=0.30)
    for o in ms:
        o.data.materials.clear()
        ln = o.name.lower()
        if "cork" in ln:
            o.data.materials.append(cork_m)
        elif "glass" in ln:
            o.data.materials.append(glass_m)
        elif "growth" in ln:
            o.data.materials.append(growth_m)
        elif "ichor" in ln:
            o.data.materials.append(ichor_m)
        elif "string" in ln:
            o.data.materials.append(string_m)
        elif "wax" in ln or "seal" in ln:
            o.data.materials.append(wax_m)
        else:
            o.data.materials.append(label_m)
    fit_to_camera(p, ms, cam, rot_steps=[('X', 12), ('Y', -16), ('Z', -26)], fill=0.80)
    render_out("item_TaintedSpecimen.png")


# ============================================================================
# 7. KegareSalve (KegareSalve.fbx — antique brass/pewter salve tin)
# ============================================================================
def do_kegare_salve():
    sc, cam = setup_scene(accent_rgb=(0.95, 0.78, 0.45))
    p, ms = import_fbx(os.path.join(ASSETS, "Props", "KegareSalve.fbx"), "KegareSalve")
    tin_m = make_mat("Tin", (0.46, 0.40, 0.31), metallic=0.86, roughness=0.28)
    lid_m = make_mat("Lid", (0.36, 0.31, 0.24), metallic=0.88, roughness=0.24)
    paper_m = make_mat("Paper", (0.78, 0.72, 0.60), metallic=0.0, roughness=0.80)
    seal_m = make_mat("Seal", (0.46, 0.035, 0.03), metallic=0.04, roughness=0.35)
    for o in ms:
        o.data.materials.clear()
        ln = o.name.lower()
        if "lid" in ln:
            o.data.materials.append(lid_m)
        elif "paper" in ln:
            o.data.materials.append(paper_m)
        elif "seal" in ln:
            o.data.materials.append(seal_m)
        else:
            o.data.materials.append(tin_m)
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -28), ('X', 36)], fill=0.80)
    render_out("item_KegareSalve.png")


# ============================================================================
# 8. FlareGun (WK_FlareGun.fbx — crisp side profile without Mark cubes)
# ============================================================================
def do_flare_gun():
    sc, cam = setup_scene(accent_rgb=(1.0, 0.48, 0.18))
    p, ms = import_fbx(os.path.join(ASSETS, "Props", "Ward", "WK_FlareGun.fbx"), "FlareGun")
    orange_m = make_mat("Orange", (0.94, 0.28, 0.04), metallic=0.10, roughness=0.34)
    black_m = make_mat("Black", (0.055, 0.06, 0.07), metallic=0.45, roughness=0.40)
    for o in ms:
        o.data.materials.clear()
        ln = o.name.lower()
        if "orange" in ln:
            o.data.materials.append(orange_m)
        else:
            o.data.materials.append(black_m)
    # Local Y is barrel length; rotate Z=-90 -> side profile facing camera, then gentle 3/4 turn
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -90), ('Z', 20), ('X', 10), ('Y', -8)], fill=0.82)
    render_out("item_FlareGun.png")


# ============================================================================
# 9. FieldRadio (WK_Radio.fbx — crisp 3/4 view without Mark cubes)
# ============================================================================
def do_field_radio():
    sc, cam = setup_scene(accent_rgb=(0.50, 0.95, 0.58))
    p, ms = import_fbx(os.path.join(ASSETS, "Props", "Ward", "WK_Radio.fbx"), "FieldRadio")
    od_m = make_mat("OD", (0.24, 0.30, 0.18), metallic=0.35, roughness=0.46)
    black_m = make_mat("Black", (0.06, 0.065, 0.075), metallic=0.48, roughness=0.36)
    yellow_m = make_mat("Yellow", (0.96, 0.74, 0.10), metallic=0.15, roughness=0.22,
                        emission=(0.98, 0.78, 0.14), emit_strength=1.1)
    for o in ms:
        o.data.materials.clear()
        ln = o.name.lower()
        if "od" in ln:
            o.data.materials.append(od_m)
        elif "yellow" in ln:
            o.data.materials.append(yellow_m)
        else:
            o.data.materials.append(black_m)
    fit_to_camera(p, ms, cam, rot_steps=[('Z', -24), ('X', 10)], fill=0.84)
    render_out("item_FieldRadio.png")


if __name__ == "__main__":
    do_combat_knife()
    do_fire_axe()
    do_crowbar()
    do_kegare()
    do_tainted_specimen()
    do_kegare_salve()
    do_flare_gun()
    do_field_radio()
    print("ALL_8_POLISHED_ICONS_DONE")
