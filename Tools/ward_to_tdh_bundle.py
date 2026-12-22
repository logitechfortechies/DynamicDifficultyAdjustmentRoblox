"""Convert Shimokawa Ward.rbxl into a lossless .rbxm Model bundle for InsertService:LoadAsset.

Preserves EVERY non-service INST/PROP/SSTR/META/PRNT payload 100% byte-for-byte while
merging all services & non-creatable singleton classes into a single Actor INST chunk
named SVC_<ServiceName> (or __DROP_<ClassName>).
"""
import os
import struct
from compression import zstd
from Tools.export_scripts import chunks, Reader

SRC_RBXL = r"C:\Users\ACER\Documents\TheLastNoobian\Shimokawa Ward.rbxl"
OUT_RBXM = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\TDH_WardBundle.rbxm"

KEEP_SERVICES = {
    "ReplicatedStorage",
    "ServerStorage",
    "ServerScriptService",
    "StarterPlayer",
    "StarterPlayerScripts",
    "StarterCharacterScripts",
    "StarterGui",
    "Lighting",
    "SoundService",
    "Teams",
    "MaterialService",
    "ReplicatedFirst",
    "StarterPack",
    "TextChatService",
}

FORCE_REPLACE_NON_CREATABLE = {
    "StarterPlayerScripts",
    "StarterCharacterScripts",
    "Terrain",
    "TerrainDetail",
    "Camera",
    "Clouds",
    "AvatarRules",
    "AvatarAbilityRules",
    "AvatarAccessoryRules",
    "AvatarAnimationRules",
    "AvatarBodyRules",
    "AvatarClothingRules",
    "AvatarCollisionRules",
    "BubbleChatConfiguration",
    "ChannelTabsConfiguration",
    "ChatInputBarConfiguration",
    "ChatWindowConfiguration",
    "Instance",
    "PackageLink",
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
    zz = []
    prev = 0
    for r in refs:
        d = r - prev
        prev = r
        u = ((d << 1) ^ (d >> 31)) & 0xFFFFFFFF
        zz.append(u)
    return interleave_u32(zz)


def encode_strings(vals):
    parts = []
    for s in vals:
        b = s.encode("utf-8")
        parts.append(struct.pack("<I", len(b)) + b)
    return b"".join(parts)


def pack_chunk(name4: bytes, body: bytes, compress: bool = True) -> bytes:
    if compress and len(body) > 128 and name4 != b"END\x00":
        c = zstd.compress(body)
        if len(c) < len(body):
            return name4 + struct.pack("<III", len(c), len(body), 0) + c
    return name4 + struct.pack("<III", 0, len(body), 0) + body


def main():
    data = open(SRC_RBXL, "rb").read()
    assert data[:14] == b"<roblox!\x89\xff\r\n\x1a\n"
    version, orig_types, orig_insts, res0, res1 = struct.unpack("<HIIII", data[14:32])

    all_chunks = list(chunks(data))

    # Pass 1: inspect INST chunks to decide which cids get merged into our single Actor cid
    replace_cids = set()
    actor_items = []  # list of (ref, label_name)
    cid_map = {}      # old_cid -> new_cid
    next_cid = 0

    for name, body in all_chunks:
        if name == b"INST":
            r = Reader(body)
            cid = r.u32()
            cname = r.string().decode("utf-8", "replace")
            is_svc = r.u8()
            n = r.u32()
            refs = r.refs(n)
            if is_svc == 1 or cname in FORCE_REPLACE_NON_CREATABLE:
                replace_cids.add(cid)
                label = ("SVC_" + cname) if cname in KEEP_SERVICES else ("__DROP_" + cname)
                for ref in refs:
                    actor_items.append((ref, label))
            else:
                cid_map[cid] = next_cid
                next_cid += 1

    actor_cid = next_cid
    num_types = next_cid + 1
    actor_items.sort(key=lambda x: x[0])
    actor_refs = [x[0] for x in actor_items]
    actor_names = [x[1] for x in actor_items]

    # Build the single Actor INST chunk and its single Name PROP chunk
    aname_b = b"Actor"
    actor_inst_body = (
        struct.pack("<II", actor_cid, len(aname_b)) + aname_b
        + struct.pack("<BI", 0, len(actor_refs)) + encode_refs(actor_refs)
    )
    pname_b = b"Name"
    actor_prop_body = (
        struct.pack("<II", actor_cid, len(pname_b)) + pname_b
        + struct.pack("<B", 0x01) + encode_strings(actor_names)
    )

    out = bytearray()
    out += b"<roblox!\x89\xff\r\n\x1a\n"
    out += struct.pack("<HIIII", version, num_types, orig_insts, res0, res1)

    emitted_actor_inst = False
    emitted_actor_prop = False

    for name, body in all_chunks:
        if name == b"INST":
            old_cid = struct.unpack_from("<I", body, 0)[0]
            if old_cid in replace_cids:
                continue
            new_body = struct.pack("<I", cid_map[old_cid]) + body[4:]
            out += pack_chunk(name, new_body)
        elif name == b"PROP":
            if not emitted_actor_inst:
                out += pack_chunk(b"INST", actor_inst_body)
                emitted_actor_inst = True
            old_cid = struct.unpack_from("<I", body, 0)[0]
            if old_cid in replace_cids:
                continue
            new_body = struct.pack("<I", cid_map[old_cid]) + body[4:]
            out += pack_chunk(name, new_body)
        elif name == b"PRNT":
            if not emitted_actor_inst:
                out += pack_chunk(b"INST", actor_inst_body)
                emitted_actor_inst = True
            if not emitted_actor_prop:
                out += pack_chunk(b"PROP", actor_prop_body)
                emitted_actor_prop = True
            out += pack_chunk(name, body)
        elif name == b"END\x00":
            out += pack_chunk(name, body, compress=False)
        else:
            # META, SSTR, SIGN, etc. — keep verbatim!
            out += pack_chunk(name, body)

    os.makedirs(os.path.dirname(OUT_RBXM), exist_ok=True)
    with open(OUT_RBXM, "wb") as f:
        f.write(out)
    mb = len(out) / (1024 * 1024)
    print(f"BUILT {OUT_RBXM}: {mb:.2f} MB | types={num_types} (replaced {len(replace_cids)} -> 1 Actor with {len(actor_refs)} refs)")


if __name__ == "__main__":
    main()
