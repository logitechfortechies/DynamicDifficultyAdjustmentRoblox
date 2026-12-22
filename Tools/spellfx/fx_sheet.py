import os, glob, sys
from PIL import Image, ImageDraw
T = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), "Assets", "SpellFX", "tex")
files = sorted(glob.glob(os.path.join(T, "*.png")))
files = [f for f in files if not os.path.basename(f).startswith("_")]
cell = 256
cols = 6
rows = (len(files) + cols - 1) // cols
sheet = Image.new("RGB", (cols * cell, rows * (cell + 18)), (20, 20, 24))
for i, f in enumerate(files):
    im = Image.open(f).convert("RGBA")
    im.thumbnail((cell, cell))
    name = os.path.basename(f)[:-4]
    bg = (92, 88, 82) if name.startswith("env_") else (14, 16, 22)
    tile = Image.new("RGBA", (cell, cell), bg + (255,))
    tile.alpha_composite(im, ((cell - im.width) // 2, (cell - im.height) // 2))
    x, y = (i % cols) * cell, (i // cols) * (cell + 18)
    sheet.paste(tile.convert("RGB"), (x, y + 18))
    ImageDraw.Draw(sheet).text((x + 4, y + 3), name, fill=(230, 230, 230))
out = os.path.join(T, "_sheet.png")
sheet.save(out)
print(out)
