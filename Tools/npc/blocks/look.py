# look.py - colours on the heavy mesh, and a quick picture
import bpy, numpy as np, math, sys
from sdf import Field
def fbm(p, f, seed, oc=4):
    """value noise at points"""
    g = np.random.default_rng(seed); out = np.zeros(len(p), np.float32); amp, tot = 1.0, 0
    for o in range(oc):
        lat = g.random((32, 32, 32)).astype(np.float32) * 2 - 1; q = p * f + g.random(3) * 31; i = np.floor(q).astype(int); t = q - i; t = t * t * (3 - 2 * t); i &= 31; j = (i + 1) & 31
        c = 0
        for a in (0, 1):
            for b in (0, 1):
                for d in (0, 1):
                    w = (t[:, 0] if a else 1 - t[:, 0]) * (t[:, 1] if b else 1 - t[:, 1]) * (t[:, 2] if d else 1 - t[:, 2])
                    c = c + w * lat[j[:, 0] if a else i[:, 0], j[:, 1] if b else i[:, 1], j[:, 2] if d else i[:, 2]]
        out += amp * c; tot += amp; amp *= .5; f *= 2.07
    return out / tot
mix = lambda a, b, t: a * (1 - t[:, None]) + np.array(b) * t[:, None]
def colour(M, tone=(.60, .61, .54), seed=3):
    """grey dead skin, black veins, bruises; Kegare black-violet; old bone; flesh that is nearly black (black ichor, never red blood)"""
    p = M['v']; k, b, r = M['m'].T
    n1, n2, n3 = fbm(p, 1.7, seed), fbm(p, 7, seed + 1), fbm(p, 22, seed + 2, 2)
    c = np.tile(np.array(tone), (len(p), 1)) * (1 + .12 * n2[:, None] + .08 * n3[:, None])
    c = mix(c, (.40, .44, .37), np.clip(n1 * 1.5 + .1, 0, .6)) # moss grey patches
    c = mix(c, (.33, .23, .27), np.clip(-n1 * 1.7 - .15, 0, .6)) # bruise
    far = np.clip(fbm(p, 1.1, seed + 13, 2) * 2.2 + .35, 0, 1) # veins only in places, thin
    v = 1 - np.abs(fbm(p, 2.0, seed + 7, 3)) * 15; c = mix(c, (.06, .04, .055), np.clip(v, 0, 1) * .9 * far)
    v = 1 - np.abs(fbm(p, 4.1, seed + 9, 2)) * 16; c = mix(c, (.15, .10, .12), np.clip(v, 0, 1) * .6 * far)
    bone = mix(np.tile((.66, .60, .46), (len(p), 1)) * (1 + .2 * n3[:, None]), (.22, .17, .11), np.clip(n2 * 1.3 + .15, 0, .8))
    flesh = mix(np.tile((.13, .045, .055), (len(p), 1)), (.035, .02, .025), np.clip(n2 * 1.5 + .4, 0, 1))
    keg = mix(np.tile((.055, .035, .05), (len(p), 1)), (.17, .05, .10), np.clip(n2 * 1.4, 0, .8))
    w = np.stack([np.clip(k * 1.3, 0, 1), np.clip((b - .35) * 3, 0, 1), np.clip(r * 1.3, 0, 1)], 1)
    c = mix(c, (.12, .07, .08), np.clip(np.clip(k + r, 0, 1) * (1 - np.clip(k + r, 0, 1)) * 4, 0, 1) * .9) # dark rim where the skin ends
    c = c * (1 - w[:, 2:3]) + flesh * w[:, 2:3]; c = c * (1 - w[:, 0:1]) + keg * w[:, 0:1]; c = c * (1 - w[:, 1:2]) + bone * w[:, 1:2]
    ao = M['ao']; c = c * (0.22 + 0.78 * ao ** 1.25)[:, None]; c = mix(c, (.03, .015, .02), np.clip(.55 - ao, 0, 1) * 1.1)
    c *= (1 + .25 * np.clip(-M['cav'] * 0, -1, 1))[:, None]
    rough = .62 + .2 * n3 - .34 * np.clip(r + k * .8, 0, 1) + .1 * b
    return np.clip(c, 0, 1), np.clip(rough, .18, .95)
def mesh_obj(name, M, col=None):
    """Roblox axes (x, y up, z back) -> Blender (x, -z, y)"""
    v = M['v']; me = bpy.data.meshes.new(name); me.vertices.add(len(v)); me.vertices.foreach_set('co', np.stack([v[:, 0], -v[:, 2], v[:, 1]], 1).astype(np.float32).ravel())
    f = M['f']; me.loops.add(len(f) * 3); me.polygons.add(len(f)); me.polygons.foreach_set('loop_start', np.arange(0, len(f) * 3, 3)); me.polygons.foreach_set('loop_total', np.full(len(f), 3)); me.loops.foreach_set('vertex_index', f.ravel().astype(np.int32)); me.update(); me.validate()
    me.polygons.foreach_set('use_smooth', np.ones(len(me.polygons), bool))
    if col is not None:
        c, rg = col; a = me.color_attributes.new('Col', 'FLOAT_COLOR', 'POINT'); lin = np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4); a.data.foreach_set('color', np.concatenate([lin, rg[:, None]], 1).astype(np.float32).ravel())
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); return o
def vmat(name='V'):
    m = bpy.data.materials.new(name); m.use_nodes = True; n = m.node_tree.nodes; b = n['Principled BSDF']; a = n.new('ShaderNodeVertexColor'); a.layer_name = 'Col'
    m.node_tree.links.new(a.outputs['Color'], b.inputs['Base Color']); m.node_tree.links.new(a.outputs['Alpha'], b.inputs['Roughness']); return m
def eye_obj(p, r):
    bpy.ops.mesh.primitive_cube_add(size=2, location=(p[0], -p[2], p[1])); o = bpy.context.object; o.scale = (r, r * .5, r * .8); bpy.ops.object.transform_apply(location=False, rotation=False, scale=True); m = bpy.data.materials.new('Eye'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.9, .02, .01, 1); b.inputs['Emission Color'].default_value = (1, .03, .01, 1); b.inputs['Emission Strength'].default_value = 3.2; o.data.materials.append(m); return o
def clear(): bpy.ops.wm.read_factory_settings(use_empty=True)
def stage(cam, aim, path, res=(900, 1100), lens=70, samples=24):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = samples; s.cycles.use_denoising = True; s.render.resolution_x, s.render.resolution_y = res; s.view_settings.view_transform = 'AgX'
    w = bpy.data.worlds.new('W'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.10, .11, .13, 1); w.node_tree.nodes['Background'].inputs[1].default_value = 1.0
    from mathutils import Vector
    B = lambda p: Vector((p[0], -p[2], p[1]))
    for p, e, sz, c in (((-4, 5, -6), 420, 3, (1, .95, .86)), ((5, 3, 4), 380, 2, (.6, .75, 1)), ((4, 0, -5), 60, 4, (.8, .85, 1))):
        l = bpy.data.lights.new('L', 'AREA'); l.energy, l.size, l.color = e, sz, c; o = bpy.data.objects.new('L', l); bpy.context.collection.objects.link(o); o.location = B(p) + B(aim); o.rotation_euler = (B(aim) - o.location).to_track_quat('-Z', 'Y').to_euler()
    c = bpy.data.cameras.new('C'); c.lens = lens; o = bpy.data.objects.new('C', c); bpy.context.collection.objects.link(o); o.location = B(cam); o.rotation_euler = (B(aim) - B(cam)).to_track_quat('-Z', 'Y').to_euler(); s.camera = o
    s.render.filepath = path; bpy.ops.render.render(write_still=True)
