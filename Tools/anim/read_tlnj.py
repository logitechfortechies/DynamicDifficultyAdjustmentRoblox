# read_tlnj.py - reassemble a TLNJ clip-data dump that Studio printed to its Output (Dec 15 2026)
#   python read_tlnj.py <run> <out.json>
# Studio can't write files and cuts log lines at ~1 KB, so the exporter prints the JSON in
# 700-char chunks ("TLNJ|<run>|<i>|<data>") and this script pulls them back out of the newest
# Studio logs in %LOCALAPPDATA%\Roblox\logs.
import os, sys, glob, json

run, out = sys.argv[1], sys.argv[2]
logdir = os.path.join(os.environ["LOCALAPPDATA"], "Roblox", "logs")
files = sorted(glob.glob(os.path.join(logdir, "*.log")), key=os.path.getmtime, reverse=True)[:12]
tag = "TLNJ|%s|" % run
for fn in files:
    with open(fn, encoding="utf-8", errors="replace") as fh:
        text = fh.read()
    if tag + "BEGIN" not in text:
        continue
    chunks, total, size = {}, None, None
    for line in text.splitlines():
        i = line.find(tag)
        if i < 0:
            continue
        rest = line[i + len(tag):]
        if rest.startswith("BEGIN"):
            _, n, sz = rest.split("|")[:3]
            total, size = int(n), int(sz)
        elif rest.startswith("END"):
            pass
        else:
            idx, data = rest.split("|", 1)
            chunks[int(idx)] = data
    missing = [i for i in range(1, total + 1) if i not in chunks]
    if missing:
        print("MISSING", len(missing), missing[:10]); sys.exit(1)
    blob = "".join(chunks[i] for i in range(1, total + 1))
    if len(blob) != size:
        print("SIZE MISMATCH", len(blob), size); sys.exit(1)
    data = json.loads(blob)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(data, fh)
    print("OK", fn, len(data), "clips", size, "bytes")
    sys.exit(0)
print("NOT FOUND in", len(files), "logs"); sys.exit(1)
