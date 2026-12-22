import os, sys, glob
from PIL import Image, ImageDraw
P = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "Assets", "Spells_HQ_v2", "preview")
names = sys.argv[1:] or [os.path.basename(f)[:-7] for f in sorted(glob.glob(os.path.join(P, "*_v2.png")))]
W, H = 480, 390
cols = min(3, len(names))
rows = (len(names) + cols - 1) // cols
sheet = Image.new("RGB", (cols * W, rows * H), (20, 20, 24))
for i, n in enumerate(names):
    f = os.path.join(P, n + "_v2.png")
    if not os.path.exists(f):
        continue
    im = Image.open(f).convert("RGB").resize((W, H))
    ImageDraw.Draw(im).text((6, 4), n, fill=(255, 255, 255))
    sheet.paste(im, ((i % cols) * W, (i // cols) * H))
out = os.path.join(P, "_sheet.png")
sheet.save(out)
print(out)
