import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"

def get_font(sz):
    for p in (r"C:\Windows\Fonts\segoeuib.ttf", r"C:\Windows\Fonts\arialbd.ttf"):
        if os.path.isfile(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()

def build_sheet(out_path, title, items, cols, cw=480, ch=320, bg=(14, 16, 22)):
    rows = (len(items) + cols - 1) // cols
    pad = 16
    hdr = 68
    W = pad + cols * (cw + pad)
    H = hdr + rows * (ch + pad) + pad
    sheet = Image.new("RGB", (W, H), bg)
    draw = ImageDraw.Draw(sheet)
    f_title = get_font(28)
    f_name = get_font(16)
    f_sub = get_font(13)

    draw.text((pad, 18), title, fill=(240, 230, 210), font=f_title)
    bar_h = 52
    for idx, (img_path, label, sub, accent) in enumerate(items):
        r, c = divmod(idx, cols)
        x = pad + c * (cw + pad)
        y = hdr + r * (ch + pad)
        draw.rectangle([x, y, x + cw, y + ch], fill=(22, 25, 32), outline=(58, 62, 74), width=2)
        if os.path.isfile(img_path):
            im = Image.open(img_path).convert("RGBA")
            im.thumbnail((cw - 14, ch - bar_h - 12), Image.Resampling.LANCZOS)
            ox = x + (cw - im.width) // 2
            oy = y + ((ch - bar_h) - im.height) // 2
            sheet.paste(im, (ox, oy), im)
        draw.rectangle([x, y + ch - bar_h, x + cw, y + ch], fill=(15, 17, 23))
        draw.rectangle([x, y + ch - bar_h, x + cw, y + ch - bar_h + 4], fill=accent)
        draw.text((x + 12, y + ch - bar_h + 9), label, fill=(242, 236, 226), font=f_name)
        draw.text((x + 12, y + ch - 21), sub, fill=accent, font=f_sub)

    sheet.save(out_path, optimize=True)
    print(f"SAVED {out_path} ({W}x{H}, {os.path.getsize(out_path)/1024:.0f} KB)")

# 1. All 11 rebuilt v3 weapons (8 firearms + 3 melees)
W3 = os.path.join(ROOT, "Assets", "Weapons_v3", "preview")
weapons_v3 = [
    (os.path.join(W3, "M4_side.png"),           "M4 CARBINE",        "ASSAULT RIFLE · v3 PBR",   (235, 185, 90)),
    (os.path.join(W3, "HuntingRifle_side.png"), "HUNTING RIFLE",     "BOLT-ACTION · v3 PBR",     (235, 185, 90)),
    (os.path.join(W3, "PumpShotgun_side.png"),  "PUMP SHOTGUN",      "12-GAUGE · v3 PBR",        (235, 185, 90)),
    (os.path.join(W3, "SMG_side.png"),          "MICRO UZI SMG",     "SUBMACHINE GUN · v3 PBR",  (235, 185, 90)),
    (os.path.join(W3, "Magnum_geo_side.png"),   ".44 MAGNUM",        "REVOLVER · v3 PBR",        (210, 145, 95)),
    (os.path.join(W3, "Judge_side.png"),        "JUDGE .410",        "SHOT-REVOLVER · v3 PBR",   (210, 145, 95)),
    (os.path.join(W3, "USP_side.png"),          "USP .45 TACTICAL",  "SIDEARM · v3 PBR",         (210, 145, 95)),
    (os.path.join(W3, "Marakov_side.png"),      "MAKAROV PM",        "SIDEARM · v3 PBR",         (210, 145, 95)),
    (os.path.join(W3, "BowieKnife_side.png"),   "COMBAT BOWIE KNIFE","MELEE · v3 PBR",           (140, 200, 235)),
    (os.path.join(W3, "FireAxe_side.png"),      "FIRE AXE",          "MELEE · v3 PBR",           (140, 200, 235)),
    (os.path.join(W3, "Crowbar_side.png"),      "HEAVY CROWBAR",     "MELEE · v3 PBR",           (140, 200, 235)),
]
build_sheet(
    os.path.join(W3, "sheet_weapons_v3.png"),
    "THE LAST NOOBIAN  ·  REBUILT v3 WEAPON ARSENAL (8 FIREARMS + 3 MELEES)",
    weapons_v3, cols=4, cw=460, ch=300
)

# 2. All 16 rebuilt v3 firearm skins
skins_v3 = [
    ("Marakov_WS_Marakov_NightOps_side.png",         "MAKAROV · JGSDF NIGHT OPS",      "MIL-SPEC",   (85, 130, 255)),
    ("SMG_WS_SMG_Hazard_side.png",                   "UZI · HOSHIZORA HAZARD",         "MIL-SPEC",   (85, 130, 255)),
    ("Judge_WS_Judge_SakuraBrass_side.png",          "JUDGE .410 · SAKURA BRASS",      "MIL-SPEC",   (85, 130, 255)),
    ("HuntingRifle_WS_Rifle_CedarStalker_side.png",  "RIFLE · CEDAR STALKER",          "MIL-SPEC",   (85, 130, 255)),
    ("USP_WS_USP_Printstream_side.png",              "USP · PRINTSTREAM IVORY",        "RESTRICTED", (148, 92, 255)),
    ("PumpShotgun_WS_Shotgun_Damascus_side.png",     "SHOTGUN · KUROGANE DAMASCUS",    "RESTRICTED", (148, 92, 255)),
    ("M4_WS_M4_KitsuneAzure_side.png",               "M4 · KITSUNE AZURE",             "RESTRICTED", (148, 92, 255)),
    ("PumpShotgun_WS_Shotgun_Hanafubuki_side.png",   "SHOTGUN · HANAFUBUKI SAKURA",    "CLASSIFIED", (220, 80, 235)),
    ("Magnum_WS_Magnum_Raijin_side.png",             "MAGNUM .44 · RAIJIN THUNDER",    "CLASSIFIED", (220, 80, 235)),
    ("SMG_WS_SMG_YomiCrimson_side.png",              "UZI · YOMI CRIMSON",             "CLASSIFIED", (220, 80, 235)),
    ("HuntingRifle_WS_Rifle_HisameFrost_side.png",   "RIFLE · HISAME FROSTBITE",       "CLASSIFIED", (220, 80, 235)),
    ("M4_WS_M4_Tenku_side.png",                      "M4 · TENKŪ CELESTIAL",           "COVERT",     (240, 85, 85)),
    ("PumpShotgun_WS_Shotgun_Kagutsuchi_side.png",   "SHOTGUN · KAGUTSUCHI DRAGON",    "COVERT",     (240, 85, 85)),
    ("M4_WS_M4_OniShogun_side.png",                  "M4 · ONI SHOGUN",                "COVERT",     (240, 85, 85)),
    ("Magnum_WS_Magnum_Amaterasu_side.png",          "MAGNUM · AMATERASU SOVEREIGN",   "MYTHIC",     (255, 215, 60)),
    ("M4_WS_M4_Futsunushi_side.png",                 "M4 · FUTSUNUSHI ASTRAL",         "MYTHIC",     (255, 215, 60)),
]
build_sheet(
    os.path.join(W3, "sheet_skins_v3.png"),
    "THE LAST NOOBIAN  ·  REBUILT v3 WEAPON SKINS (16 PBR SKINS)",
    [(os.path.join(W3, fn), nm, rar, col) for fn, nm, rar, col in skins_v3],
    cols=4, cw=460, ch=300
)

# 3. All 15 Dec 19 glow-rebaked & remade spells
SP = os.path.join(ROOT, "Assets", "Spells_HQ", "preview")
spells_glow = [
    ("SK_Amaterasu_glow.png",   "AMATERASU (REMADE)",    "MYTHIC FORBIDDEN · Yata no Kagami", (255, 200, 60)),
    ("SK_Tsukuyomi_glow.png",   "TSUKUYOMI (REMADE)",    "MYTHIC FORBIDDEN · Blood Moon",     (240, 70, 75)),
    ("SK_YomiBaku_glow.png",    "YOMI-BAKU",             "MYTHIC FORBIDDEN · Kegare Skull",   (185, 100, 255)),
    ("SK_Shikigami_glow.png",   "SHIKIGAMI",             "MYTHIC FORBIDDEN · Yatagarasu",     (245, 160, 70)),
    ("SK_Futsunushi_glow.png",  "FUTSUNUSHI (ULT)",      "COVERT METAL · Obsidian Odachi",    (245, 190, 75)),
    ("SK_Mizuchi_glow.png",     "MIZUCHI (ULT)",         "COVERT WATER · River Dragon",       (100, 215, 255)),
    ("SK_Onibi_glow.png",       "ONIBI",                 "FIRE · Foxfire Spirit Lantern",     (90, 195, 255)),
    ("SK_Kodama_glow.png",      "KODAMA",                "WOOD · Jade Shrine Tree Spirit",    (75, 235, 145)),
    ("SK_Iwanami_glow.png",     "IWANAMI",               "EARTH · Magma Basalt Spikes",       (250, 125, 45)),
    ("SK_Kiri_glow.png",        "KIRI",                  "WATER · Verdigris Mist Censer",     (95, 195, 225)),
    ("SK_Hisame_glow.png",      "HISAME",                "WATER · Black-Ice Frost Halo",      (85, 180, 255)),
    ("SK_Suikyo_glow.png",      "SUIKYO",                "WATER · Obsidian Mirror Pool",      (85, 185, 245)),
    ("SK_Yaiba_glow.png",       "YAIBA",                 "METAL · Forged Damascus Kunai",     (245, 185, 70)),
    ("SK_Inazuma_glow.png",     "INAZUMA",               "METAL · Brass Vajra Lightning",     (95, 200, 255)),
    ("SK_Kanashibari_glow.png", "KANASHIBARI",           "METAL · Cursed Binding Chains",     (235, 75, 75)),
]
build_sheet(
    os.path.join(SP, "sheet_spells_glow_v2.png"),
    "THE LAST NOOBIAN  ·  ONMYODO SPELLS (DEC 19 EMISSIVE REBAKE & FORBIDDEN REMAKES)",
    [(os.path.join(SP, fn), nm, sub, col) for fn, nm, sub, col in spells_glow],
    cols=5, cw=420, ch=360
)
