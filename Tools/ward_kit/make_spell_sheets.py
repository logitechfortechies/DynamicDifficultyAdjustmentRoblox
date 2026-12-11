# make_spell_sheets.py — Build labeled high-res contact sheets of all 17 High-Poly Spells
import json
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = r"C:\Users\ACER\Documents\TheLastNoobian"
HQ = os.path.join(ROOT, "Assets", "Spells_HQ")
PREV = os.path.join(HQ, "preview")
MAN = os.path.join(HQ, "manifest")

FONT_PATH = r"C:\Windows\Fonts\segoeuib.ttf"


def get_font(sz):
    for p in (FONT_PATH, r"C:\Windows\Fonts\arialbd.ttf"):
        if os.path.isfile(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default()


def make_sheet(out_name, title, items, cols=4, cell_w=640, cell_h=520):
    rows = (len(items) + cols - 1) // cols
    pad = 18
    hdr = 64
    W = cols * cell_w + (cols + 1) * pad
    H = hdr + rows * cell_h + (rows + 1) * pad
    canvas = Image.new("RGB", (W, H), (14, 16, 22))
    draw = ImageDraw.Draw(canvas)
    f_title = get_font(30)
    f_name = get_font(22)
    f_meta = get_font(15)

    draw.text((pad, 16), title, fill=(238, 226, 200), font=f_title)

    for idx, (stem, label, sub) in enumerate(items):
        r, c = divmod(idx, cols)
        x = pad + c * (cell_w + pad)
        y = hdr + pad + r * (cell_h + pad)
        p_img = os.path.join(PREV, f"{stem}.png")
        p_man = os.path.join(MAN, f"{stem}.json")
        if os.path.isfile(p_img):
            im = Image.open(p_img).convert("RGB").resize((cell_w, cell_h), Image.Resampling.LANCZOS)
            canvas.paste(im, (x, y))
        else:
            draw.rectangle((x, y, x + cell_w, y + cell_h), fill=(26, 28, 36))

        tris_txt = ""
        if os.path.isfile(p_man):
            with open(p_man, "r", encoding="utf-8") as f:
                m = json.load(f)
            tris_txt = f"{m['total_tris']:,} tris  |  {len(m['parts'])} parts"

        # Bottom label strip
        bar_h = 56
        draw.rectangle((x, y + cell_h - bar_h, x + cell_w, y + cell_h), fill=(10, 12, 17))
        draw.rectangle((x, y, x + cell_w, y + cell_h), outline=(62, 68, 82), width=2)
        draw.text((x + 12, y + cell_h - bar_h + 6), f"{label}  ({stem})", fill=(244, 232, 206), font=f_name)
        draw.text((x + 12, y + cell_h - 22), f"{sub}   •   {tris_txt}", fill=(156, 172, 194), font=f_meta)

    out_path = os.path.join(PREV, out_name)
    canvas.save(out_path)
    print("SHEET_SAVED:", out_path)


if __name__ == "__main__":
    make_sheet(
        "sheet_01_reworked_base_7.png",
        "THE LAST NOOBIAN — 7 REWORKED HIGH-POLY BASE SPELLS (CYCLES PBR)",
        [
            ("SK_Ofuda",     "OFUDA",     "Sacred Calligraphy Talisman"),
            ("SK_Ibara",     "IBARA",     "Wood · Gnarled Briar Snare"),
            ("SK_Shimenawa", "KEKKAI",    "Earth · Braided Ward + Seiman Seal"),
            ("SK_Onibi",     "ONIBI",     "Fire · Spirit Lantern Ghost-Fire"),
            ("SK_Kodama",    "KODAMA",    "Wood · Eerie Shrine Tree Spirit"),
            ("SK_Ishigaki",  "ISHIGAKI",  "Earth · Battered Castle Granite Wall"),
            ("SK_Iwanami",   "IWANAMI",   "Earth · Basalt Spikes + Asphalt Crater"),
        ],
        cols=4,
    )
    make_sheet(
        "sheet_02_new_water_metal_8.png",
        "THE LAST NOOBIAN — 8 NEW WATER & METAL SPELLS (GOGYO EXPANSION)",
        [
            ("SK_Kiri",        "KIRI (WATER)",        "Rare · Verdigris Bronze Censer + Mist"),
            ("SK_Hisame",      "HISAME (WATER)",      "Rare · Frost Halo + Black-Ice Volley"),
            ("SK_Suikyo",      "SUIKYO (WATER)",      "Epic · Obsidian Mirror Pool + Spirit"),
            ("SK_Mizuchi",     "MIZUCHI (WATER ULT)", "Legendary · Coiling River Dragon"),
            ("SK_Yaiba",       "YAIBA (METAL)",       "Rare · 4 Forged Damascus Kunai Fan"),
            ("SK_Inazuma",     "INAZUMA (METAL)",     "Epic · Brass Vajra Lightning Rod"),
            ("SK_Kanashibari", "KANASHIBARI (METAL)", "Epic · Forged Chains + Shrine Padlock"),
            ("SK_Futsunushi",  "FUTSUNUSHI (METAL ULT)", "Legendary · Obsidian-Gold Odachi"),
        ],
        cols=4,
    )
    make_sheet(
        "sheet_03_new_forbidden_2.png",
        "THE LAST NOOBIAN — 2 MYTHIC FORBIDDEN KEGARE SPELLS",
        [
            ("SK_YomiBaku",  "YOMI-BAKU (FORBIDDEN)",  "Mythic · Curse Seal + Oni Skull + Amethyst"),
            ("SK_Shikigami", "SHIKIGAMI (FORBIDDEN)",  "Mythic · Yatagarasu Origami Crow"),
        ],
        cols=2, cell_w=820, cell_h=660,
    )
