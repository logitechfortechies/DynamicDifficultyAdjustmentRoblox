import sys, os
from PIL import Image
w, out, cols = sys.argv[1], sys.argv[2], int(sys.argv[3])
ims = [Image.open(os.path.join(w, 'preview', f)).convert('RGB').resize((980, 552), Image.LANCZOS) for f in sys.argv[4:]]
rows = (len(ims) + cols - 1) // cols
s = Image.new('RGB', (980 * cols, 552 * rows))
for i, im in enumerate(ims): s.paste(im, (980 * (i % cols), 552 * (i // cols)))
s.save(out, quality=88)
