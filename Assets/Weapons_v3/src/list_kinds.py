import re, os, sys, json
SRC = os.path.dirname(os.path.abspath(__file__))
KN = set(["blued","parker","anodized","steel","stainless","brass","copper","gold","bakelite","polymer","polymer_tan","polymer_od","polymer_mag","rubber","walnut","wood_pale","dark","paint_white","paint_red","paint_red_worn","paint_od","paint_yellow","fabric","fabric_black","leather","glass_dark","plastic_white","plastic_red","plastic_green",
          "nitride","blued_deep","satin","polished","case_hard","tin_gold","polymer_blk","grip_stipple","cerakote_fde","cerakote_grey","cerakote_od","anodized_blk","walnut_fig","rosewood","ebony","bakelite_red","rubber_hogue","shell_red"])
out = {}
for f in sorted(os.listdir(SRC)):
    if not f.endswith("3.py") or f in ("bg3.py", "env3.py", "run3.py", "kit3.py"): continue
    t = open(os.path.join(SRC, f), encoding="utf-8").read()
    found = {}
    for s in re.findall(r'"([a-z_]+)"', t):
        if s in KN: found[s] = found.get(s, 0) + 1
    # group -> prefixes
    g = re.search(r'groups\s*=\s*(\{.*?\})\s*\n', t, re.S)
    out[f] = {"kinds": found, "groups": g.group(1)[:600] if g else None}
print(json.dumps(out, indent=1))
