"""Convert the 10 new Keeper reaction .rbxmx clips (R15 + R6) to binary .rbxm for Open Cloud Animation upload."""
import os
import struct
import xml.etree.ElementTree as ET

PR_DIR = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\PR_Anims"
CLIPS = [
    "Keeper_Suspicious",
    "Keeper_Shock",
    "Keeper_SmugLaugh",
    "Keeper_GavelSlam",
    "Keeper_Nervous",
]

PRIORITY_ENUM = {
    "Idle": 0, "Movement": 1, "Action": 2,
    "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000,
    "0": 0, "1": 1, "2": 2, "3": 3, "4": 4, "5": 5, "1000": 1000,
}


def interleave_u32(vals):
    n = len(vals)
    b0 = bytearray(n); b1 = bytearray(n); b2 = bytearray(n); b3 = bytearray(n)
    for i, u in enumerate(vals):
        b0[i] = (u >> 24) & 0xFF
        b1[i] = (u >> 16) & 0xFF
        b2[i] = (u >> 8) & 0xFF
        b3[i] = u & 0xFF
    return bytes(b0 + b1 + b2 + b3)


def encode_refs(refs):
    zz = []
    prev = 0
    for r in refs:
        d = r - prev
        prev = r
        u = ((d << 1) ^ (d >> 31)) & 0xFFFFFFFF
        zz.append(u)
    return interleave_u32(zz)


def encode_floats(vals):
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
    rot_parts = []
    xs, ys, zs = [], [], []
    for c in cframes:
        xs.append(c[0]); ys.append(c[1]); zs.append(c[2])
        rot_parts.append(struct.pack("<B9f", 0, c[3], c[4], c[5], c[6], c[7], c[8], c[9], c[10], c[11]))
    return b"".join(rot_parts) + encode_floats(xs) + encode_floats(ys) + encode_floats(zs)


def make_chunk(name4: bytes, payload: bytes) -> bytes:
    return name4 + struct.pack("<III", 0, len(payload), 0) + payload


def encode_prop(type_id: int, prop_name: str, data_type: int, body: bytes) -> bytes:
    nb = prop_name.encode("utf-8")
    payload = struct.pack("<II", type_id, len(nb)) + nb + struct.pack("<B", data_type) + body
    return make_chunk(b"PROP", payload)


def encode_inst(type_id: int, class_name: str, refs) -> bytes:
    nb = class_name.encode("utf-8")
    payload = struct.pack("<II", type_id, len(nb)) + nb + struct.pack("<BI", 0, len(refs)) + encode_refs(refs)
    return make_chunk(b"INST", payload)


def parse_props(item_el):
    props = {}
    p_el = item_el.find("Properties")
    if p_el is None:
        return props
    for child in p_el:
        pname = child.attrib.get("name", "")
        tag = child.tag
        if tag == "CoordinateFrame":
            vals = {}
            for c in child:
                vals[c.tag] = float(c.text or "0")
            props[pname] = [
                vals.get("X", 0.0), vals.get("Y", 0.0), vals.get("Z", 0.0),
                vals.get("R00", 1.0), vals.get("R01", 0.0), vals.get("R02", 0.0),
                vals.get("R10", 0.0), vals.get("R11", 1.0), vals.get("R12", 0.0),
                vals.get("R20", 0.0), vals.get("R21", 0.0), vals.get("R22", 1.0),
            ]
        elif tag == "bool":
            props[pname] = (child.text or "").strip().lower() == "true"
        elif tag in ("float", "double"):
            props[pname] = float(child.text or "0")
        elif tag in ("token", "int"):
            props[pname] = (child.text or "0").strip()
        else:
            props[pname] = child.text or ""
    return props


def convert_rbxmx(src_path: str, dst_path: str):
    tree = ET.parse(src_path)
    root = tree.getroot()
    kfs_el = root.find("Item[@class='KeyframeSequence']")
    assert kfs_el is not None, f"No KeyframeSequence in {src_path}"
    kfs_props = parse_props(kfs_el)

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

    ident_c = [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0]

    def walk_pose(el, parent_ref):
        pref = alloc()
        p = parse_props(el)
        pose_refs.append(pref)
        pose_names.append(str(p.get("Name", "Pose")))
        pose_cfs.append(p.get("CFrame", ident_c))
        pose_wts.append(float(p.get("Weight", 1.0)))
        pose_es.append(int(p.get("EasingStyle", "0")))
        pose_ed.append(int(p.get("EasingDirection", "0")))
        parent_pairs.append((pref, parent_ref))
        for ch in el.findall("Item[@class='Pose']"):
            walk_pose(ch, pref)

    for kf_el in kfs_el.findall("Item[@class='Keyframe']"):
        kref = alloc()
        kp = parse_props(kf_el)
        kf_refs.append(kref)
        kf_names.append(str(kp.get("Name", "Keyframe")))
        kf_times.append(float(kp.get("Time", 0.0)))
        parent_pairs.append((kref, kfs_ref))
        for p_el in kf_el.findall("Item[@class='Pose']"):
            walk_pose(p_el, kref)
        for mk_el in kf_el.findall("Item[@class='KeyframeMarker']"):
            mref = alloc()
            mp = parse_props(mk_el)
            mk_refs.append(mref)
            mk_names.append(str(mp.get("Name", "Marker")))
            mk_vals.append(str(mp.get("Value", "")))
            parent_pairs.append((mref, kref))

    has_markers = len(mk_refs) > 0
    num_types = 4 if has_markers else 3
    num_insts = next_ref

    out = bytearray()
    out += b"<roblox!\x89\xff\r\n\x1a\n"
    out += struct.pack("<HIIII", 0, num_types, num_insts, 0, 0)

    out += encode_inst(0, "KeyframeSequence", [kfs_ref])
    out += encode_inst(1, "Keyframe", kf_refs)
    out += encode_inst(2, "Pose", pose_refs)
    if has_markers:
        out += encode_inst(3, "KeyframeMarker", mk_refs)

    loop_val = 1 if kfs_props.get("Loop", False) else 0
    prio_val = PRIORITY_ENUM.get(str(kfs_props.get("Priority", "2")), 2)
    out += encode_prop(0, "Loop", 0x02, bytes([loop_val]))
    out += encode_prop(0, "Name", 0x01, encode_strings([str(kfs_props.get("Name", "Anim"))]))
    out += encode_prop(0, "Priority", 0x12, interleave_u32([prio_val]))

    out += encode_prop(1, "Name", 0x01, encode_strings(kf_names))
    out += encode_prop(1, "Time", 0x04, encode_floats(kf_times))

    out += encode_prop(2, "CFrame", 0x10, encode_cframes(pose_cfs))
    out += encode_prop(2, "EasingDirection", 0x12, interleave_u32(pose_ed))
    out += encode_prop(2, "EasingStyle", 0x12, interleave_u32(pose_es))
    out += encode_prop(2, "Name", 0x01, encode_strings(pose_names))
    out += encode_prop(2, "Weight", 0x04, encode_floats(pose_wts))

    if has_markers:
        out += encode_prop(3, "Name", 0x01, encode_strings(mk_names))
        out += encode_prop(3, "Value", 0x01, encode_strings(mk_vals))

    child_refs = [c for c, _ in parent_pairs]
    parent_refs = [p for _, p in parent_pairs]
    prnt_payload = struct.pack("<BI", 0, len(parent_pairs)) + encode_refs(child_refs) + encode_refs(parent_refs)
    out += make_chunk(b"PRNT", prnt_payload)
    out += make_chunk(b"END\x00", b"</roblox>")

    with open(dst_path, "wb") as f:
        f.write(out)
    print(f"OK {os.path.basename(dst_path):28s} ({len(out):6d} bytes, {len(kf_refs)} kf, {len(pose_refs)} poses)")


def main():
    for rig in ("R15", "R6"):
        for clip in CLIPS:
            src = os.path.join(PR_DIR, f"{rig}_{clip}.rbxmx")
            dst = os.path.join(PR_DIR, f"{rig}_{clip}.rbxm")
            convert_rbxmx(src, dst)


if __name__ == "__main__":
    main()
