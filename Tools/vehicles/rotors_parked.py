import bpy, math
from mathutils import Vector, Matrix
base=r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Props\Vehicles"
# the parked rotors: every blade swung back over the tail round its own pin; nothing else changes, so the paint fits
SPEC={"TLN_Apache":(4,38,4.2,{0:(84,-1.0),1:(96,-1.0),2:(92,4.6),3:(88,4.6)}),
      "TLN_Hind":(5,22,4.4,{0:(83,-.6),1:(90,-1.2),2:(97,-.6),3:(93.5,4.8),4:(86.5,4.8)}),
      "TLN_Hip":(5,22,4.4,{0:(83,-.6),1:(90,-1.2),2:(97,-.6),3:(93.5,4.8),4:(86.5,4.8)})}
bpy.ops.wm.read_factory_settings(use_empty=True)
keep=[]
for n,(nb,a0,root,fold) in SPEC.items():
    before=set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=base+"\\"+n+".fbx")
    for o in list(set(bpy.data.objects)-before):
        if o.name.startswith(n+"_RotorMain_Rotor") or (n=="TLN_Apache" and "_Mark" in o.name): keep.append(o)
        else: bpy.data.objects.remove(o,do_unlink=True)
    o=[k for k in keep if k.name.startswith(n+"_RotorMain")][0]
    me=o.data; mw=o.matrix_world.copy(); me.transform(mw); o.matrix_world=Matrix.Identity(4)
    zs=[v.co.z for v in me.vertices if math.hypot(v.co.x,v.co.y)<6]; hz={"TLN_Apache":14.48}.get(n,15.92)
    moved=0
    for v in me.vertices:
        r=math.hypot(v.co.x,v.co.y)
        if r<root*.93: continue
        a=math.degrees(math.atan2(v.co.y,v.co.x))
        k=min(range(nb),key=lambda i:abs((a-a0-360*i/nb+180)%360-180)); ak=a0+360*k/nb; ar=math.radians(ak)
        along=v.co.x*math.cos(ar)+v.co.y*math.sin(ar)
        if along<root-.06: continue
        t,tilt=fold[k]; H=Vector((math.cos(ar)*(root-.1),math.sin(ar)*(root-.1),hz))
        M=Matrix.Translation(H)@Matrix.Rotation(math.radians(t),4,'Z')@Matrix.Rotation(-math.radians(tilt),4,'Y')@Matrix.Rotation(-ar,4,'Z')@Matrix.Translation(-H)
        v.co=M@v.co; moved+=1
    me.update()
    co=[v.co for v in me.vertices]
    print("FOLD",n,moved,len(co),[round(min(c[i] for c in co),1) for i in range(3)],[round(max(c[i] for c in co),1) for i in range(3)])
for o in bpy.data.objects: o.select_set(o in keep)
bpy.ops.export_scene.fbx(filepath=base+r"\TLN_RotorsParked.fbx", use_selection=True, object_types={'MESH'}, apply_scale_options='FBX_SCALE_UNITS', axis_forward='-Z', axis_up='Y', mesh_smooth_type='FACE', use_mesh_modifiers=True, add_leaf_bones=False, bake_anim=False)
print("OBJ",[o.name for o in keep])
