# sheet_partial.py partial.json outdir prefix tag1 tag2 ... -> contact sheets for just those tags (4 per sheet)
import json, os, sys, io
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util
spec = importlib.util.spec_from_file_location("cat3", os.path.join(os.path.dirname(os.path.abspath(__file__)), "catalog3.py"))
C = importlib.util.module_from_spec(spec)
spec.loader.exec_module(C)
from PIL import Image, ImageDraw

pfile, outdir, prefix, tags = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
res = json.load(open(pfile, encoding="utf-8-sig"))
if not tags:
    tags = list(res.keys())
tags = [t for t in tags if t in res]
ids = sorted({it["id"] for t in tags for it in res[t]})
turl = C.thumbs(ids)
imgs = {}
for aid in ids:
    u = turl.get(aid)
    if u:
        try:
            imgs[aid] = Image.open(io.BytesIO(C.get(u))).convert("RGBA")
        except Exception:
            pass
f_lab, f_hdr = C.font(11), C.font(15)
cols, cw, ch = 6, 170, 180
for s in range(0, len(tags), 4):
    group = tags[s:s + 4]
    rows_per = [max(1, (len(res[t]) + cols - 1) // cols) for t in group]
    H = sum(22 + r * ch for r in rows_per)
    sheet = Image.new("RGB", (cols * cw, H), (30, 30, 34))
    dr = ImageDraw.Draw(sheet)
    y = 0
    for t, nr in zip(group, rows_per):
        dr.text((6, y + 3), t, fill=(255, 220, 120), font=f_hdr)
        y += 22
        for i, it in enumerate(res[t]):
            cx, cy = (i % cols) * cw, y + (i // cols) * ch
            dr.rectangle([cx + 2, cy + 2, cx + cw - 3, cy + ch - 3], fill=(58, 58, 64))
            im = imgs.get(it["id"])
            if im:
                bg = Image.new("RGBA", im.size, (200, 200, 204, 255))
                bg.alpha_composite(im)
                sheet.paste(bg.convert("RGB"), (cx + 10, cy + 4))
            dr.text((cx + 6, cy + 158), f"{i + 1}. {it['id']}", fill=(255, 255, 255), font=f_lab)
        y += nr * ch
    p = os.path.join(outdir, f"{prefix}_{s // 4:02d}.png")
    sheet.save(p)
    print("SHEET", p, flush=True)
