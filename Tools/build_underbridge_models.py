import bpy
import bmesh
import math
import os

# Export straight to approved Open Cloud upload directory (Assets\Shop) so Roblox Open Cloud can upload .glb directly!
OUT_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop"
os.makedirs(OUT_DIR, exist_ok=True)

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def make_mat(name, color, metallic=0.0, roughness=0.55, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission:
        bsdf.inputs["Emission Color"].default_value = (*emission, 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m

def smooth_obj(o):
    for p in o.data.polygons:
        p.use_smooth = True

def add_bevel_box(name, loc, dim, mat, rot=(0,0,0), bevel=0.04, segs=3, subdiv=0):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    o.scale = dim
    bpy.ops.object.transform_apply(scale=True)
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = bevel
        b.segments = segs
        bpy.ops.object.modifier_apply(modifier=b.name)
    if subdiv > 0:
        s = o.modifiers.new("Subd", 'SUBSURF')
        s.levels = subdiv
        s.render_levels = subdiv
        bpy.ops.object.modifier_apply(modifier=s.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o

def add_cyl(name, loc, r1, r2, depth, mat, rot=(0,0,0), verts=32, bevel=0.02):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=depth, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    if bevel > 0:
        b = o.modifiers.new("Bevel", 'BEVEL')
        b.width = bevel
        b.segments = 2
        bpy.ops.object.modifier_apply(modifier=b.name)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o

def add_sphere(name, loc, r, mat, scale=(1,1,1), segs=36, rings=24):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r, location=loc)
    o = bpy.context.active_object
    o.name = name
    o.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    smooth_obj(o)
    o.data.materials.append(mat)
    return o

def add_torus(name, loc, major_r, minor_r, mat, rot=(0,0,0), maj_seg=36, min_seg=18):
    bpy.ops.mesh.primitive_torus_add(major_segments=maj_seg, minor_segments=min_seg, major_radius=major_r, minor_radius=minor_r, location=loc, rotation=[math.radians(a) for a in rot])
    o = bpy.context.active_object
    o.name = name
    smooth_obj(o)
    o.data.materials.append(mat)
    return o

def export_glb(filename):
    path = os.path.join(OUT_DIR, filename)
    # Count triangles across scene
    tris = 0
    for o in bpy.context.scene.objects:
        if o.type == 'MESH':
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', export_materials='EXPORT', export_yup=True)
    print(f"EXPORTED: {filename} ({tris} tris, {os.path.getsize(path)} bytes)")

# ==============================================================================
# MODEL 1: High-Poly Carved Stone Jizo Wayside Shrine (Under-Bridge Focal Piece)
# Scale in meters (Roblox imports 1m ~ 3.57 studs or scales via ScaleTo nicely)
# ==============================================================================
def build_jizo_shrine():
    clear_scene()
    granite  = make_mat("Granite", (0.34, 0.35, 0.34), 0.05, 0.78)
    moss     = make_mat("MossStone", (0.24, 0.30, 0.22), 0.02, 0.85)
    cedar    = make_mat("DarkCedar", (0.16, 0.10, 0.07), 0.04, 0.65)
    tile     = make_mat("KawaraTile", (0.11, 0.13, 0.16), 0.22, 0.42)
    redcloth = make_mat("VermilionCloth", (0.68, 0.10, 0.08), 0.0, 0.72)
    bronze   = make_mat("AgedBronze", (0.28, 0.32, 0.26), 0.85, 0.38)
    wax      = make_mat("WaxCandle", (0.90, 0.84, 0.72), 0.0, 0.45)
    flame    = make_mat("CandleFlame", (1.0, 0.68, 0.22), 0.0, 0.15, (1.0, 0.62, 0.15), 8.0)
    gold     = make_mat("GoldTrim", (0.82, 0.62, 0.22), 0.92, 0.25)

    # Stepped carved stone altar plinth
    add_bevel_box("BaseStep1", (0, 0, 0.18), (2.6, 2.0, 0.36), moss, bevel=0.05, segs=3)
    add_bevel_box("BaseStep2", (0, 0.05, 0.48), (2.1, 1.55, 0.28), granite, bevel=0.04, segs=3)
    add_bevel_box("AltarDeck", (0, 0.10, 0.72), (1.75, 1.25, 0.22), granite, bevel=0.04, segs=3)

    # Sculpted Lotus Pedestal for Jizo statue
    add_cyl("LotusBase", (0, 0.22, 0.92), 0.44, 0.36, 0.20, granite, verts=32)
    for i in range(12):
        ang = i * (2 * math.pi / 12)
        px, py = math.cos(ang) * 0.38, 0.22 + math.sin(ang) * 0.38
        add_sphere(f"Petal_{i}", (px, py, 0.96), 0.11, granite, scale=(1.0, 1.4, 0.7), segs=16, rings=12)

    # High-Poly Sculpted Jizo Bosatsu Stone Statue
    add_cyl("JizoRobeLow", (0, 0.22, 1.26), 0.34, 0.27, 0.56, granite, verts=36, bevel=0.03)
    add_sphere("JizoShoulders", (0, 0.22, 1.54), 0.27, granite, scale=(1.08, 0.85, 0.75))
    add_cyl("JizoNeck", (0, 0.22, 1.70), 0.11, 0.10, 0.12, granite, verts=24, bevel=0.01)
    add_sphere("JizoHead", (0, 0.22, 1.90), 0.20, granite, scale=(0.94, 0.98, 1.10), segs=36, rings=24)
    # Ears & serene stone halo disc (Kōhai) behind head!
    add_sphere("EarL", (-0.19, 0.22, 1.88), 0.045, granite, scale=(0.5, 0.7, 1.5), segs=14, rings=10)
    add_sphere("EarR", (0.19, 0.22, 1.88), 0.045, granite, scale=(0.5, 0.7, 1.5), segs=14, rings=10)
    add_cyl("StoneHalo", (0, 0.46, 1.88), 0.34, 0.34, 0.05, moss, rot=(90, 0, 0), verts=36, bevel=0.015)
    add_torus("HaloRim", (0, 0.44, 1.88), 0.33, 0.025, granite, rot=(90, 0, 0))
    # Iconic Vermilion Jizo Cloth Bib (Yodarekake) draped over chest
    add_cyl("RedBib", (0, 0.02, 1.52), 0.24, 0.14, 0.30, redcloth, rot=(18, 0, 0), verts=28, bevel=0.01)
    add_torus("BibCollar", (0, 0.18, 1.66), 0.16, 0.032, redcloth, rot=(10, 0, 0))
    # Clasped praying hands
    add_sphere("Hands", (0, -0.04, 1.40), 0.10, granite, scale=(1.2, 0.8, 0.9), segs=20, rings=14)

    # Ornate Timber Shrine Canopy Frame (4 carved cedar pillars + brackets + beams)
    for sx in (-0.86, 0.86):
        for sy in (-0.54, 0.68):
            add_cyl(f"Pillar_{sx}_{sy}", (sx, sy, 1.72), 0.09, 0.082, 1.92, cedar, verts=24, bevel=0.015)
            add_cyl(f"PillarBase_{sx}_{sy}", (sx, sy, 0.82), 0.13, 0.11, 0.12, bronze, verts=24, bevel=0.01)
            # Carved wooden bracket capital (Masugumi)
            add_bevel_box(f"Cap_{sx}_{sy}", (sx, sy, 2.66), (0.28, 0.28, 0.14), cedar, bevel=0.02, segs=2)
    add_bevel_box("BeamFront", (0, -0.54, 2.74), (2.1, 0.16, 0.18), cedar, bevel=0.02, segs=2)
    add_bevel_box("BeamBack", (0, 0.68, 2.74), (2.1, 0.16, 0.18), cedar, bevel=0.02, segs=2)
    add_bevel_box("BeamL", (-0.86, 0.07, 2.74), (0.16, 1.52, 0.18), cedar, bevel=0.02, segs=2)
    add_bevel_box("BeamR", (0.86, 0.07, 2.74), (0.16, 1.52, 0.18), cedar, bevel=0.02, segs=2)
    # Lattice back wall behind statue
    add_bevel_box("BackPanel", (0, 0.68, 1.65), (1.65, 0.08, 1.70), cedar, bevel=0.015, segs=2)

    # High-Poly Curved Japanese Kawara Tiled Roof with Individual Ribbed Tiles & Ridge Finials!
    add_bevel_box("RoofFront", (0, -0.44, 3.06), (2.72, 1.28, 0.12), tile, rot=(28, 0, 0), bevel=0.02, segs=2)
    add_bevel_box("RoofBack", (0, 0.58, 3.06), (2.72, 1.28, 0.12), tile, rot=(-28, 0, 0), bevel=0.02, segs=2)
    # Individual curved cylindrical kawara roof tile ribs along both roof slopes!
    for i in range(-7, 8):
        tx = i * 0.18
        add_cyl(f"TileF_{i}", (tx, -0.44, 3.13), 0.042, 0.042, 1.26, tile, rot=(62, 0, 0), verts=12, bevel=0.0)
        add_cyl(f"TileB_{i}", (tx, 0.58, 3.13), 0.042, 0.042, 1.26, tile, rot=(-62, 0, 0), verts=12, bevel=0.0)
        # Round eave tile cap discs along front eave!
        add_cyl(f"EaveCap_{i}", (tx, -1.01, 2.83), 0.046, 0.046, 0.04, gold if i % 3 == 0 else tile, rot=(90, 0, 0), verts=14, bevel=0.0)
    # Ornate Main Roof Ridge Beam (Mune) + Curved Onigawara End-Caps
    add_bevel_box("RidgeBeam", (0, 0.07, 3.44), (2.82, 0.24, 0.22), tile, bevel=0.03, segs=2)
    add_cyl("RidgeRoll", (0, 0.07, 3.58), 0.09, 0.09, 2.86, tile, rot=(0, 90, 0), verts=20, bevel=0.0)
    for sx in (-1.42, 1.42):
        add_bevel_box(f"Onigawara_{sx}", (sx, 0.07, 3.56), (0.14, 0.34, 0.42), gold, rot=(0, sx * 8, 0), bevel=0.03, segs=2)

    # Bronze Incense Burner (Kōro) + Glowing Offering Candles + Bamboo Flower Vases
    add_cyl("IncenseBowl", (0, -0.44, 0.94), 0.16, 0.20, 0.22, bronze, verts=28, bevel=0.02)
    add_torus("IncenseRim", (0, -0.44, 1.05), 0.20, 0.025, bronze)
    for sx in (-0.54, 0.54):
        add_cyl(f"Candle_{sx}", (sx, -0.44, 0.96), 0.045, 0.042, 0.26, wax, verts=20, bevel=0.008)
        add_sphere(f"Flame_{sx}", (sx, -0.44, 1.13), 0.038, flame, scale=(0.7, 0.7, 1.7), segs=14, rings=10)
        add_cyl(f"BambooVase_{sx}", (sx * 1.18, -0.22, 0.96), 0.055, 0.06, 0.28, moss, verts=18, bevel=0.008)

    export_glb("UnderBridge_JizoShrine.glb")

# ==============================================================================
# MODEL 2: High-Poly Under-Bridge Survivor Campfire Kettle & Hanging Chochin Rig
# ==============================================================================
def build_camp_hearth():
    clear_scene()
    stone  = make_mat("RiverStone", (0.28, 0.29, 0.30), 0.05, 0.80)
    char   = make_mat("CharredWood", (0.10, 0.07, 0.06), 0.02, 0.88)
    ember  = make_mat("HotEmber", (1.0, 0.32, 0.05), 0.0, 0.3, (1.0, 0.35, 0.04), 10.0)
    iron   = make_mat("CastIron", (0.11, 0.12, 0.14), 0.88, 0.42)
    brass  = make_mat("Brass", (0.76, 0.58, 0.24), 0.92, 0.28)
    wood   = make_mat("WeatheredWood", (0.28, 0.18, 0.12), 0.04, 0.72)
    cloth  = make_mat("CanvasRoll", (0.26, 0.30, 0.22), 0.0, 0.85)
    paper  = make_mat("LanternPaper", (0.98, 0.72, 0.38), 0.0, 0.4, (1.0, 0.52, 0.16), 5.5)
    redp   = make_mat("RedLantern", (0.88, 0.16, 0.12), 0.0, 0.4, (0.95, 0.18, 0.10), 4.5)

    # Ring of 14 sculpted river stones around fire pit
    for i in range(14):
        a = i * (2 * math.pi / 14)
        rx, ry = math.cos(a) * 0.78, math.sin(a) * 0.78
        sc = 0.88 + (i % 3) * 0.12
        add_sphere(f"PitRock_{i}", (rx, ry, 0.14), 0.20 * sc, stone, scale=(1.1, 0.9, 0.72), segs=16, rings=12)

    # Glowing ember coal bed + crossed charred logs
    add_cyl("EmberBed", (0, 0, 0.08), 0.62, 0.55, 0.12, ember, verts=24, bevel=0.02)
    for i in range(5):
        a = i * (2 * math.pi / 5) + 0.3
        add_cyl(f"Log_{i}", (math.cos(a)*0.22, math.sin(a)*0.22, 0.18), 0.07, 0.06, 0.82, char, rot=(72, 0, math.degrees(a)), verts=16, bevel=0.01)

    # Iron Tripod Stand + Hanging Cast-Iron Tea/Stew Kettle (Tetsubin)
    for i in range(3):
        a = i * (2 * math.pi / 3)
        lx, ly = math.cos(a) * 0.54, math.sin(a) * 0.54
        add_cyl(f"TripodLeg_{i}", (lx, ly, 0.88), 0.032, 0.026, 1.85, iron, rot=(22 * math.sin(a), -22 * math.cos(a), 0), verts=16, bevel=0.005)
    add_torus("TripodRing", (0, 0, 1.66), 0.08, 0.022, iron, rot=(90, 0, 0))
    add_cyl("KettleChain", (0, 0, 1.32), 0.018, 0.018, 0.62, iron, verts=12, bevel=0.0)
    # Cast-iron kettle body + lid + curved handle + spout
    add_sphere("KettleBody", (0, 0, 0.86), 0.28, iron, scale=(1.05, 1.05, 0.82), segs=32, rings=20)
    add_cyl("KettleLid", (0, 0, 1.08), 0.15, 0.12, 0.05, iron, verts=24, bevel=0.01)
    add_sphere("KettleKnob", (0, 0, 1.13), 0.04, brass, segs=16, rings=12)
    add_torus("KettleHandle", (0, 0, 1.06), 0.24, 0.018, iron, rot=(90, 0, 0))
    add_cyl("KettleSpout", (0.28, 0, 0.92), 0.045, 0.028, 0.24, iron, rot=(0, 58, 0), verts=16, bevel=0.005)

    # Handcrafted Slatted Timber Survivor Benches (2 curved/angled around the fire!)
    for bi, (bx, by, byaw) in enumerate([(-1.75, -0.55, 22), (1.75, -0.45, -26)]):
        # Bench seat planks (3 beveled cedar planks)
        for pi in (-0.18, 0.0, 0.18):
            ang = math.radians(byaw)
            px = bx - math.sin(ang) * pi
            py = by + math.cos(ang) * pi
            add_bevel_box(f"BenchPlank_{bi}_{pi}", (px, py, 0.48), (1.75, 0.15, 0.07), wood, rot=(0, 0, byaw), bevel=0.015, segs=2)
        for lx in (-0.65, 0.65):
            ang = math.radians(byaw)
            px = bx + math.cos(ang) * lx
            py = by + math.sin(ang) * lx
            add_bevel_box(f"BenchLeg_{bi}_{lx}", (px, py, 0.23), (0.14, 0.48, 0.46), wood, rot=(0, 0, byaw), bevel=0.02, segs=2)

    # Supply Barrel + Rolled Canvas Pack next to bench
    add_cyl("SupplyBarrel", (-1.55, 1.15, 0.46), 0.34, 0.34, 0.92, wood, verts=28, bevel=0.02)
    add_torus("BarrelHoop1", (-1.55, 1.15, 0.22), 0.345, 0.018, iron)
    add_torus("BarrelHoop2", (-1.55, 1.15, 0.70), 0.345, 0.018, iron)
    add_cyl("SleepRoll", (-1.10, 1.45, 0.18), 0.16, 0.16, 0.78, cloth, rot=(90, 0, 38), verts=24, bevel=0.02)

    # Pair of High-Poly Hanging Ribbed Japanese Chochin Paper Lanterns on Wooden Lantern Posts
    for li, (lx, ly, lmat) in enumerate([(-1.95, 1.85, redp), (1.95, 1.85, paper)]):
        add_cyl(f"LPost_{li}", (lx, ly, 1.15), 0.065, 0.055, 2.30, wood, verts=20, bevel=0.01)
        armX = lx + (0.34 if lx < 0 else -0.34)
        add_bevel_box(f"LArm_{li}", ((lx + armX)/2, ly, 2.22), (0.58, 0.08, 0.08), wood, bevel=0.015, segs=2)
        # Ribbed Chochin lantern body (multiple stacked toroidal ribs + glowing paper oval)
        add_sphere(f"ChochinCore_{li}", (armX, ly, 1.86), 0.20, lmat, scale=(0.95, 0.95, 1.38), segs=32, rings=24)
        for rz in (-0.16, -0.08, 0.0, 0.08, 0.16):
            r_ring = 0.19 * math.sqrt(max(0.15, 1.0 - (rz / 0.26) ** 2))
            add_torus(f"ChochinRib_{li}_{rz}", (armX, ly, 1.86 + rz), r_ring, 0.009, iron)
        add_cyl(f"ChochinTop_{li}", (armX, ly, 2.13), 0.11, 0.13, 0.06, iron, verts=24, bevel=0.008)
        add_cyl(f"ChochinBot_{li}", (armX, ly, 1.59), 0.13, 0.10, 0.06, iron, verts=24, bevel=0.008)

    export_glb("UnderBridge_CampHearth.glb")

# ==============================================================================
# MODEL 3: High-Poly Heavy Stone Bridge Pier Pedestal (wraps grounded bridge legs!)
# ==============================================================================
def build_pier_pedestal():
    clear_scene()
    stone = make_mat("PierGranite", (0.30, 0.31, 0.33), 0.06, 0.78)
    moss  = make_mat("PierMoss", (0.22, 0.28, 0.21), 0.04, 0.84)
    iron  = make_mat("IronCollar", (0.14, 0.15, 0.17), 0.88, 0.38)

    # Stepped chamfered stone foundation pier (1.6m wide base tapering to 1.0m socket with iron anchor collar & bolts!)
    add_bevel_box("FootingBot", (0, 0, 0.35), (1.65, 1.65, 0.70), moss, bevel=0.06, segs=3)
    add_bevel_box("FootingMid", (0, 0, 0.92), (1.30, 1.30, 0.48), stone, bevel=0.05, segs=3)
    add_bevel_box("FootingTop", (0, 0, 1.32), (1.02, 1.02, 0.34), stone, bevel=0.04, segs=3)
    add_bevel_box("IronCollar", (0, 0, 1.56), (0.86, 0.86, 0.24), iron, bevel=0.025, segs=2)
    # 8 heavy hex iron anchor bolts around collar
    for sx in (-0.34, 0.34):
        for sy in (-0.34, 0.34):
            add_cyl(f"Bolt_{sx}_{sy}", (sx, sy, 1.70), 0.055, 0.055, 0.08, iron, verts=6, bevel=0.008)

    export_glb("UnderBridge_PierPedestal.glb")

build_jizo_shrine()
build_camp_hearth()
build_pier_pedestal()
print("ALL_HIGHPOLY_UNDERBRIDGE_DONE")
