# yokai_masks.py (system python) - characters for the temple bell and the ofuda of the rebuilt spells (Dec 22 2026)
import unknown_masks as U
from unknown_masks import *
S = (1024, 1024)
im = Image.new("L", S, 0)
d = ImageDraw.Draw(im)
f = ImageFont.truetype(KAI, 118)
big = ImageFont.truetype(KAI, 250)
cols = ["諸行無常是生", "滅法生滅滅已", None, "寂滅為樂鐘聲", "響徹黃泉萬靈"]
for i, c in enumerate(cols):
    x = 1024 - (i + 0.5) * 1024 / 5
    if c is None:
        for k, ch in enumerate("鎮魂鐘"):
            d.text((x, 190 + k * 322), ch, font=big, fill=255, anchor="mm")
    else:
        for k, ch in enumerate(c):
            d.text((x, 100 + k * 165), ch, font=f, fill=255, anchor="mm")
a = np.asarray(im.filter(ImageFilter.GaussianBlur(1.6)), np.float32) / 255
save("bell_ink.png", r=a, size=S)
