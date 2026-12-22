# sheet_sq.py out.jpg cols name ... : contact sheet of Assets\Spells_Unknown\preview pictures, cropped to the object
import sys, os
from PIL import Image, ImageChops
P = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Spells_Unknown\preview"
out, cols, fs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
S = 620
rows = (len(fs) + cols - 1) // cols
s = Image.new("RGB", (S * cols, S * rows))
for i, n in enumerate(fs):
    p = os.path.join(P, n + ".png")
    if not os.path.exists(p):
        print("MISSING", n)
        continue
    im = Image.open(p).convert("RGB")
    bg = Image.new("RGB", im.size, im.getpixel((2, 2)))
    bb = ImageChops.difference(im, bg).convert("L").point(lambda v: 255 if v > 9 else 0).getbbox()
    if bb:
        cx, cy, h = (bb[0] + bb[2]) / 2, (bb[1] + bb[3]) / 2, max(bb[2] - bb[0], bb[3] - bb[1]) / 2 + 12
        im = im.crop((int(cx - h), int(cy - h), int(cx + h), int(cy + h)))
    s.paste(im.resize((S, S), Image.LANCZOS), ((i % cols) * S, (i // cols) * S))
s.save(os.path.join(P, out), quality=90)
