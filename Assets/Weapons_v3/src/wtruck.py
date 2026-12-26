# wtruck - the six-wheel truck, burnt out (see truck6)
import truck6
CNAME = "WreckTruck"
def build(G, finish=False, bake=True, size=2048, sub="Weapons_v3"):
    return truck6.build(G, finish, bake, size, sub, wreck=True, cname=CNAME)
