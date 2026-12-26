# paint_steel.py <tex dir> <in base> <out base> - bare "steel" bits came out white in the game: paint them dark, worn at random
import sys, os
import numpy as np
from PIL import Image as I
d, a, b = sys.argv[1:4]
op = lambda n, m: I.open(os.path.join(d, n)).convert(m)
c = np.asarray(op(a + "_color.png", "RGB")).astype(np.float32); m = np.asarray(op(a + "_metal.png", "L")); r = np.asarray(op(a + "_rough.png", "L")).astype(np.float32)
S = c.shape[0]; rng = np.random.default_rng(4)
def noise(n): return np.asarray(I.fromarray((rng.random((n, n)) * 255).astype(np.uint8)).resize((S, S), I.BICUBIC)).astype(np.float32) / 255
n, n2 = noise(160), noise(512)
k = m > 60
lum = (c @ np.array([.299, .587, .114], np.float32)) / 95.0
wear = np.clip((n * .6 + n2 * .4 - .60) * 9, 0, 1)
col = (np.array([38, 40, 38], np.float32) * (1 - wear[..., None]) + np.array([74, 70, 66], np.float32) * wear[..., None]) * np.clip(.55 + .5 * lum, .4, 1.35)[..., None]
out = np.where(k[..., None], col, c).clip(0, 255).astype(np.uint8)
sv = lambda x, s: I.fromarray(x).resize((1024, 1024), I.LANCZOS).save(os.path.join(d, b + s))
sv(out, "_color.png"); sv(np.where(k, wear * 120, m).astype(np.uint8), "_metal.png"); sv(np.where(k, np.clip(150 - 40 * wear + 30 * (n2 - .5), 0, 255), r).astype(np.uint8), "_rough.png")
print("painted", b, float(k.mean()))
