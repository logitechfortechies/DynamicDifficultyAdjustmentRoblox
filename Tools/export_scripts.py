"""Export every script in a binary Roblox place (.rbxl) to a folder of .lua files.

Usage:  python Tools/export_scripts.py "Shimokawa Ward.rbxl" src/ward

Layout (Rojo-style, so the tree reads like the Explorer):
  <out>/<Service>/<Folder>/.../<Name>.server.lua   Script
  <out>/<Service>/<Folder>/.../<Name>.client.lua   LocalScript
  <out>/<Service>/<Folder>/.../<Name>.lua          ModuleScript
  a script with scripts under it becomes <Name>/init.<kind>.lua with its children beside it.
The output folder is wiped first, so deleted scripts disappear from the repo too.
Needs Python 3.14+ (compression.zstd); LZ4 is decoded here.
"""
import json, os, re, shutil, struct, sys
from compression import zstd

SCRIPT_EXT = {"Script": ".server.lua", "LocalScript": ".client.lua", "ModuleScript": ".lua"}


def lz4_block(src):
    dst = bytearray(); i = 0; n = len(src)
    while i < n:
        token = src[i]; i += 1
        lit = token >> 4
        if lit == 15:
            while True:
                b = src[i]; i += 1; lit += b
                if b != 255: break
        dst += src[i:i + lit]; i += lit
        if i >= n: break
        off = src[i] | (src[i + 1] << 8); i += 2
        ml = token & 15
        if ml == 15:
            while True:
                b = src[i]; i += 1; ml += b
                if b != 255: break
        ml += 4
        start = len(dst) - off
        if off >= ml:
            dst += dst[start:start + ml]
        else:
            for k in range(ml): dst.append(dst[start + k])
    return bytes(dst)


def chunks(data):
    assert data[:8] == b"<roblox!", "not a binary place file"
    i = 32
    while i < len(data):
        name = data[i:i + 4]
        clen, ulen, _ = struct.unpack("<III", data[i + 4:i + 16]); i += 16
        if clen == 0:
            body = data[i:i + ulen]; i += ulen
        else:
            raw = data[i:i + clen]; i += clen
            body = zstd.decompress(raw) if raw[:4] == b"\x28\xb5\x2f\xfd" else lz4_block(raw)
        yield name, body
        if name == b"END\x00": break


class Reader:
    def __init__(self, b): self.b, self.i = b, 0
    def u8(self): v = self.b[self.i]; self.i += 1; return v
    def u32(self): v = struct.unpack_from("<I", self.b, self.i)[0]; self.i += 4; return v
    def string(self): n = self.u32(); s = self.b[self.i:self.i + n]; self.i += n; return s
    def refs(self, n):
        raw = self.b[self.i:self.i + 4 * n]; self.i += 4 * n
        out, acc = [], 0
        for k in range(n):
            x = (raw[k] << 24) | (raw[n + k] << 16) | (raw[2 * n + k] << 8) | raw[3 * n + k]
            x = (x >> 1) ^ -(x & 1)  # zigzag
            acc += x
            out.append(acc)
        return out


def parse(path):
    data = open(path, "rb").read()
    classes, inst = {}, {}  # classId -> (name, [refs]); ref -> {class, name, source, parent}
    for name, body in chunks(data):
        r = Reader(body)
        if name == b"INST":
            cid = r.u32(); cname = r.string().decode("utf-8", "replace"); r.u8(); n = r.u32()
            refs = r.refs(n)
            classes[cid] = (cname, refs)
            for ref in refs: inst[ref] = {"class": cname, "name": "", "source": None, "parent": -1}
        elif name == b"PROP":
            cid = r.u32(); prop = r.string().decode("utf-8", "replace"); t = r.u8()
            if prop in ("Name", "Source") and t in (0x01, 0x1D) and cid in classes:
                for ref in classes[cid][1]:
                    v = r.string().decode("utf-8", "replace")
                    inst[ref]["name" if prop == "Name" else "source"] = v
        elif name == b"PRNT":
            r.u8(); n = r.u32()
            kids, parents = r.refs(n), r.refs(n)
            for k, p in zip(kids, parents):
                if k in inst: inst[k]["parent"] = p
    return inst


BAD = re.compile(r'[<>:"/\\|?*\x00-\x1f]')
RESERVED = {"CON", "PRN", "AUX", "NUL", *(f"COM{i}" for i in range(1, 10)), *(f"LPT{i}" for i in range(1, 10))}


def safe(name):
    s = BAD.sub("_", name).rstrip(". ") or "_"
    return s + "_" if s.upper() in RESERVED else s


def export(place, out):
    inst = parse(place)
    children = {}
    for ref, d in inst.items(): children.setdefault(d["parent"], []).append(ref)
    has_script_below = {}

    def below(ref):
        if ref in has_script_below: return has_script_below[ref]
        v = any(inst[c]["class"] in SCRIPT_EXT or below(c) for c in children.get(ref, []))
        has_script_below[ref] = v
        return v

    if os.path.isdir(out): shutil.rmtree(out)
    count = {"Script": 0, "LocalScript": 0, "ModuleScript": 0}
    manifest = []

    def walk(ref, folder):
        used = {}
        for c in sorted(children.get(ref, []), key=lambda x: (inst[x]["name"].lower(), x)):
            d = inst[c]
            if d["class"] not in SCRIPT_EXT and not below(c): continue
            base = safe(d["name"])
            used[base.lower()] = used.get(base.lower(), 0) + 1
            if used[base.lower()] > 1: base = f"{base}~{used[base.lower()]}"
            if d["class"] in SCRIPT_EXT:
                ext = SCRIPT_EXT[d["class"]]
                if below(c):
                    sub = os.path.join(folder, base); os.makedirs(sub, exist_ok=True)
                    file = os.path.join(sub, "init" + ext)
                    walk(c, sub)
                else:
                    os.makedirs(folder, exist_ok=True)
                    file = os.path.join(folder, base + ext)
                with open(file, "w", encoding="utf-8", newline="\n") as f: f.write(d["source"] or "")
                count[d["class"]] += 1
                manifest.append({"path": os.path.relpath(file, out).replace("\\", "/"), "class": d["class"], "bytes": len((d["source"] or "").encode())})
            else:
                walk(c, os.path.join(folder, base))

    walk(-1, out)
    os.makedirs(out, exist_ok=True)
    with open(os.path.join(out, "_manifest.json"), "w", encoding="utf-8", newline="\n") as f:
        json.dump({"place": os.path.basename(place), "counts": count, "scripts": sorted(manifest, key=lambda m: m["path"])}, f, indent=1)
    print(f"{place}: {count} -> {out}")


if __name__ == "__main__":
    export(sys.argv[1], sys.argv[2])
