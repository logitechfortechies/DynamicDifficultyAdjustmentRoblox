# unknown_masks.py (system python, PIL + numpy) - ink / paint masks and the storm texture for the five ??? spells (Dec 22 2026)
#   python unknown_masks.py      -> Assets\Spells_Unknown\src\*.png
# Masks: R = black ink, G = red ink, B = white paint. The Blender materials project them onto cloth / paper / signs.
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter

OUT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_Unknown\src"
os.makedirs(OUT, exist_ok=True)
KAI = r"C:\Windows\Fonts\simkai.ttf"
GOB = r"C:\Windows\Fonts\YuGothB.ttc"
rng = np.random.default_rng(22)


def pnoise(w, h, beta=1.6, sx=1.0, sy=1.0, seed=0, hp=0):
    """periodic noise in 0..1; sx/sy stretch the features along x / y"""
    r = np.random.default_rng(seed)
    fx = np.fft.fftfreq(w)[None, :] * w * sx
    fy = np.fft.fftfreq(h)[:, None] * h * sy
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1
    amp = f ** (-beta)
    amp[0, 0] = 0
    if hp:
        amp = amp * (np.abs(np.fft.fftfreq(h)[:, None] * h) >= hp)
    n = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(h, w))) * amp))
    n -= n.min()
    return n / n.max()


def brushify(mask, dry=0.35, seed=1, blur=2.2):
    """turn crisp glyphs into brush strokes: soft edge, streaky dry-brush gaps, a little bleed"""
    a = np.asarray(mask.filter(ImageFilter.GaussianBlur(blur)), np.float32) / 255
    h, w = a.shape
    edge = pnoise(w, h, 1.1, seed=seed)
    streak = pnoise(w, h, 1.0, sx=0.25, sy=2.4, seed=seed + 7)
    a = np.clip((a + (edge - 0.5) * 0.55 - 0.42) * 5, 0, 1)
    gap = np.clip((streak - (0.62 - dry * 0.25)) * 9, 0, 1) * dry * 1.6
    a = np.clip(a - gap * a, 0, 1)
    return a


def text_col(size, chars, font, px, x, y0, dy, seed=1, dry=0.35):
    im = Image.new("L", size, 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(font, px)
    for i, c in enumerate(chars):
        d.text((x, y0 + i * dy), c, font=f, fill=255, anchor="mm")
    return brushify(im, dry, seed)


def save(name, r=None, g=None, b=None, size=None):
    w, h = size
    z = np.zeros((h, w), np.float32)
    arr = np.stack([c if c is not None else z for c in (r, g, b)], -1)
    Image.fromarray((np.clip(arr, 0, 1) * 255).astype(np.uint8)).save(os.path.join(OUT, name))
    print("mask", name)


def stamp(size, chars, cx, cy, s, font=KAI):
    """square vermilion seal with cut-out characters"""
    im = Image.new("L", size, 0)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((cx - s, cy - s, cx + s, cy + s), s * 0.14, fill=255)
    f = ImageFont.truetype(font, int(s * (0.92 if len(chars) == 4 else 1.5)))
    if len(chars) == 4:
        for i, c in enumerate(chars):
            d.text((cx + (s * 0.45 if i < 2 else -s * 0.45), cy + (-s * 0.45 if i % 2 == 0 else s * 0.45)), c, font=f, fill=0, anchor="mm")
    else:
        d.text((cx, cy), chars, font=f, fill=0, anchor="mm")
    a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.2)), np.float32) / 255
    n = pnoise(size[0], size[1], 0.9, seed=33)
    return np.clip(a * np.clip((n - 0.28) * 6, 0.25, 1), 0, 1)


def banner():
    S = (768, 1920)
    ink = text_col(S, "百鬼夜行", KAI, 440, 384, 520, 380, seed=3, dry=0.55)
    # three-comma crest ring on top (ink), torn-looking brush border
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    d.ellipse((264, 60, 504, 300), outline=255, width=22)
    for k in range(3):
        a = np.deg2rad(90 + k * 120)
        cx, cy = 384 + 46 * np.cos(a), 180 + 46 * np.sin(a)
        d.ellipse((cx - 36, cy - 36, cx + 36, cy + 36), fill=255)
        d.arc((384 - 82, 180 - 82, 384 + 82, 180 + 82), 90 + k * 120, 90 + k * 120 + 85, fill=255, width=26)
    d.rectangle((52, 24, 64, 1890), fill=255)
    d.rectangle((704, 24, 716, 1890), fill=255)
    ink = np.maximum(ink, brushify(im, 0.4, 9))
    red = stamp(S, "妖軍之印", 610, 1790, 74)
    save("banner_ink.png", ink, red, None, S)


def fuda():
    S = (384, 960)
    ink = text_col(S, "百鬼従命", KAI, 178, 192, 330, 162, seed=5, dry=0.3)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    d.line((60, 96, 324, 96), fill=255, width=12)
    d.line((60, 122, 324, 122), fill=255, width=6)
    for k, x in enumerate((92, 292)):
        d.arc((x - 46, 150, x + 46, 242), 200, 520, fill=255, width=11)
    d.line((60, 905, 324, 905), fill=255, width=10)
    ink = np.maximum(ink, brushify(im, 0.35, 12))
    save("fuda_ink.png", ink, np.maximum(stamp(S, "勅", 192, 168, 50), 0), None, S)


def katashiro():
    S = (1024, 1024)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    f = ImageFont.truetype(KAI, 70)
    lines = ["急急如律令急急如律令", "護法形代百邪退散護法", "臨兵闘者皆陣列在前", "天清浄地清浄内外清浄", "形代之兵守護急急如律"]
    for c in range(14):
        ln = lines[c % 5]
        for r in range(15):
            d.text((1024 - 40 - c * 73, 40 + r * 68), ln[(r + c * 3) % len(ln)], font=f, fill=255, anchor="mm")
    ink = np.clip(brushify(im, 0.12, 21, 0.8) * 1.4, 0, 1)
    save("kata_ink.png", ink * 0.95, stamp(S, "形代", 512, 512, 90) * 0, None, S)
    S2 = (512, 512)
    big = text_col(S2, "兵", KAI, 400, 256, 256, 0, seed=31, dry=0.5)
    im = Image.new("L", S2, 0)
    ImageDraw.Draw(im).ellipse((24, 24, 488, 488), outline=255, width=20)
    save("kata_crest.png", None, np.maximum(big, brushify(im, 0.45, 40)), None, S2)


def kata2():
    S = (384, 960)
    ink = text_col(S, "護法形代", KAI, 220, 192, 210, 190, seed=61, dry=0.45)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    d.line((60, 60, 324, 60), fill=255, width=14)
    save("kata_flag.png", np.maximum(ink, brushify(im, 0.4, 62)), stamp(S, "兵", 300, 890, 40), None, S)
    ink = text_col(S, "急急如律令", KAI, 150, 192, 330, 138, seed=63, dry=0.35)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    for y, w in ((70, 12), (96, 6), (918, 10)):
        d.line((56, y, 328, y), fill=255, width=w)
    save("kata_face.png", np.maximum(ink, brushify(im, 0.35, 64)), stamp(S, "勅", 192, 178, 58), None, S)


def drum():
    S = (1024, 1024)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    # mitsudomoe: three commas
    for k in range(3):
        a0 = k * 120 - 90
        for j in range(46):
            t = j / 45
            a = np.deg2rad(a0 + t * 128)
            r = 175 + 80 * t
            w = 92 * (1 - t) ** 0.9 + 3
            cx, cy = 512 + r * np.cos(a), 512 + r * np.sin(a)
            d.ellipse((cx - w, cy - w, cx + w, cy + w), fill=255)
    d.ellipse((130, 130, 894, 894), outline=255, width=26)
    save("drum_ink.png", brushify(im, 0.5, 51), None, None, S)


def sign():
    S = (1024, 640)
    im = Image.new("L", S, 0)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle((18, 18, 1006, 622), 34, outline=255, width=12)
    d.text((512, 170), "首都高速  死線", font=ImageFont.truetype(GOB, 118), fill=255, anchor="mm")
    d.text((330, 350), "東京", font=ImageFont.truetype(GOB, 170), fill=255, anchor="mm")
    d.text((760, 360), "44", font=ImageFont.truetype(GOB, 180), fill=255, anchor="mm")
    d.text((330, 510), "TOKYO", font=ImageFont.truetype(GOB, 88), fill=255, anchor="mm")
    d.text((780, 510), "km", font=ImageFont.truetype(GOB, 88), fill=255, anchor="mm")
    a = np.asarray(im, np.float32) / 255
    wear = np.clip((pnoise(*S, 1.2, seed=61) - 0.3) * 7, 0.15, 1)
    save("sign_paint.png", None, None, a * wear, S)


def funnel():
    """tileable storm-wall: diagonal cloud streaks with a soft alpha, no glow"""
    N = 1024
    # noise sheared along the spin direction: periodic because the shear is an integer number of turns
    def streaks(sx, sy, beta, seed, turns):
        n = pnoise(N, N, beta, sx=sx, sy=sy, seed=seed, hp=5)
        out = np.empty_like(n)
        for y in range(N):
            out[y] = np.roll(n[y], int(round(y / N * turns * N)))
        return out
    a = streaks(4.5, 0.55, 1.35, 71, 1) * 0.6 + streaks(9, 0.6, 1.0, 72, 1) * 0.4
    a = (a - a.min()) / (a.max() - a.min())
    b = streaks(3, 0.8, 1.7, 73, 1)
    dens = np.clip((a - 0.40) * 4.2, 0, 1)
    v = np.linspace(0, 1, N)[:, None]
    fade = np.clip(v / 0.10, 0, 1) * np.clip((1 - v) / 0.06, 0, 1)
    alpha = np.clip(dens * (0.75 + 0.85 * b) + 0.20 + 0.18 * b, 0, 1) * fade * 0.96  # thick enough to read as a storm wall
    lum = 0.20 + 0.42 * a + 0.12 * b
    col = np.stack([lum * 0.94, lum * 0.98, lum * 1.04], -1)
    img = np.dstack([np.clip(col, 0, 1), alpha])
    Image.fromarray((img * 255).astype(np.uint8), "RGBA").save(os.path.join(OUT, "funnel_rgba.png"))
    # matching normal map
    gy, gx = np.roll(a, -1, 0) - np.roll(a, 1, 0), np.roll(a, -1, 1) - np.roll(a, 1, 1)
    nx, ny = -gx * 14, gy * 14
    nz = np.ones_like(nx)
    ln = np.sqrt(nx * nx + ny * ny + 1)
    nm = np.stack([nx / ln, ny / ln, nz / ln], -1) * 0.5 + 0.5
    Image.fromarray((nm * 255).astype(np.uint8)).save(os.path.join(OUT, "funnel_normal.png"))
    print("mask funnel")


banner(); fuda(); katashiro(); kata2(); drum(); sign(); funnel()
ims = [Image.open(os.path.join(OUT, n)).convert("RGB").resize((256, 256)) for n in ("banner_ink.png", "fuda_ink.png", "kata_ink.png", "kata_crest.png", "drum_ink.png", "sign_paint.png")]
f = Image.open(os.path.join(OUT, "funnel_rgba.png"))
bg = Image.new("RGBA", f.size, (30, 40, 60, 255)); bg.alpha_composite(f)
ims.append(bg.convert("RGB").resize((256, 256)))
sheet = Image.new("RGB", (256 * 7, 256))
for i, im in enumerate(ims):
    sheet.paste(im, (i * 256, 0))
sheet.save(os.path.join(OUT, "_sheet.png"))
print("MASKS_DONE")
