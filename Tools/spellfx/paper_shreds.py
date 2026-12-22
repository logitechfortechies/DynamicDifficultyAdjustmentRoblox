# paper_shreds.py (system python, PIL + numpy): 4x4 flipbook of torn ofuda scraps -> Assets\Spells_Unknown\src\paper_shreds.png
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
OUT = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_Unknown\src\paper_shreds.png"
KAI = r"C:\Windows\Fonts\simkai.ttf"
rng = np.random.default_rng(8)
C = 512  # working cell, shrunk to 256
sheet = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
txt = "急急如律令護法形代百鬼退散守護兵"
yy, xx = np.mgrid[0:C, 0:C].astype(np.float32)


def noise(seed, beta):
    r = np.random.default_rng(seed)
    f = np.hypot(np.fft.fftfreq(C)[None, :], np.fft.fftfreq(C)[:, None]) * C
    f[0, 0] = 1
    n = np.real(np.fft.ifft2(np.fft.fft2(r.normal(size=(C, C))) * f ** -beta))
    n -= n.min()
    return n / n.max()


for k in range(16):
    # a torn polygon: an irregular rectangle with a ragged edge on two or three sides
    w, h = rng.uniform(0.42, 0.72) * C, rng.uniform(0.55, 0.85) * C
    a = rng.uniform(-0.5, 0.5)
    ca, sa = np.cos(a), np.sin(a)
    u = (xx - C / 2) * ca + (yy - C / 2) * sa
    v = -(xx - C / 2) * sa + (yy - C / 2) * ca
    n1, n2 = noise(k * 5 + 1, 1.5) - 0.5, noise(k * 5 + 2, 1.0) - 0.5
    rag = np.where(rng.random() < 0.5, 1.0, 0.7)
    dx = np.abs(u + n1 * 120 * rag) - w / 2
    dy = np.abs(v + n1 * 90) - h / 2
    cut = u * np.cos(k * 2.1) + v * np.sin(k * 2.1) - rng.uniform(0.18, 0.4) * C + n1 * 150
    d = np.maximum(np.maximum(dx, dy), cut) + n2 * 34
    alpha = np.clip(0.5 - d / 2.5, 0, 1)
    # paper: warm fibre, a darker burnt rim, one soft fold with light on one side
    fib = noise(k * 5 + 3, 0.9)
    base = np.stack([np.full((C, C), x, np.float32) for x in (0.90, 0.855, 0.745)], -1)
    base *= (0.86 + 0.2 * fib)[..., None]
    fold = u * np.sin(k * 1.3) + v * np.cos(k * 1.3) - rng.uniform(-40, 40)
    base *= (0.84 + 0.20 * np.clip(fold / 60, -1, 1) * 0.5 + 0.08)[..., None]
    rim = np.clip(1 + d / 22, 0, 1) ** 2
    base = base * (1 - rim[..., None] * np.array([0.34, 0.44, 0.56], np.float32))
    # brush strokes
    im = Image.new("L", (C, C), 0)
    f = ImageFont.truetype(KAI, int(rng.uniform(230, 330)))
    ImageDraw.Draw(im).text((C / 2 + rng.uniform(-90, 90), C / 2 + rng.uniform(-90, 90)), txt[k], font=f, fill=255, anchor="mm")
    im = im.rotate(-np.degrees(a) + rng.uniform(-8, 8), resample=Image.BICUBIC).filter(ImageFilter.GaussianBlur(1.6))
    ink = np.asarray(im, np.float32) / 255 * np.clip((fib - 0.22) * 6, 0.35, 1)
    col = np.array([0.52, 0.09, 0.07] if k % 5 == 2 else [0.09, 0.08, 0.08], np.float32)
    base = base * (1 - ink[..., None] * 0.9) + col * ink[..., None] * 0.9
    cell = np.dstack([np.clip(base, 0, 1), alpha])
    # keep the paper colour under the transparent edge so mips don't darken
    cell = Image.fromarray((cell * 255).astype(np.uint8), "RGBA").resize((248, 248), Image.LANCZOS)
    sheet.paste(cell, ((k % 4) * 256 + 4, (k // 4) * 256 + 4))
sheet.save(OUT)
bg = Image.new("RGBA", sheet.size, (52, 58, 66, 255))
bg.alpha_composite(sheet)
bg.convert("RGB").resize((768, 768)).save(OUT.replace(".png", "_view.png"))
print("SHREDS_DONE")
