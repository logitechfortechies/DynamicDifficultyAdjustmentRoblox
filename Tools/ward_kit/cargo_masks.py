# lettering for the Highway cargo (R = main ink, G = red ink). Runs in the workspace; the pictures go to Spells_Unknown\src
import random, math
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageChops
F = "/usr/share/fonts/opentype/noto/NotoSansCJK-Black.ttc"
S = "/usr/share/fonts/opentype/noto/NotoSerifCJK-Bold.ttc"
def text(d, xy, s, size, fnt=F, sq=1.0, stencil=True):
    f = ImageFont.truetype(fnt, size, index=0)
    b = f.getbbox(s)
    t = Image.new("L", (b[2] - b[0] + 8, b[3] - b[1] + 8), 0)
    ImageDraw.Draw(t).text((4 - b[0], 4 - b[1]), s, font=f, fill=255)
    if sq != 1: t = t.resize((int(t.width * sq), t.height), Image.LANCZOS)
    d.bitmap((int(xy[0] - t.width / 2), int(xy[1] - t.height / 2)), t, fill=255)
def worn(im, amt, seed):
    random.seed(seed)
    n = Image.new("L", (96, 96)); n.putdata([random.randint(0, 255) for _ in range(96 * 96)])
    n = n.resize(im.size, Image.BICUBIC).filter(ImageFilter.GaussianBlur(2)).point(lambda v: 255 if v > 255 * amt else 60)
    return ImageChops.multiply(im, n).filter(ImageFilter.GaussianBlur(0.8))
def save(name, r, g=None):
    z = Image.new("L", r.size, 0)
    Image.merge("RGB", (r, g or z, z)).save("masks/" + name)
import os; os.makedirs("masks", exist_ok=True)
def cv(w, h): im = Image.new("L", (w, h), 0); return im, ImageDraw.Draw(im)
# jerrycan: 1.0 x 1.2 studs
r, d = cv(1000, 1200); g, e = cv(1000, 1200)
text(d, (500, 470), "ガソリン", 190); text(d, (500, 690), "20L", 170); text(e, (500, 900), "火気厳禁", 130)
save("cargo_jerry.png", worn(r, .24, 3), worn(g, .24, 4))
# spirit tin paper: 0.62 x 1.15
r, d = cv(620, 1150); g, e = cv(620, 1150)
for i, c in enumerate("穢油封印"): text(d, (310, 230 + i * 215), c, 205, S)
e.rectangle((60, 60, 560, 1090), outline=255, width=12); e.ellipse((225, 925, 395, 1095), outline=255, width=14); text(e, (310, 1010), "封", 100, S)
save("cargo_spirit.png", worn(r, .12, 5), worn(g, .2, 6))
# toolbox front: 1.6 x 0.5
r, d = cv(1600, 500)
text(d, (560, 190), "車両整備", 180); text(d, (560, 380), "TOOL SET  No.4", 96); d.rectangle((1130, 110, 1440, 390), outline=255, width=16); text(d, (1285, 250), "工具", 128)
save("cargo_tool.png", worn(r, .24, 7))
# plate: 2.2 x 1.2
r, d = cv(1100, 600)
text(d, (400, 250), "防弾鋼板", 130); text(d, (400, 390), "t 12  /  84 kg", 66)
save("cargo_plate.png", worn(r, .3, 8))

# road-safety charm, as sold at every shrine: 0.62 x 1.15
r, d = cv(620, 1150); g, e = cv(620, 1150)
for i, c in enumerate("交通安全"): text(d, (310, 230 + i * 215), c, 205, S)
e.rectangle((60, 60, 560, 1090), outline=255, width=12); e.rectangle((235, 935, 385, 1085), outline=255, width=14); text(e, (310, 1010), "守", 104, S)
save("cargo_safe.png", worn(r, .10, 9), worn(g, .18, 10))

r, d = cv(1000, 620); g, e = cv(1000, 620)
text(d, (500, 190), "車両用蓄電池", 120); text(d, (380, 340), "24V  120Ah", 92); e.rectangle((700, 285, 930, 400), outline=255, width=12); text(e, (815, 342), "硫酸", 84)
text(e, (100, 480), "+", 150); text(d, (900, 480), "-", 150)
save("cargo_batt.png", worn(r, .16, 11), worn(g, .16, 12))
