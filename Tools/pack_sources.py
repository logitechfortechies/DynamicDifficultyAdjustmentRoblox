# pack_sources.py - pack Luau files as StringValues in one binary .rbxm (Open Cloud takes rbxm, not rbxmx), to be
# uploaded and read back with InsertService in any of our places: same bytes everywhere.
#   python pack_sources.py out.rbxm file1.lua file2.lua ...
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import struct
from pack_highway_scripts import encode_inst, encode_prop, encode_refs, encode_strings, make_chunk
out, files = sys.argv[1], sys.argv[2:]
names, vals, refs, parents = [], [], [], [(0, -1)]
for i, f in enumerate(files, start=1):
    s = open(f, encoding="utf-8-sig").read().replace("\r\n", "\n")
    n = os.path.splitext(os.path.basename(f))[0]
    names.append(n); vals.append(s); refs.append(i); parents.append((i, 0))
    a, b = 1, 0
    for c in s.encode("utf-8"):
        a = (a + c) % 65521
        b = (b + a) % 65521
    print(n, len(s.encode("utf-8")), "%08x" % (b * 65536 + a))
o = bytearray(b"<roblox!\x89\xff\r\n\x1a\n")
o += struct.pack("<HIIII", 0, 2, 1 + len(files), 0, 0)
o += encode_inst(0, "Folder", [0]) + encode_inst(1, "StringValue", refs)
o += encode_prop(0, "Name", 0x01, encode_strings(["TLN_Sources"]))
o += encode_prop(1, "Name", 0x01, encode_strings(names)) + encode_prop(1, "Value", 0x01, encode_strings(vals))
o += make_chunk(b"PRNT", struct.pack("<BI", 0, len(parents)) + encode_refs([c for c, _ in parents]) + encode_refs([p for _, p in parents]))
o += make_chunk(b"END\x00", b"</roblox>")
open(out, "wb").write(o)
print("PACKED", len(o))
