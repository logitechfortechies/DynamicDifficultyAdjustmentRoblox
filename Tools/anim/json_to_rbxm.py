"""
json_to_rbxm.py — Pure-Python spec-compliant Roblox binary (.rbxm) KeyframeSequence encoder
Converts all 103 R15 animations from Assets/Animations/src/r15_catalog.json into valid
binary .rbxm files under Assets/Shop/R15_Anims/ for direct Open Cloud Animation upload.

Run:
  python Tools\\anim\\json_to_rbxm.py
"""

import json
import os
import re
import struct
import time

SRC_JSON = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Animations\src\r15_catalog.json"
OUT_DIR  = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\R15_Anims"
os.makedirs(OUT_DIR, exist_ok=True)

R15_TREE = {
    "HumanoidRootPart": ["LowerTorso"],
    "LowerTorso":       ["UpperTorso", "LeftUpperLeg", "RightUpperLeg"],
    "UpperTorso":       ["Head", "LeftUpperArm", "RightUpperArm"],
    "Head":             [],
    "LeftUpperArm":     ["LeftLowerArm"],
    "LeftLowerArm":     ["LeftHand"],
    "LeftHand":         [],
    "RightUpperArm":    ["RightLowerArm"],
    "RightLowerArm":    ["RightHand"],
    "RightHand":        [],
    "LeftUpperLeg":     ["LeftLowerLeg"],
    "LeftLowerLeg":     ["LeftFoot"],
    "LeftFoot":         [],
    "RightUpperLeg":    ["RightLowerLeg"],
    "RightLowerLeg":    ["RightFoot"],
    "RightFoot":        [],
}

PRIORITY_ENUM = {
    "Idle": 0, "Movement": 1, "Action": 2,
    "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000,
}
EASING_STYLE_ENUM = {
    "Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5,
}
EASING_DIR_ENUM = {
    "In": 0, "Out": 1, "InOut": 2,
}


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
    """Delta-encoded + zigzag + big-endian interleaved int32 array."""
    zz = []
    prev = 0
    for r in refs:
        d = r - prev
        prev = r
        u = ((d << 1) ^ (d >> 31)) & 0xFFFFFFFF
        zz.append(u)
    return interleave_u32(zz)


def encode_floats(vals):
    """Roblox rotated-sign-bit (rotl 1) big-endian interleaved float32 array."""
    rot = []
    for f in vals:
        u = struct.unpack("<I", struct.pack("<f", float(f)))[0]
        rot.append(((u << 1) | (u >> 31)) & 0xFFFFFFFF)
    return interleave_u32(rot)


def encode_strings(vals):
    parts = []
    for s in vals:
        b = s.encode("utf-8")
        parts.append(struct.pack("<I", len(b)) + b)
    return b"".join(parts)


def encode_cframes(cframes):
    """Roblox CFrame prop: per-item (orient_id=0 + 9 <f floats), then interleaved X, Y, Z."""
    rot_parts = []
    xs, ys, zs = [], [], []
    for c in cframes:
        # c = [x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22]
        xs.append(c[0]); ys.append(c[1]); zs.append(c[2])
        rot_parts.append(struct.pack("<B9f", 0, c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11]))
    return b"".join(rot_parts) + encode_floats(xs) + encode_floats(ys) + encode_floats(zs)


def make_chunk(name4: bytes, payload: bytes) -> bytes:
    # clen=0 means uncompressed payload of length ulen!
    return name4 + struct.pack("<III", 0, len(payload), 0) + payload


def encode_prop(type_id: int, prop_name: str, data_type: int, body: bytes) -> bytes:
    nb = prop_name.encode("utf-8")
    payload = struct.pack("<II", type_id, len(nb)) + nb + struct.pack("<B", data_type) + body
    return make_chunk(b"PROP", payload)


def encode_inst(type_id: int, class_name: str, refs) -> bytes:
    nb = class_name.encode("utf-8")
    payload = struct.pack("<II", type_id, len(nb)) + nb + struct.pack("<BI", 0, len(refs)) + encode_refs(refs)
    return make_chunk(b"INST", payload)


def needed_pose_nodes(active_set):
    """Include every active R15 pose PLUS its ancestors up to HumanoidRootPart (w=0 for unkeyed ancestors)."""
    needed = set()
    def visit(node):
        hit = node in active_set
        for ch in R15_TREE[node]:
            if visit(ch):
                hit = True
        if hit:
            needed.add(node)
        return hit
    visit("HumanoidRootPart")
    return needed


def build_rbxm_bytes(clip: dict) -> bytes:
    ident_c = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]

    # Collect instances across 4 types:
    # 0 = KeyframeSequence, 1 = Keyframe, 2 = Pose, 3 = KeyframeMarker (optional)
    next_ref = 0
    def alloc():
        nonlocal next_ref
        r = next_ref
        next_ref += 1
        return r

    kfs_ref = alloc()
    parent_pairs = [(kfs_ref, -1)]

    kf_refs, kf_names, kf_times = [], [], []
    pose_refs, pose_names, pose_cfs, pose_wts, pose_es, pose_ed = [], [], [], [], [], []
    mk_refs, mk_names, mk_vals = [], [], []

    for kf in clip["keys"]:
        kref = alloc()
        kf_refs.append(kref)
        kf_names.append("Keyframe")
        kf_times.append(float(kf["t"]))
        parent_pairs.append((kref, kfs_ref))

        p_map = kf["p"]
        active = {p for p, pd in p_map.items() if pd.get("w", 1.0) > 0}
        nodes = needed_pose_nodes(active)

        def emit_pose(node_name, parent_ref):
            if node_name not in nodes:
                return
            pref = alloc()
            pose_refs.append(pref)
            pose_names.append(node_name)
            pd = p_map.get(node_name)
            if pd and pd.get("w", 1.0) > 0:
                pose_cfs.append(pd["c"])
                pose_wts.append(float(pd.get("w", 1.0)))
                pose_es.append(EASING_STYLE_ENUM.get(pd.get("es", "Linear"), 0))
                pose_ed.append(EASING_DIR_ENUM.get(pd.get("ed", "In"), 0))
            else:
                pose_cfs.append(ident_c)
                pose_wts.append(0.0)
                pose_es.append(0)
                pose_ed.append(0)
            parent_pairs.append((pref, parent_ref))
            for ch in R15_TREE[node_name]:
                emit_pose(ch, pref)

        emit_pose("HumanoidRootPart", kref)

        for mk in kf.get("m", []):
            mref = alloc()
            mk_refs.append(mref)
            mk_names.append(str(mk.get("name", "Marker")))
            mk_vals.append(str(mk.get("value", "")))
            parent_pairs.append((mref, kref))

    has_markers = len(mk_refs) > 0
    num_types = 4 if has_markers else 3
    num_insts = next_ref

    out = bytearray()
    # 32-byte Roblox binary header
    out += b"<roblox!\x89\xff\r\n\x1a\n"
    out += struct.pack("<HIIII", 0, num_types, num_insts, 0, 0)

    # INST chunks
    out += encode_inst(0, "KeyframeSequence", [kfs_ref])
    out += encode_inst(1, "Keyframe", kf_refs)
    out += encode_inst(2, "Pose", pose_refs)
    if has_markers:
        out += encode_inst(3, "KeyframeMarker", mk_refs)

    # PROP chunks: KeyframeSequence (type 0)
    out += encode_prop(0, "Loop", 0x02, bytes([1 if clip.get("loop", True) else 0]))
    out += encode_prop(0, "Name", 0x01, encode_strings([clip["name"]]))
    out += encode_prop(0, "Priority", 0x12, interleave_u32([PRIORITY_ENUM.get(clip.get("priority", "Action"), 2)]))

    # PROP chunks: Keyframe (type 1)
    out += encode_prop(1, "Name", 0x01, encode_strings(kf_names))
    out += encode_prop(1, "Time", 0x04, encode_floats(kf_times))

    # PROP chunks: Pose (type 2)
    out += encode_prop(2, "CFrame", 0x10, encode_cframes(pose_cfs))
    out += encode_prop(2, "EasingDirection", 0x12, interleave_u32(pose_ed))
    out += encode_prop(2, "EasingStyle", 0x12, interleave_u32(pose_es))
    out += encode_prop(2, "Name", 0x01, encode_strings(pose_names))
    out += encode_prop(2, "Weight", 0x04, encode_floats(pose_wts))

    # PROP chunks: KeyframeMarker (type 3)
    if has_markers:
        out += encode_prop(3, "Name", 0x01, encode_strings(mk_names))
        out += encode_prop(3, "Value", 0x01, encode_strings(mk_vals))

    # PRNT chunk (children before parents? standard order is sorted by insertion/child)
    child_refs  = [c for c, _ in parent_pairs]
    parent_refs = [p for _, p in parent_pairs]
    prnt_payload = struct.pack("<BI", 0, len(parent_pairs)) + encode_refs(child_refs) + encode_refs(parent_refs)
    out += make_chunk(b"PRNT", prnt_payload)

    # END chunk
    out += make_chunk(b"END\x00", b"</roblox>")
    return bytes(out)


def main():
    t0 = time.time()
    catalog = json.load(open(SRC_JSON, encoding="utf-8"))
    manifest = {}
    total_bytes = 0
    for key in sorted(catalog.keys()):
        clip = catalog[key]
        folder, name = key.split("/", 1)
        safe = re.sub(r'[<>:"/\\|?*]', "_", f"R15_{folder}__{name}") + ".rbxm"
        data = build_rbxm_bytes(clip)
        path = os.path.join(OUT_DIR, safe)
        with open(path, "wb") as fh:
            fh.write(data)
        total_bytes += len(data)
        manifest[key] = {"file": safe, "path": path, "bytes": len(data), "keys": len(clip["keys"]),
                         "loop": clip["loop"], "priority": clip["priority"]}
    with open(os.path.join(OUT_DIR, "manifest.json"), "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
    print(f"Encoded {len(manifest)} R15 .rbxm clips ({total_bytes / 1024:.1f} KB total) in {time.time() - t0:.2f}s -> {OUT_DIR}")


if __name__ == "__main__":
    main()
