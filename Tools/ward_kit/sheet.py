# sheet.py out.jpg cols name name ... : contact sheet of preview pictures
import sys, os
from PIL import Image
P = os.path.join(os.path.dirname(os.path.abspath(__file__)), "preview")
out, cols, fs = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
rows = (len(fs) + cols - 1) // cols
s = Image.new("RGB", (480 * cols, 360 * rows))
for i, n in enumerate(fs):
    p = os.path.join(P, n + ".png")
    if os.path.exists(p): s.paste(Image.open(p).convert("RGB").resize((480, 360)), ((i % cols) * 480, (i // cols) * 360))
    else: print("MISSING", n)
s.save(os.path.join(P, out), quality=88)
