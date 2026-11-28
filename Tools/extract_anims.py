"""Rebuild the KeyframeSequence .rbxm files that Studio printed to its log.

Studio can't write files or reach localhost from the Assistant, so the export
script prints each clip as base64 chunks:
    TLNXM|<run>|<idx>|<bytes>|<chunks>|<Folder/Clip>
    TLNX|<run>|<idx>|<chunk>|<data>
    TLNXEND|<run>|<count>
This reads the newest Studio logs, reassembles run <run>, checks every clip's
size, and writes <out>/<Folder>__<Clip>.rbxm plus manifest.json.

    python extract_anims.py <run> <out_dir>
"""
import base64, glob, json, os, re, sys

run, out_dir = sys.argv[1], sys.argv[2]
logs = sorted(glob.glob(os.path.expandvars(r"%LOCALAPPDATA%\Roblox\logs\*.log")), key=os.path.getmtime, reverse=True)[:6]
meta, chunks, end = {}, {}, None
pm = re.compile(r"TLNXM\|" + run + r"\|(\d+)\|(\d+)\|(\d+)\|(.+?)\s*$")
pc = re.compile(r"TLNX\|" + run + r"\|(\d+)\|(\d+)\|([A-Za-z0-9+/=]+)\s*$")
pe = re.compile(r"TLNXEND\|" + run + r"\|(\d+)")
for log in logs:
    with open(log, encoding="utf-8", errors="replace") as f:
        for line in f:
            if "TLNX" not in line:
                continue
            m = pm.search(line)
            if m:
                meta[int(m[1])] = (int(m[2]), int(m[3]), m[4])
                continue
            m = pc.search(line)
            if m:
                chunks[(int(m[1]), int(m[2]))] = m[3]
                continue
            m = pe.search(line)
            if m:
                end = int(m[1])

if end is None:
    print("run %s: end marker not found yet (meta %d, chunks %d)" % (run, len(meta), len(chunks)))
    sys.exit(2)

os.makedirs(out_dir, exist_ok=True)
manifest, errors = {}, []
for idx in range(1, end + 1):
    if idx not in meta:
        errors.append("missing manifest line for clip %d" % idx)
        continue
    size, n, key = meta[idx]
    parts = [chunks.get((idx, c)) for c in range(1, n + 1)]
    if None in parts:
        errors.append("%s: missing %d of %d chunks" % (key, parts.count(None), n))
        continue
    data = base64.b64decode("".join(parts))
    if len(data) != size:
        errors.append("%s: %d bytes, expected %d" % (key, len(data), size))
        continue
    folder, clip = key.split("/", 1)
    fname = re.sub(r'[<>:"/\\|?*]', "_", folder + "__" + clip) + ".rbxm"
    with open(os.path.join(out_dir, fname), "wb") as f:
        f.write(data)
    manifest[key] = fname

with open(os.path.join(out_dir, "manifest.json"), "w", encoding="utf-8") as f:
    json.dump(manifest, f, indent=1)
print("wrote %d of %d clips to %s" % (len(manifest), end, out_dir))
for e in errors:
    print("ERROR", e)
