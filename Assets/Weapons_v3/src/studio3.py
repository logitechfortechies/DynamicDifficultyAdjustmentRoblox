# studio.py - consistent preview renders for gun models (Cycles CPU)
import bpy, math
from mathutils import Vector

def bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    mn = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
    mx = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
    return mn, mx

def _studio_coll():
    sc = bpy.context.scene
    c = bpy.data.collections.get("Studio")
    if c is None:
        c = bpy.data.collections.new("Studio"); sc.collection.children.link(c)
    for o in list(c.objects): bpy.data.objects.remove(o, do_unlink=True)
    return c

def setup(objs, res=(1280, 720), samples=40, gpu=False):
    sc = bpy.context.scene
    SC = _studio_coll()
    sc.render.engine = 'CYCLES'
    sc.cycles.device = 'GPU' if gpu else 'CPU'
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    try: sc.cycles.denoiser = 'OPENIMAGEDENOISE'
    except Exception: pass
    sc.cycles.max_bounces = 6
    sc.render.resolution_x, sc.render.resolution_y = res
    sc.render.film_transparent = False
    sc.view_settings.view_transform = 'AgX'
    try: sc.view_settings.look = 'AgX - Medium High Contrast'
    except Exception: pass
    w = bpy.data.worlds.get("StudioWorld") or bpy.data.worlds.new("StudioWorld"); sc.world = w; w.use_nodes = True
    N, Lk = w.node_tree.nodes, w.node_tree.links
    for n in list(N): N.remove(n)
    out = N.new("ShaderNodeOutputWorld"); bg = N.new("ShaderNodeBackground"); Lk.new(bg.outputs[0], out.inputs[0])
    tc = N.new("ShaderNodeTexCoord"); sep = N.new("ShaderNodeSeparateXYZ"); Lk.new(tc.outputs["Generated"], sep.inputs[0])
    ramp = N.new("ShaderNodeValToRGB"); Lk.new(sep.outputs[2], ramp.inputs[0])
    # sky for reflections: dark floor, soft horizon band, bright overhead
    ramp.color_ramp.elements[0].position = 0.40; ramp.color_ramp.elements[0].color = (0.012, 0.012, 0.014, 1)
    e = ramp.color_ramp.elements.new(0.52); e.color = (0.30, 0.31, 0.33, 1)
    e = ramp.color_ramp.elements.new(0.62); e.color = (0.06, 0.062, 0.07, 1)
    ramp.color_ramp.elements[-1].position = 0.95; ramp.color_ramp.elements[-1].color = (0.55, 0.56, 0.58, 1)
    lp = N.new("ShaderNodeLightPath"); mix = N.new("ShaderNodeMix"); mix.data_type = 'RGBA'
    Lk.new(lp.outputs["Is Camera Ray"], mix.inputs[0]); Lk.new(ramp.outputs[0], mix.inputs[6])
    mix.inputs[7].default_value = (0.045, 0.047, 0.052, 1)
    Lk.new(mix.outputs[2], bg.inputs[0]); bg.inputs[1].default_value = 1.0
    mn, mx = bbox(objs); ctr = (mn + mx) / 2; size = (mx - mn).length
    # lights scaled to the model
    def area(name, loc, energy, sz, color=(1, 1, 1)):
        l = bpy.data.lights.new(name, 'AREA'); l.energy = energy * size * size; l.size = sz * size; l.color = color
        o = bpy.data.objects.new(name, l); SC.objects.link(o)
        o.location = ctr + Vector(loc) * size
        d = ctr - o.location; o.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
        return o
    area("Key", (-0.9, 0.5, 0.9), 34, 0.8, (1.0, 0.96, 0.9))
    area("Fill", (1.0, -0.4, 0.3), 14, 1.2, (0.85, 0.9, 1.0))
    area("Rim", (0.2, 1.2, 0.6), 36, 0.5, (1, 1, 1))
    area("Top", (0, 0, 1.4), 10, 1.5)
    # backdrop plane under the gun
    me = bpy.data.meshes.new("Floor"); h = size * 6
    me.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)])
    pl = bpy.data.objects.new("Floor", me); SC.objects.link(pl)
    pl.location = (ctr.x, ctr.y, mn.z - size * 0.06)
    pm = bpy.data.materials.new("floor"); pm.use_nodes = True
    pb = pm.node_tree.nodes["Principled BSDF"]; pb.inputs["Base Color"].default_value = (0.06, 0.062, 0.068, 1); pb.inputs["Roughness"].default_value = 0.6
    pl.data.materials.append(pm)
    return ctr, size

def shot(path, ctr, size, direction, lens=60, dist=1.0, ortho=False, target_off=(0, 0, 0)):
    sc = bpy.context.scene
    cam_d = bpy.data.cameras.new("Cam"); cam = bpy.data.objects.new("Cam", cam_d); bpy.data.collections["Studio"].objects.link(cam)
    d = Vector(direction).normalized()
    tgt = ctr + Vector(target_off) * size
    if ortho:
        cam_d.type = 'ORTHO'; cam_d.ortho_scale = size * 1.05
        cam.location = tgt + d * size * 3
    else:
        cam_d.lens = lens
        half = math.atan(18.0 / lens)
        cam.location = tgt + d * (size * 0.50 * dist / math.tan(half))
    cam_d.clip_end = size * 100
    cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = cam
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
    bpy.data.objects.remove(cam, do_unlink=True)

# gun convention: muzzle -Y, top +Z, gun's right side is -X
VIEWS = {
    "right34": (-1.0, 0.55, 0.45),   # behind-right, above: roughly the over-the-shoulder view
    "left34": (1.0, -0.35, 0.30),    # front-left
    "side": (-1.0, 0.0, 0.0),        # right profile
}
