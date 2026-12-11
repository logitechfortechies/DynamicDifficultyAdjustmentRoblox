# gen_spell_textures.py — High-resolution Japanese Onmyodo calligraphy,
# weathered washi paper, vermilion hanko seals, ritual circles, and origami patterns
# Pure Pillow (zero external deps beyond PIL). Outputs to Assets/Spells_HQ/art/.
import math
import os
import random
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont, ImageOps

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
OUT = os.path.join(ROOT, "Assets", "Spells_HQ", "art")
os.makedirs(OUT, exist_ok=True)

FONT_KAI = r"C:\Windows\Fonts\simkai.ttf"
FONT_MIN = r"C:\Windows\Fonts\simsun.ttc"
FONT_GOTH = r"C:\Windows\Fonts\YuGothB.ttc"


def load_font(path, size):
    for p in (path, FONT_KAI, FONT_MIN, FONT_GOTH):
        if os.path.isfile(p):
            try:
                return ImageFont.truetype(p, size)
            except Exception:
                pass
    return ImageFont.load_default()


def fbm_img(w, h, scales=(64, 32, 16, 8), weights=(0.40, 0.30, 0.18, 0.12), seed=42):
    rng = random.Random(seed)
    acc = [0.0] * (w * h)
    for sc, wt in zip(scales, weights):
        gw = max(2, w // sc)
        gh = max(2, h // sc)
        grid = Image.new("L", (gw, gh))
        grid.putdata([rng.randint(0, 255) for _ in range(gw * gh)])
        up = grid.resize((w, h), Image.Resampling.BICUBIC)
        data = up.tobytes()
        for i in range(len(acc)):
            acc[i] += data[i] * wt
    lo, hi = min(acc), max(acc)
    span = max(1e-5, hi - lo)
    out = Image.new("L", (w, h))
    out.putdata([int(max(0, min(255, (v - lo) / span * 255.0))) for v in acc])
    return out


def height_to_normal(bump_img, strength=2.6):
    w, h = bump_img.size
    src = bump_img.tobytes()
    out = bytearray(w * h * 3)
    k = strength / 255.0
    for y in range(h):
        ym = max(0, y - 1) * w
        yp = min(h - 1, y + 1) * w
        y0 = y * w
        for x in range(w):
            xm = max(0, x - 1)
            xp = min(w - 1, x + 1)
            gx = (src[y0 + xp] - src[y0 + xm]) * k
            gy = (src[yp + x] - src[ym + x]) * k
            nx, ny, nz = -gx, gy, 1.0
            inv = 1.0 / math.sqrt(nx * nx + ny * ny + nz * nz)
            idx = (y0 + x) * 3
            out[idx] = int((nx * inv * 0.5 + 0.5) * 255)
            out[idx + 1] = int((ny * inv * 0.5 + 0.5) * 255)
            out[idx + 2] = int((nz * inv * 0.5 + 0.5) * 255)
    return Image.frombytes("RGB", (w, h), bytes(out))


def make_washi_paper(w, h, base_rgb=(218, 202, 170), edge_char=(92, 74, 52), seed=11):
    n1 = fbm_img(w, h, scales=(128, 64, 32, 14), weights=(0.38, 0.28, 0.20, 0.14), seed=seed)
    rng = random.Random(seed + 100)
    fiber = Image.new("L", (w, h), 128)
    fd = ImageDraw.Draw(fiber)
    for _ in range(900):
        x0 = rng.randint(0, w - 1)
        y0 = rng.randint(0, h - 1)
        ang = rng.uniform(0, math.pi)
        ln = rng.uniform(14, 72)
        fd.line((x0, y0, x0 + math.cos(ang) * ln, y0 + math.sin(ang) * ln),
                fill=rng.choice((96, 110, 146, 166)), width=rng.choice((1, 1, 2)))
    fiber = fiber.filter(ImageFilter.GaussianBlur(0.6))

    n1b = n1.tobytes()
    fibb = fiber.tobytes()
    col_bytes = bytearray(w * h * 3)
    bump_bytes = bytearray(w * h)
    rough_bytes = bytearray(w * h)
    inv_w = 2.0 / max(1, w - 1)
    inv_h = 2.0 / max(1, h - 1)

    for y in range(h):
        uy = abs(y * inv_h - 1.0) ** 3.6
        row = y * w
        for x in range(w):
            ux = abs(x * inv_w - 1.0) ** 3.0
            i = row + x
            nv = n1b[i] / 255.0
            fv = (fibb[i] - 128.0) / 128.0
            edge = max(0.0, min(1.0, max(ux, uy) + (nv - 0.5) * 0.28))
            stain = max(0.0, min(1.0, (nv - 0.35) * 1.4))
            m = 0.88 + 0.18 * nv + 0.07 * fv
            o3 = i * 3
            for c in range(3):
                v = base_rgb[c] * m
                v = v * (1.0 - 0.18 * stain) + (base_rgb[c] * 0.72) * (0.18 * stain)
                v = v * (1.0 - 0.58 * edge) + edge_char[c] * (0.58 * edge)
                col_bytes[o3 + c] = int(max(0, min(255, v)))
            bump_bytes[i] = int(max(0, min(255, (0.5 + 0.28 * (nv - 0.5) + 0.22 * fv - 0.15 * edge) * 255)))
            rough_bytes[i] = int(max(140, min(250, (0.80 + 0.14 * (1.0 - nv) + 0.08 * edge) * 255)))

    return (
        Image.frombytes("RGB", (w, h), bytes(col_bytes)),
        Image.frombytes("L", (w, h), bytes(bump_bytes)),
        Image.frombytes("L", (w, h), bytes(rough_bytes)),
    )


def brush_distort(mask_img, seed=7):
    w, h = mask_img.size
    n_lo = fbm_img(w, h, scales=(48, 22, 10), weights=(0.45, 0.35, 0.20), seed=seed).tobytes()
    n_hi = fbm_img(w, h, scales=(12, 6, 3), weights=(0.40, 0.35, 0.25), seed=seed + 19).tobytes()
    src = mask_img.tobytes()
    blr = mask_img.filter(ImageFilter.GaussianBlur(1.4)).tobytes()
    out = bytearray(w * h)
    for i in range(w * h):
        a = src[i] / 255.0
        b = blr[i] / 255.0
        nh = n_hi[i] / 255.0
        nl = n_lo[i] / 255.0
        comb = a * 0.74 + b * 0.54 + (nh - 0.5) * 0.36 - 0.14
        if comb > 0.26:
            dry = max(0.55, min(1.0, 0.74 + 0.42 * nl))
            out[i] = int(max(0, min(255, comb * 1.45 * dry * 255.0)))
    return Image.frombytes("L", (w, h), bytes(out))


def draw_hanko_stamp(w, h, cx, cy, rad, text="封", seed=33):
    m = Image.new("L", (w, h), 0)
    d = ImageDraw.Draw(m)
    d.ellipse((cx - rad, cy - rad, cx + rad, cy + rad), fill=255)
    d.ellipse((cx - rad + 9, cy - rad + 9, cx + rad - 9, cy + rad - 9), fill=0)
    d.ellipse((cx - rad + 15, cy - rad + 15, cx + rad - 15, cy + rad - 15), fill=255)
    f = load_font(FONT_KAI, int(rad * 1.25))
    bbox = d.textbbox((0, 0), text, font=f)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((cx - tw / 2 - bbox[0], cy - th / 2 - bbox[1]), text, fill=0, font=f)
    n = fbm_img(w, h, scales=(18, 8, 4), weights=(0.4, 0.35, 0.25), seed=seed).tobytes()
    src = m.filter(ImageFilter.GaussianBlur(0.7)).tobytes()
    out = bytearray(w * h)
    for i in range(w * h):
        if src[i] > 0:
            dist = max(0.28, min(1.0, (n[i] / 255.0 - 0.20) * 2.1))
            out[i] = int(src[i] * dist)
    return Image.frombytes("L", (w, h), bytes(out))


def composite_rgb(base_img, mask_img, tint_rgb, opacity=0.9):
    w, h = base_img.size
    sb = base_img.tobytes()
    mb = mask_img.tobytes()
    out = bytearray(w * h * 3)
    for i in range(w * h):
        a = (mb[i] / 255.0) * opacity
        ia = 1.0 - a
        o3 = i * 3
        out[o3] = int(sb[o3] * ia + tint_rgb[0] * a)
        out[o3 + 1] = int(sb[o3 + 1] * ia + tint_rgb[1] * a)
        out[o3 + 2] = int(sb[o3 + 2] * ia + tint_rgb[2] * a)
    return Image.frombytes("RGB", (w, h), bytes(out))


def build_ofuda_textures(prefix, base_rgb, edge_char, ink_rgb, seal_rgb, chars, stamp_char, seed):
    W, H = 512, 1024
    col, bump, rough = make_washi_paper(W, H, base_rgb=base_rgb, edge_char=edge_char, seed=seed)

    ink_m = Image.new("L", (W, H), 0)
    d = ImageDraw.Draw(ink_m)
    d.rectangle((34, 34, W - 34, H - 34), outline=255, width=9)
    d.rectangle((54, 54, W - 54, H - 54), outline=215, width=4)

    # Top 三台星 (Onmyodo three-star invocation crown)
    for dx, dy in ((-56, 114), (0, 96), (56, 114)):
        d.ellipse((W // 2 + dx - 11, dy - 11, W // 2 + dx + 11, dy + 11), fill=245)
    d.line((W // 2 - 56, 114, W // 2, 96, W // 2 + 56, 114), fill=215, width=5)

    font_big = load_font(FONT_KAI, 116)
    font_side = load_font(FONT_KAI, 44)
    y = 268
    step = int((H - 355) / max(1, len(chars)))
    rng = random.Random(seed)
    for ch in chars:
        bbox = d.textbbox((0, 0), ch, font=font_big)
        tw = bbox[2] - bbox[0]
        jx = rng.randint(-7, 7)
        d.text((W // 2 - tw / 2 - bbox[0] + jx, y - bbox[1]), ch, fill=255, font=font_big)
        y += step

    for idx, ch in enumerate("陰陽浄化"):
        d.text((70, 305 + idx * 128), ch, fill=215, font=font_side)
    for idx, ch in enumerate("悪霊退散"):
        d.text((W - 116, 305 + idx * 128), ch, fill=215, font=font_side)

    for _ in range(55):
        sx, sy = rng.randint(40, W - 40), rng.randint(40, H - 40)
        sr = rng.randint(1, 4)
        d.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=rng.randint(120, 235))

    ink = brush_distort(ink_m, seed=seed + 5)
    seal1 = draw_hanko_stamp(W, H, W // 2, 196, 56, text=stamp_char, seed=seed + 9)
    seal2 = draw_hanko_stamp(W, H, 110, H - 116, 34, text="印", seed=seed + 13)
    seal = ImageChops.lighter(seal1, seal2)

    col = composite_rgb(col, ink, ink_rgb, 0.93)
    col = composite_rgb(col, seal, seal_rgb, 0.86)

    # Adjust roughness and bump slightly where ink sits
    rb = rough.tobytes()
    bb = bump.tobytes()
    ib = ink.tobytes()
    sb = seal.tobytes()
    r2 = bytearray(W * H)
    b2 = bytearray(W * H)
    for i in range(W * H):
        r2[i] = int(max(95, min(250, rb[i] - ib[i] * 0.22 - sb[i] * 0.10)))
        b2[i] = int(max(0, min(255, bb[i] + ib[i] * 0.08)))
    rough_out = Image.frombytes("L", (W, H), bytes(r2))
    bump_out = Image.frombytes("L", (W, H), bytes(b2))
    nrm_out = height_to_normal(bump_out, strength=2.4)

    col.save(os.path.join(OUT, f"{prefix}_color.png"))
    nrm_out.save(os.path.join(OUT, f"{prefix}_normal.png"))
    rough_out.save(os.path.join(OUT, f"{prefix}_rough.png"))


def build_ritual_circle(prefix, fg_rgb, chars, pentagram=True, seed=51):
    S = 1024
    cx, cy = S // 2, S // 2
    m = Image.new("L", (S, S), 0)
    d = ImageDraw.Draw(m)
    for r, w in ((478, 12), (456, 4), (368, 8), (350, 3), (218, 6)):
        d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=255, width=w)
    for k in range(48):
        a = 2 * math.pi * k / 48
        r0, r1 = 456, (426 if k % 6 == 0 else 442)
        d.line((cx + r0 * math.cos(a), cy + r0 * math.sin(a),
                cx + r1 * math.cos(a), cy + r1 * math.sin(a)), fill=235, width=5 if k % 6 == 0 else 2)
    f_ring = load_font(FONT_KAI, 58)
    for k in range(8):
        a = 2 * math.pi * k / 8 - math.pi / 2
        px, py = cx + 410 * math.cos(a), cy + 410 * math.sin(a)
        d.ellipse((px - 38, py - 38, px + 38, py + 38), fill=0, outline=255, width=5)
        ch = chars[k % len(chars)]
        bbox = d.textbbox((0, 0), ch, font=f_ring)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        d.text((px - tw / 2 - bbox[0], py - th / 2 - bbox[1]), ch, fill=255, font=f_ring)
    if pentagram:
        pts = [(cx + 345 * math.cos(-math.pi / 2 + 2 * math.pi * i / 5),
                cy + 345 * math.sin(-math.pi / 2 + 2 * math.pi * i / 5)) for i in range(5)]
        order = [0, 2, 4, 1, 3, 0]
        for i in range(5):
            d.line((pts[order[i]], pts[order[i + 1]]), fill=255, width=10)
    else:
        for off in (0, math.pi / 4):
            sq = [(cx + 340 * math.cos(off + math.pi / 2 * i),
                   cy + 340 * math.sin(off + math.pi / 2 * i)) for i in range(4)]
            d.polygon(sq, outline=255, width=9)
    f_ctr = load_font(FONT_KAI, 150)
    bbox = d.textbbox((0, 0), chars[0], font=f_ctr)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    d.text((cx - tw / 2 - bbox[0], cy - th / 2 - bbox[1]), chars[0], fill=255, font=f_ctr)

    mask = brush_distort(m, seed=seed)
    mb = mask.tobytes()
    rgba = bytearray(S * S * 4)
    for i in range(S * S):
        v = mb[i]
        o4 = i * 4
        if v > 0:
            k = 0.65 + 0.35 * (v / 255.0)
            rgba[o4] = int(min(255, fg_rgb[0] * k))
            rgba[o4 + 1] = int(min(255, fg_rgb[1] * k))
            rgba[o4 + 2] = int(min(255, fg_rgb[2] * k))
            rgba[o4 + 3] = v
    Image.frombytes("RGBA", (S, S), bytes(rgba)).save(os.path.join(OUT, f"{prefix}_rgba.png"))


def build_origami_paper():
    W, H = 1024, 1024
    col, bump, rough = make_washi_paper(W, H, base_rgb=(44, 38, 42), edge_char=(16, 13, 16), seed=77)
    seal = draw_hanko_stamp(W, H, W // 2, H // 2, 135, text="式", seed=79)
    gold_m = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(gold_m)
    gd.ellipse((W // 2 - 165, H // 2 - 165, W // 2 + 165, H // 2 + 165), outline=255, width=9)
    gd.ellipse((W // 2 - 245, H // 2 - 245, W // 2 + 245, H // 2 + 245), outline=210, width=4)
    for k in range(16):
        a = 2 * math.pi * k / 16
        gd.line((W // 2 + 170 * math.cos(a), H // 2 + 170 * math.sin(a),
                 W // 2 + 240 * math.cos(a), H // 2 + 240 * math.sin(a)), fill=225, width=5)
    # Border filigree lines for origami wings
    gd.rectangle((36, 36, W - 36, H - 36), outline=230, width=8)
    gd.rectangle((58, 58, W - 58, H - 58), outline=180, width=3)
    gold = brush_distort(gold_m, seed=81)

    col = composite_rgb(col, seal, (186, 32, 26), 0.90)
    col = composite_rgb(col, gold, (218, 178, 86), 0.85)
    gb = gold.tobytes()
    rb = rough.tobytes()
    r2 = bytearray(W * H)
    m2 = bytearray(W * H)
    for i in range(W * H):
        r2[i] = int(max(65, min(245, rb[i] - gb[i] * 0.45)))
        m2[i] = int(min(255, gb[i] * 0.88))
    col.save(os.path.join(OUT, "shikigami_color.png"))
    height_to_normal(bump, strength=2.2).save(os.path.join(OUT, "shikigami_normal.png"))
    Image.frombytes("L", (W, H), bytes(r2)).save(os.path.join(OUT, "shikigami_rough.png"))
    Image.frombytes("L", (W, H), bytes(m2)).save(os.path.join(OUT, "shikigami_metal.png"))


if __name__ == "__main__":
    build_ofuda_textures(
        "ofuda_sacred",
        base_rgb=(224, 208, 174), edge_char=(94, 72, 48),
        ink_rgb=(18, 15, 14), seal_rgb=(176, 26, 22),
        chars="急急如律令", stamp_char="封", seed=11,
    )
    build_ofuda_textures(
        "ofuda_cursed",
        base_rgb=(66, 54, 58), edge_char=(16, 10, 14),
        ink_rgb=(198, 36, 36), seal_rgb=(162, 68, 228),
        chars="黄泉封呪滅", stamp_char="呪", seed=23,
    )
    build_ofuda_textures(
        "ofuda_frost",
        base_rgb=(188, 206, 218), edge_char=(48, 66, 86),
        ink_rgb=(18, 34, 58), seal_rgb=(36, 134, 196),
        chars="氷雨浄水封", stamp_char="水", seed=37,
    )
    build_ritual_circle("seal_kekkai", (255, 212, 132), "結界浄化陰陽封魔", pentagram=True, seed=51)
    build_ritual_circle("seal_yomi", (184, 76, 255), "呪黄泉穢滅怨冥魂", pentagram=False, seed=63)
    build_origami_paper()
    print("GENERATED_ART_TEXTURES:", sorted(os.listdir(OUT)))
