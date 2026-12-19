# contact_sheet.py <tag> <view> <out.png> : grid of preview\<CNAME><tag><skin>_<view>.png for every skin (labelled)
import sys, os, glob
from PIL import Image, ImageDraw
tag, view, out = sys.argv[1], sys.argv[2], sys.argv[3]
P = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "preview")
files = sorted(f for f in glob.glob(os.path.join(P, "*%sWS_*_%s.png" % (tag, view))))
W, H, cols = 700, 394, 3
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (W * cols, H * rows), (30, 30, 34))
for i, f in enumerate(files):
    im = Image.open(f).convert("RGB").resize((W, H))
    d = ImageDraw.Draw(im)
    name = os.path.basename(f).split(tag)[-1].replace("_" + view + ".png", "")
    d.rectangle((0, 0, W, 26), fill=(0, 0, 0))
    d.text((8, 6), name, fill=(255, 255, 255))
    sheet.paste(im, ((i % cols) * W, (i // cols) * H))
sheet.save(out)
print(out, len(files))
