# card_sheet.py out.jpg cols width NAMES... : contact sheet of the spell cards
import sys, os
from PIL import Image
D = r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Shop\Spell_Cards"
out, cols, w = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ims = [Image.open(os.path.join(D, f"SpellCard_{n}.png")).convert("RGB").resize((w, w * 3 // 2), Image.LANCZOS) for n in sys.argv[4:]]
rows = (len(ims) + cols - 1) // cols
s = Image.new("RGB", (cols * w, rows * w * 3 // 2))
for i, im in enumerate(ims):
    s.paste(im, (i % cols * w, i // cols * (w * 3 // 2)))
s.save(os.path.join(D, out), quality=88)
