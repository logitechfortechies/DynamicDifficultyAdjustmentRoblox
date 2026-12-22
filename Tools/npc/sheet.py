# sheet.py out.png title img1 img2 ... -> labelled grid on a mid-grey background (4 per row)
import sys, os
from PIL import Image, ImageDraw, ImageFont
out, title, files = sys.argv[1], sys.argv[2], sys.argv[3:]
cw, ch, cols = 420, 450, 4
rows = (len(files) + cols - 1) // cols
S = Image.new("RGB", (cw * cols, ch * rows + 30), (92, 92, 98))
d = ImageDraw.Draw(S)
try:
    f = ImageFont.truetype("C:/Windows/Fonts/arial.ttf", 18)
except Exception:
    f = ImageFont.load_default()
d.text((8, 5), title, fill=(255, 230, 150), font=f)
for i, p in enumerate(files):
    try:
        im = Image.open(p).convert("RGBA")
        im.thumbnail((cw - 10, ch - 40))
        x, y = (i % cols) * cw, 30 + (i // cols) * ch
        bg = Image.new("RGBA", im.size, (150, 150, 156, 255))
        bg.alpha_composite(im)
        S.paste(bg.convert("RGB"), (x + 5, y + 5))
        d.text((x + 8, y + ch - 30), os.path.basename(p), fill=(255, 255, 255), font=f)
    except Exception as e:
        print("skip", p, e)
S.save(out)
print("SHEET", out)
