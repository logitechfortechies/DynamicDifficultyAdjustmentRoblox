import bpy, os
d = r'C:\Users\ACER\Documents\TheLastNoobian\Tools\blend_texts'
os.makedirs(d, exist_ok=True)
for t in bpy.data.texts:
    open(os.path.join(d, t.name + '.py'), 'w', encoding='utf-8').write(t.as_string())
    print('TEXT', t.name, len(t.as_string()))
print('OBJECTS', len(bpy.data.objects))
print('COLLECTIONS', [c.name for c in bpy.data.collections])
print('IMAGES', [(i.name, i.size[0]) for i in bpy.data.images][:40])
