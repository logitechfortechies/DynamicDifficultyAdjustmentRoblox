"""Pack all 7 src/highway/ Luau scripts as StringValues in a binary .rbxm for guaranteed Open Cloud upload."""
import os
import struct

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian\src\highway"
OUT  = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\TDH_HighwayScripts.rbxm"

SCRIPTS = [
    ("ModuleScript:HighwayConfig",          r"ReplicatedStorage\HorrorGame\Modules\HighwayConfig.lua"),
    ("Script:HighwayChunkStreamer",         r"ServerScriptService\HighwayChunkStreamer.server.lua"),
    ("Script:ConvoyVehicleService",         r"ServerScriptService\ConvoyVehicleService.server.lua"),
    ("Script:WaystationService",            r"ServerScriptService\WaystationService.server.lua"),
    ("Script:HighwayDirector",              r"ServerScriptService\HighwayDirector.server.lua"),
    ("LocalScript:HighwayAudioController",  r"StarterPlayer\StarterPlayerScripts\HighwayAudioController.client.lua"),
    ("LocalScript:HighwayHud",              r"StarterPlayer\StarterPlayerScripts\HighwayHud.client.lua"),
]


def interleave_u32(vals):
    n = len(vals)
    b0 = bytearray(n); b1 = bytearray(n); b2 = bytearray(n); b3 = bytearray(n)
    for i, u in enumerate(vals):
        b0[i] = (u >> 24) & 0xFF
        b1[i] = (u >> 16) & 0xFF
        b2[i] = (u >> 8)  & 0xFF
        b3[i] = u & 0xFF
    return bytes(b0 + b1 + b2 + b3)


def encode_refs(refs):
    zz, prev = [], 0
    for r in refs:
        d = r - prev; prev = r
        zz.append(((d << 1) ^ (d >> 31)) & 0xFFFFFFFF)
    return interleave_u32(zz)


def encode_strings(vals):
    parts = []
    for s in vals:
        b = s.encode("utf-8")
        parts.append(struct.pack("<I", len(b)) + b)
    return b"".join(parts)


def make_chunk(name4: bytes, payload: bytes) -> bytes:
    return name4 + struct.pack("<III", 0, len(payload), 0) + payload


def encode_inst(cid: int, cname: str, refs) -> bytes:
    nb = cname.encode("utf-8")
    return make_chunk(b"INST", struct.pack("<II", cid, len(nb)) + nb + struct.pack("<BI", 0, len(refs)) + encode_refs(refs))


def encode_prop(cid: int, pname: str, dtype: int, body: bytes) -> bytes:
    nb = pname.encode("utf-8")
    return make_chunk(b"PROP", struct.pack("<II", cid, len(nb)) + nb + struct.pack("<B", dtype) + body)


def main():
    sv_refs, sv_names, sv_vals = [], [], []
    parents = [(0, -1)]
    for i, (tag, rel) in enumerate(SCRIPTS, start=1):
        sv_refs.append(i)
        sv_names.append(tag)
        sv_vals.append(open(os.path.join(ROOT, rel), "r", encoding="utf-8").read())
        parents.append((i, 0))

    out = bytearray()
    out += b"<roblox!\x89\xff\r\n\x1a\n"
    out += struct.pack("<HIIII", 0, 2, 1 + len(SCRIPTS), 0, 0)
    out += encode_inst(0, "Folder", [0])
    out += encode_inst(1, "StringValue", sv_refs)
    out += encode_prop(0, "Name", 0x01, encode_strings(["TDH_HighwayScripts"]))
    out += encode_prop(1, "Name", 0x01, encode_strings(sv_names))
    out += encode_prop(1, "Value", 0x01, encode_strings(sv_vals))
    prnt = struct.pack("<BI", 0, len(parents)) + encode_refs([c for c, _ in parents]) + encode_refs([p for _, p in parents])
    out += make_chunk(b"PRNT", prnt)
    out += make_chunk(b"END\x00", b"</roblox>")

    with open(OUT, "wb") as f:
        f.write(out)
    print(f"PACKED {len(SCRIPTS)} StringValues -> {OUT} ({len(out)} bytes)")


if __name__ == "__main__":
    main()
