import bpy, sys
# usage: blender -b file.blend -P dump_text.py -- <textname> <pattern>
argv = sys.argv[sys.argv.index("--") + 1:]
name = argv[0]
pat = argv[1] if len(argv) > 1 else None
t = bpy.data.texts.get(name)
print("=====TEXTS=====", [x.name for x in bpy.data.texts])
if t:
    lines = t.as_string().split("\n")
    out = []
    for i, l in enumerate(lines):
        if pat is None or pat in l:
            lo = max(0, i - 2) if pat else i
            hi = min(len(lines), i + 25) if pat else i + 1
            for j in range(lo, hi):
                out.append("%4d %s" % (j + 1, lines[j]))
            out.append("----")
    print("=====BEGIN=====")
    print("\n".join(out[:400]))
    print("=====END=====")
