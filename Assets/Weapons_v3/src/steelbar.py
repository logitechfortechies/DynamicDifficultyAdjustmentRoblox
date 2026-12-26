# steelbar - the wrecking bar (Japanese "baaru") in the house style (Dec 24 2026): forged black steel, bright worn claws.
import jp3, crowbar3
CNAME = "Crowbar"
MAP = {"paint_red_chipped": "jp_forged", "steel": "jp_bright", "fabric_black": "fabric_black"}


def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    G["KINDS"]["jp_forged"] = dict(base=(0.034, 0.036, 0.040), wear=(0.38, 0.38, 0.39), metal=1, rough=0.52, edge=1.0, scratch=0.8, patch=1.1, mottle=0.5)
    with jp3.restyle(G, MAP): return crowbar3.build(G, finish=finish, bake=bake, size=size, sub=sub)
