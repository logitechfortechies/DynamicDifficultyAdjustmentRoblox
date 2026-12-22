# catalog.py - search the Roblox avatar catalog and make labelled thumbnail contact sheets.
#   python catalog.py queries.json outdir
# queries.json: [{"tag": "ol_shirt", "kw": "office lady shirt", "cat": 3, "types": [11], "n": 12}, ...]
#   cat: 3 = Clothing, 11 = Accessories, 1 = All. types: asset type ids to keep (empty = keep all).
# Writes outdir/results.json and outdir/sheet_XX.png (4 queries per sheet).
import json, os, sys, time, urllib.request, urllib.parse, urllib.error, io
from PIL import Image, ImageDraw, ImageFont

UA = {"User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64)", "Accept": "application/json"}
TYPE = {8: "Hat", 11: "Shirt", 12: "Pants", 2: "TShirt", 18: "Face", 41: "Hair", 42: "FaceAcc", 43: "Neck",
        44: "Shoulder", 45: "Front", 46: "Back", 47: "Waist", 64: "LC-Tee", 65: "LC-Shirt", 66: "LC-Pants",
        67: "LC-Jacket", 68: "LC-Sweater", 69: "LC-Shorts", 70: "LShoe", 71: "RShoe", 72: "LC-Dress", 19: "Gear"}


def get(url, tries=4):
    last = None
    for i in range(tries):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=25) as r:
                return r.read()
        except Exception as e:
            code = getattr(e, "code", None)
            time.sleep(20.0 * (i + 1) if code == 429 else 2.0 * (i + 1))
            last = e
    raise last


CSRF = {"t": None}


def details(ids):
    out = {}
    for i in range(0, len(ids), 100):
        body = json.dumps({"items": [{"itemType": "Asset", "id": x} for x in ids[i:i + 100]]}).encode()
        for attempt in range(4):
            hd = dict(UA)
            hd["Content-Type"] = "application/json"
            if CSRF["t"]:
                hd["x-csrf-token"] = CSRF["t"]
            req = urllib.request.Request("https://catalog.roblox.com/v1/catalog/items/details", data=body, headers=hd, method="POST")
            try:
                with urllib.request.urlopen(req, timeout=25) as r:
                    for it in json.loads(r.read()).get("data", []):
                        out[it["id"]] = it
                break
            except urllib.error.HTTPError as e:
                if e.code == 403 and e.headers.get("x-csrf-token"):
                    CSRF["t"] = e.headers.get("x-csrf-token")
                    continue
                time.sleep(20.0 * (attempt + 1) if e.code == 429 else 2.0)
        time.sleep(1.5)
    return out


def search(q):
    keep = set(q.get("types") or [])
    ids, cursor, pages = [], "", 0
    while pages < q.get("pages", 2):
        p = {"keyword": q["kw"], "category": q.get("cat", "All"), "limit": 30}
        if q.get("sub"):
            p["subcategory"] = q["sub"]
        if cursor:
            p["cursor"] = cursor
        try:
            d = json.loads(get("https://catalog.roblox.com/v1/search/items?" + urllib.parse.urlencode(p)))
        except Exception as e:
            print("search fail", q["tag"], e)
            break
        ids += [it["id"] for it in d.get("data", []) if it.get("itemType") == "Asset"]
        cursor = d.get("nextPageCursor") or ""
        pages += 1
        time.sleep(3.0)
        if not cursor or len(ids) >= q.get("n", 12) * 3:
            break
    det = details(ids)
    out = []
    for x in ids:
        it = det.get(x)
        if not it or (keep and it.get("assetType") not in keep):
            continue
        out.append({"id": x, "name": it.get("name", ""), "type": it.get("assetType"), "creator": it.get("creatorName", ""),
                    "price": it.get("price"), "fav": it.get("favoriteCount")})
        if len(out) >= q.get("n", 12):
            break
    return out

def thumbs(ids):
    res = {}
    for i in range(0, len(ids), 50):
        chunk = ids[i:i + 50]
        url = ("https://thumbnails.roblox.com/v1/assets?assetIds=" + ",".join(map(str, chunk)) +
               "&returnPolicy=PlaceHolder&size=150x150&format=Png&isCircular=false")
        try:
            d = json.loads(get(url))
            for e in d.get("data", []):
                res[e["targetId"]] = e.get("imageUrl")
        except Exception as e:
            print("thumb fail", e)
        time.sleep(0.4)
    return res


def font(sz):
    for f in ("C:/Windows/Fonts/meiryo.ttc", "C:/Windows/Fonts/msgothic.ttc", "C:/Windows/Fonts/arial.ttf"):
        try:
            return ImageFont.truetype(f, sz)
        except Exception:
            pass
    return ImageFont.load_default()


def main():
    qfile, outdir = sys.argv[1], sys.argv[2]
    os.makedirs(outdir, exist_ok=True)
    queries = json.load(open(qfile, encoding="utf-8"))
    results = {}
    for q in queries:
        results[q["tag"]] = search(q)
        print(q["tag"], len(results[q["tag"]]), flush=True)
        time.sleep(3.5)
    allids = sorted({it["id"] for v in results.values() for it in v})
    turl = thumbs(allids)
    imgs = {}
    for aid in allids:
        u = turl.get(aid)
        if not u:
            continue
        try:
            imgs[aid] = Image.open(io.BytesIO(get(u))).convert("RGBA")
        except Exception:
            pass
    json.dump(results, open(os.path.join(outdir, "results.json"), "w", encoding="utf-8"), indent=1, ensure_ascii=False)
    f_lab, f_hdr = font(11), font(15)
    per_sheet, cols, cw, ch = 4, 6, 170, 196
    tags = [q["tag"] for q in queries]
    for s in range(0, len(tags), per_sheet):
        group = tags[s:s + per_sheet]
        rows_per = [max(1, (len(results[t]) + cols - 1) // cols) for t in group]
        H = sum(22 + r * ch for r in rows_per)
        sheet = Image.new("RGB", (cols * cw, H), (30, 30, 34))
        dr = ImageDraw.Draw(sheet)
        y = 0
        for t, nr in zip(group, rows_per):
            dr.text((6, y + 3), t, fill=(255, 220, 120), font=f_hdr)
            y += 22
            for i, it in enumerate(results[t]):
                cx, cy = (i % cols) * cw, y + (i // cols) * ch
                dr.rectangle([cx + 2, cy + 2, cx + cw - 3, cy + ch - 3], fill=(58, 58, 64))
                im = imgs.get(it["id"])
                if im:
                    bg = Image.new("RGBA", im.size, (200, 200, 204, 255))
                    bg.alpha_composite(im)
                    sheet.paste(bg.convert("RGB"), (cx + 10, cy + 4))
                lab1 = f"{i + 1}. {TYPE.get(it['type'], it['type'])} {it['id']}"
                lab2 = it["name"][:26]
                dr.text((cx + 6, cy + 156), lab1, fill=(255, 255, 255), font=f_lab)
                dr.text((cx + 6, cy + 172), lab2, fill=(200, 200, 200), font=f_lab)
            y += nr * ch
        sheet.save(os.path.join(outdir, f"sheet_{s // per_sheet:02d}.png"))
    print("SHEETS_DONE", outdir, flush=True)


if __name__ == "__main__":
    main()


