"""Upload the sanctuary FBX models and texture maps with Roblox Open Cloud (run on Alex's PC).

  python upload_sanctuary.py <sanctuary_dir> [--key-file PATH] [--only NAME ...] [--dry-run]

- FBX  -> assetType "Model"  (InsertService:LoadAsset gives the MeshParts)
- PNG  -> assetType "Decal"  (SanctuaryKit resolves a Decal id to its image when it dresses parts)
- Creator: userId 487656533 (owns the experience, so live servers can load everything).
- Results merge into <sanctuary_dir>/out/asset_ids.json, so re-running only uploads what's new.
  Metal maps that are flat black are skipped (SurfaceAppearance treats a missing map as non-metal).
The API key comes from --key-file, or the ROBLOX_API_KEY environment variable.
"""
import json, os, sys, time, mimetypes, uuid
import urllib.request

API = "https://apis.roblox.com/assets/v1"
CREATOR = "487656533"


def http(method, url, key, body=None, ctype=None):
    req = urllib.request.Request(url, data=body, method=method)
    req.add_header("x-api-key", key)
    if ctype:
        req.add_header("Content-Type", ctype)
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.loads(r.read().decode())


def multipart(fields, file_field, filename, content, file_type):
    b = uuid.uuid4().hex
    parts = []
    for k, v in fields.items():
        parts.append(f"--{b}\r\nContent-Disposition: form-data; name=\"{k}\"\r\n\r\n{v}\r\n".encode())
    parts.append(f"--{b}\r\nContent-Disposition: form-data; name=\"{file_field}\"; filename=\"{filename}\"\r\nContent-Type: {file_type}\r\n\r\n".encode())
    parts.append(content)
    parts.append(f"\r\n--{b}--\r\n".encode())
    return b"".join(parts), f"multipart/form-data; boundary={b}"


def upload(path, asset_type, name, key):
    ftype = "model/fbx" if path.lower().endswith(".fbx") else "image/png"
    req = {"assetType": asset_type, "displayName": name[:50], "description": "The Last Noobian - Sanctuary",
           "creationContext": {"creator": {"userId": CREATOR}}}
    body, ctype = multipart({"request": json.dumps(req)}, "fileContent", os.path.basename(path), open(path, "rb").read(), ftype)
    op = http("POST", f"{API}/assets", key, body, ctype)
    opid = op.get("operationId") or op["path"].split("/")[-1]
    for _ in range(90):
        time.sleep(2)
        st = http("GET", f"{API}/operations/{opid}", key)
        if st.get("done"):
            if "error" in st:
                raise RuntimeError(f"{name}: {st['error']}")
            return int(st["response"]["assetId"])
    raise RuntimeError(f"{name}: upload did not finish")


def is_flat_black(png):
    try:
        from PIL import Image
        im = Image.open(png).convert("L")
        return im.getextrema()[1] < 3
    except Exception:
        return False


def main():
    root = sys.argv[1]
    args = sys.argv[2:]
    key = os.environ.get("ROBLOX_API_KEY", "")
    only = set()
    dry = "--dry-run" in args
    i = 0
    while i < len(args):
        if args[i] == "--key-file":
            key = open(args[i + 1]).read().strip(); i += 1
        elif args[i] == "--only":
            only.add(args[i + 1]); i += 1
        i += 1
    if not key and not dry:
        sys.exit("no API key: pass --key-file or set ROBLOX_API_KEY")
    ids_path = os.path.join(root, "out", "asset_ids.json")
    ids = json.load(open(ids_path)) if os.path.exists(ids_path) else {"models": {}, "textures": {}}
    jobs = []
    fbx = os.path.join(root, "out", "fbx")
    for f in sorted(os.listdir(fbx)):
        if f.endswith(".fbx"):
            n = f[:-4]
            if (not only or n in only) and n not in ids["models"]:
                jobs.append(("models", n, os.path.join(fbx, f), "Model", "TLN Sanctuary " + n))
    for d in ("tex", "tex_assets"):
        p = os.path.join(root, "out", d)
        for f in sorted(os.listdir(p)):
            if f.endswith(".png"):
                n = f[:-4]
                full = os.path.join(p, f)
                if n.endswith("_metal") and is_flat_black(full):
                    continue
                if (not only or any(n.startswith(o) for o in only)) and n not in ids["textures"]:
                    jobs.append(("textures", n, full, "Decal", "TLN " + n))
    print(f"{len(jobs)} uploads")
    for kind, n, path, atype, disp in jobs:
        if dry:
            print("would upload", kind, n)
            continue
        for attempt in range(3):
            try:
                ids[kind][n] = upload(path, atype, disp, key)
                print(kind, n, ids[kind][n])
                break
            except Exception as e:
                print("retry", n, e)
                time.sleep(5 * (attempt + 1))
        json.dump(ids, open(ids_path, "w"), indent=1)
        time.sleep(0.6)
    print("done:", ids_path)


if __name__ == "__main__":
    main()
