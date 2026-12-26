# reoverlay.py - builds the overlay maps again from <V>_<set>_color.png and the old overlay (the paint mask is worked out from the two)
import bpy, sys, os, numpy as np
argv = sys.argv[sys.argv.index("--") + 1:]; TX = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Props\Vehicles\tex"; P0 = .18
s2l = lambda x: np.where(x <= .04045, x / 12.92, ((x + .055) / 1.055) ** 2.4)
def l2s(x): x = np.clip(x, 0, 1); return np.where(x <= .0031308, x * 12.92, 1.055 * x ** (1 / 2.4) - .055)
def px(p):
    i = bpy.data.images.load(p); i.alpha_mode = 'CHANNEL_PACKED'; a = np.empty(i.size[0] * i.size[1] * 4, np.float32); i.pixels.foreach_get(a); s = tuple(i.size); bpy.data.images.remove(i); return a.reshape(-1, 4), s
for V in argv:
    for st in ("Hull", "Turret", "Run"):
        b = os.path.join(TX, "%s_%s" % (V, st)); a, s = px(b + "_color.png"); o, _ = px(b + "_overlay.png"); C = a[:, :3]; P = float(l2s(np.array(P0)))
        old = np.clip(np.where(C < P, 1 - C / P, (C - P) / (1 - P)).max(axis=1) * 1.02, .004, 1); m = np.clip((1 - o[:, 3]) / np.maximum(1 - old, .02), 0, 1)[:, None]
        L = s2l(C); need = np.clip(np.where(L < P0, 1 - L / P0, (L - P0) / (1 - P0)).max(axis=1) * 1.01, .004, 1); O = l2s(np.clip((L - (1 - need[:, None]) * P0) / need[:, None], 0, 1))
        al = need[:, None] * m + (1 - m); rgb = O * m + C * (1 - m); out = bpy.data.images.new("ov", s[0], s[1], alpha=True); out.alpha_mode = 'STRAIGHT'; out.pixels.foreach_set(np.concatenate([rgb, al], 1).astype(np.float32).ravel()); out.filepath_raw = b + "_overlay.png"; out.file_format = 'PNG'; out.save(); bpy.data.images.remove(out)
        print("OV", V, st, round(float(m.mean()), 2), round(float(al.mean()), 2), os.path.getsize(b + "_overlay.png"))
