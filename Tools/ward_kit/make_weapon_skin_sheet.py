# make_weapon_skin_sheet.py — Builds a labeled contact sheet of all 14 high-poly weapon skin renders
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
PREV = os.path.join(ROOT, "Assets", "WeaponSkins_HQ", "preview")

ITEMS = [
    ("WS_Marakov_NightOps",    "MARAKOV · JGSDF NIGHT OPS",      "MIL-SPEC",   (75, 105, 255)),
    ("WS_SMG_Hazard",          "UZI · HOSHIZORA HAZARD",         "MIL-SPEC",   (75, 105, 255)),
    ("WS_Judge_SakuraBrass",   "JUDGE .410 · SAKURA BRASS",      "MIL-SPEC",   (75, 105, 255)),
    ("WS_Rifle_CedarStalker",  "RIFLE · CEDAR STALKER",          "MIL-SPEC",   (75, 105, 255)),
    ("WS_USP_Printstream",     "USP · PRINTSTREAM IVORY",        "RESTRICTED", (136, 71, 255)),
    ("WS_Shotgun_Damascus",    "SHOTGUN · KUROGANE DAMASCUS",    "RESTRICTED", (136, 71, 255)),
    ("WS_M4_KitsuneAzure",     "M4 · KITSUNE AZURE",             "RESTRICTED", (136, 71, 255)),
    ("WS_Magnum_Raijin",       "MAGNUM .44 · RAIJIN THUNDER",    "CLASSIFIED", (211, 44, 230)),
    ("WS_SMG_YomiCrimson",     "UZI · YOMI CRIMSON",             "CLASSIFIED", (211, 44, 230)),
    ("WS_Rifle_HisameFrost",   "RIFLE · HISAME FROSTBITE",       "CLASSIFIED", (211, 44, 230)),
    ("WS_Shotgun_Kagutsuchi",  "SHOTGUN · KAGUTSUCHI DRAGON",    "COVERT",     (235, 75, 75)),
    ("WS_M4_OniShogun",        "M4 · ONI SHOGUN",                "COVERT",     (235, 75, 75)),
    ("WS_Magnum_Amaterasu",    "★ MAGNUM · AMATERASU SOVEREIGN", "MYTHIC ★",   (255, 215, 0)),
    ("WS_M4_Futsunushi",       "★ M4 · FUTSUNUSHI ASTRAL",       "MYTHIC ★",   (255, 215, 0)),
]

cw, ch = 460, 320
cols = 4
rows = (len(ITEMS) + cols - 1) // cols
pad = 18
W = pad + cols * (cw + pad)
H = 74 + rows * (ch + pad)
sheet = Image.new("RGB", (W, H), (14, 16, 21))
draw = ImageDraw.Draw(sheet)

try:
    f_title = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 28)
    f_name = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 16)
    f_rar = ImageFont.truetype(r"C:\Windows\Fonts\segoeuib.ttf", 13)
except Exception:
    f_title = f_name = f_rar = ImageFont.load_default()

draw.text((pad, 20), "THE LAST NOOBIAN  ·  SHIMOKAWA RELIQUARY  ·  14 HIGH-POLY WEAPON SKINS", fill=(235, 226, 210), font=f_title)

for idx, (sid, title, rar, col) in enumerate(ITEMS):
    r, c = divmod(idx, cols)
    x = pad + c * (cw + pad)
    y = 70 + r * (ch + pad)
    draw.rectangle([x, y, x + cw, y + ch], fill=(22, 25, 32), outline=(58, 62, 72), width=2)
    draw.rectangle([x, y + ch - 52, x + cw, y + ch], fill=(16, 18, 24))
    draw.rectangle([x, y + ch - 52, x + cw, y + ch - 47], fill=col)

    p = os.path.join(PREV, f"{sid}.png")
    if os.path.exists(p):
        im = Image.open(p).convert("RGBA")
        im.thumbnail((cw - 16, ch - 62), Image.Resampling.LANCZOS)
        ox = x + (cw - im.width) // 2
        oy = y + ((ch - 52) - im.height) // 2
        sheet.paste(im, (ox, oy), im)
    draw.text((x + 12, y + ch - 42), title, fill=(240, 236, 228), font=f_name)
    draw.text((x + 12, y + ch - 21), rar, fill=col, font=f_rar)

out = os.path.join(PREV, "sheet_weapon_skins.png")
sheet.save(out)
print("SHEET_SAVED:", out)
