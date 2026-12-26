# makarov - the Makarov PM in the house style (Dec 24 2026): marakov3's shape, shared finishes, real slide marking.
import jp3, marakov3
CNAME = "Marakov"
MAP = {"blued_deep": "jp_slide", "steel": "jp_bright", "bakelite_red": "jp_brown", "brass": "jp_brass", "copper": "jp_brass", "polished": "jp_bright"}


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    marakov3.TEXT = "9x18  PM   BH 4407"
    with jp3.restyle(G, MAP): return marakov3.build(G, finish=finish, bake=bake, size=size, sub=sub)
