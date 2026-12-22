# to_rbxm.py out.rbxm a.lua b.lua ... : packs lua files as ModuleScripts (named after the file) in a Folder "Pack" (binary model file)
import sys, os, struct


def s(x):
    b = x if isinstance(x, bytes) else x.encode("utf-8")
    return struct.pack("<I", len(b)) + b


def refs(a):
    out, prev = [], 0
    for v in a:
        d = v - prev; prev = v
        out.append(((d << 1) ^ (d >> 31)) & 0xffffffff)
    bs = [struct.pack(">I", v) for v in out]
    return b"".join(bytes(b[i] for b in bs) for i in range(4))


def chunk(name, data): return name + struct.pack("<III", 0, len(data), 0) + data


def write(out, files):
    n = len(files)
    b = b"<roblox!\x89\xff\x0d\x0a\x1a\x0a" + struct.pack("<Hii", 0, 2, n + 1) + b"\0" * 8
    b += chunk(b"INST", struct.pack("<i", 0) + s("Folder") + b"\0" + struct.pack("<i", 1) + refs([0]))
    b += chunk(b"INST", struct.pack("<i", 1) + s("ModuleScript") + b"\0" + struct.pack("<i", n) + refs(list(range(1, n + 1))))
    b += chunk(b"PROP", struct.pack("<i", 0) + s("Name") + b"\x01" + s("Pack"))
    b += chunk(b"PROP", struct.pack("<i", 1) + s("Name") + b"\x01" + b"".join(s(os.path.splitext(os.path.basename(p))[0]) for p in files))
    b += chunk(b"PROP", struct.pack("<i", 1) + s("Source") + b"\x01" + b"".join(s(open(p, "rb").read()) for p in files))
    b += chunk(b"PRNT", b"\0" + struct.pack("<i", n + 1) + refs(list(range(0, n + 1))) + refs([-1] + [0] * n))
    b += chunk(b"END\0", b"</roblox>")
    open(out, "wb").write(b)
    print("ok", len(b))


write(sys.argv[1], sys.argv[2:])
