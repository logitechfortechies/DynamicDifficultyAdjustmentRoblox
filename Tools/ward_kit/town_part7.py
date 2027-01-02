# town_part7.py (Jan 2 2027) - broken glass: what stays in the frame of each window, and the shards the client throws
def _pane(k, xa, xb, za, zb, y):
    """teeth along all four sides of one pane, a few long ones in the corners"""
    r = k.rnd; w, h = xb - xa, zb - za
    def side(n, at, size):
        for i in range(n):
            a, b = i / n, (i + 1) / n
            if r.random() < 0.16: continue
            d = r.uniform(0.07, 0.20) * size * (1.9 if i in (0, n - 1) else 1.0)
            k.prism("Glass", [at(a, 0), at(b, 0), at(b - (b - a) * r.uniform(0.0, 0.25), d * r.uniform(0.3, 0.7)), at(lerp(a, b, r.uniform(0.25, 0.7)), d)], 'y', y, y + 0.05)
    s = min(w, h)
    side(max(4, int(w / 0.55)), lambda u, d: (xa + u * w, za + d), s)
    side(max(4, int(w / 0.7)), lambda u, d: (xb - u * w, zb - d * 0.8), s)
    side(max(4, int(h / 0.7)), lambda u, d: (xa + d * 0.7, zb - u * h), s)
    side(max(4, int(h / 0.7)), lambda u, d: (xb - d * 0.7, za + u * h), s)

def rim_win():
    k = Kit("TK_RimWin", 71); xa, xb, za, zb = -4.04, 4.04, 3.76, 9.84; w = (xb - xa) / 3
    for i in range(3): _pane(k, xa + w * i + 0.06, xa + w * (i + 1) - 0.06, za, zb, 0.47)
    return k
def rim_winb():
    k = Kit("TK_RimWinB", 72); xa, xb = 1.06, 4.74; m = (xa + xb) / 2
    _pane(k, xa, m - 0.06, 3.56, 10.04, 0.47); _pane(k, m + 0.06, xb, 3.56, 10.04, 0.47)
    _pane(k, -4.74, -2.96, 3.56, 10.04, 0.47); _pane(k, -2.84, -1.06, 3.56, 10.04, 0.47) # behind the boards
    return k
def rim_shop():
    k = Kit("TK_RimShop", 73); w = 5.1 / 2
    for i in range(2):
        a, b = 0.3 + w * i + 0.15, 0.3 + w * (i + 1) - 0.15
        _pane(k, a, b, 1.56, 7.46, 0.47); _pane(k, a, b, 7.74, 9.24, 0.47)
    return k
def rim_balc():
    k = Kit("TK_RimBalcony", 74); _pane(k, 0.4, 4.3, 0.35, 9.25, 0.42); return k
def rim_door():
    k = Kit("TK_RimDoor", 75); _pane(k, -3.3, 3.3, 10.6, 11.4, 0.47); return k

def shard_kit():
    """eight loose shards, one mesh each (the client clones them)"""
    k = Kit("TK_Shards", 76); r = k.rnd
    for i in range(8):
        n = r.choice((3, 4, 4, 5)); a0 = r.uniform(0, 6.28); L = r.uniform(0.35, 0.95)
        pts = []
        for j in range(n):
            a = a0 + 6.283 * (j + r.uniform(-0.28, 0.28)) / n; q = L * r.uniform(0.35, 1.0)
            pts.append((i * 3 - 10.5 + math.cos(a) * q, 1 + math.sin(a) * q * 1.3))
        k.prism("Shard%d" % (i + 1), pts, 'y', -0.025, 0.025)
    return k
PIECES.update(TK_RimWin=rim_win, TK_RimWinB=rim_winb, TK_RimShop=rim_shop, TK_RimBalcony=rim_balc, TK_RimDoor=rim_door, TK_Shards=shard_kit)
