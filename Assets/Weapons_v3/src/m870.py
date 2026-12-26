# m870 - the Remington 870 in the house style (Dec 24 2026): shotgun3's shape (vent rib, side saddle), shared finishes.
import jp3, shotgun3
CNAME = "PumpShotgun"
MAP = {"blued_deep": "jp_steel", "walnut_fig": "jp_wood", "tin_gold": "jp_bright", "polished": "jp_bright", "steel": "jp_steel", "polymer_blk": "jp_poly",
       "plastic_white": "jp_poly", "paint_red": "jp_red", "brass": "jp_brass"}


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    shotgun3.TEXT = "REMINGTON  870   12 GA"
    with jp3.restyle(G, MAP): return shotgun3.build(G, finish=finish, bake=bake, size=size, sub=sub)
