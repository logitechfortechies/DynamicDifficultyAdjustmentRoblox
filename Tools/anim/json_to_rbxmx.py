# json_to_rbxmx.py - turn the Blender-built clip JSON into KeyframeSequence .rbxmx files for upload (Dec 15 2026)
#   python json_to_rbxmx.py [src_dir] [out_dir]
# Same layout as clips made in Studio: HumanoidRootPart pose (weight 0) > Torso > Head / arms / legs
# (weight 1, Linear), AuthoredHipHeight 2, footstep KeyframeMarkers on the strike keys.
import json, os, sys, glob
from xml.sax.saxutils import escape

SRC = sys.argv[1] if len(sys.argv) > 1 else r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Animations\src\new"
OUT = sys.argv[2] if len(sys.argv) > 2 else r"C:\Users\ACER\Documents\TheLastNoobian\Assets\Animations\phase2"
os.makedirs(OUT, exist_ok=True)
PRIO = {"Idle": 0, "Movement": 1, "Action": 2, "Action2": 3, "Action3": 4, "Action4": 5, "Core": 1000}
STYLE = {"Linear": 0, "Constant": 1, "Elastic": 2, "Cubic": 3, "Bounce": 4, "CubicV2": 5}
DIRN = {"In": 0, "Out": 1, "InOut": 2}
CHILDREN = ["Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg"]
ref = [0]

def rid():
    ref[0] += 1
    return "RBX%d" % ref[0]

def num(v):
    s = repr(float(v))
    return "0" if s in ("0.0", "-0.0") else s

def cframe(c):
    names = ["X", "Y", "Z", "R00", "R01", "R02", "R10", "R11", "R12", "R20", "R21", "R22"]
    return "<CoordinateFrame name=\"CFrame\">" + "".join("<%s>%s</%s>" % (n, num(v), n) for n, v in zip(names, c)) + "</CoordinateFrame>"

IDENT = [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1]

def pose(name, pd, weight, inner=""):
    return ('<Item class="Pose" referent="%s"><Properties>%s<token name="EasingDirection">%d</token>'
            '<token name="EasingStyle">%d</token><float name="MaskWeight">0</float><string name="Name">%s</string>'
            '<float name="Weight">%s</float></Properties>%s</Item>') % (
        rid(), cframe(pd["c"] if pd else IDENT), DIRN.get((pd or {}).get("ed", "In"), 0),
        STYLE.get((pd or {}).get("es", "Linear"), 0), escape(name), num(weight), inner)

made = []
for fn in sorted(glob.glob(os.path.join(SRC, "*.json"))):
    clip = json.load(open(fn, encoding="utf-8"))
    ref[0] = 0
    parts = ['<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
             'xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4"><External>null</External><External>nil</External>',
             '<Item class="KeyframeSequence" referent="%s"><Properties><float name="AuthoredHipHeight">2</float>'
             '<bool name="Loop">%s</bool><string name="Name">%s</string><token name="Priority">%d</token></Properties>' % (
                 rid(), "true" if clip["loop"] else "false", escape(clip["name"]), PRIO[clip["priority"]])]
    for k in clip["keys"]:
        p = k["p"]
        kids = "".join(pose(c, p[c], p[c].get("w", 1)) for c in CHILDREN if c in p)
        torso = pose("Torso", p.get("Torso"), 1 if "Torso" in p else 0, kids)
        root = pose("HumanoidRootPart", None, 0, torso)
        marks = "".join('<Item class="KeyframeMarker" referent="%s"><Properties><string name="Name">%s</string>'
                        '<string name="Value">%s</string></Properties></Item>' % (rid(), escape(m["name"]), escape(m["value"]))
                        for m in k.get("m", []))
        parts.append('<Item class="Keyframe" referent="%s"><Properties><string name="Name">Keyframe</string>'
                     '<float name="Time">%s</float></Properties>%s%s</Item>' % (rid(), num(k["t"]), root, marks))
    parts.append("</Item></roblox>")
    out = os.path.join(OUT, os.path.basename(fn)[:-5] + ".rbxmx")
    with open(out, "w", encoding="utf-8") as fh:
        fh.write("".join(parts))
    made.append((os.path.basename(out), len(clip["keys"]), sum(len(k.get("m", [])) for k in clip["keys"]), os.path.getsize(out)))
for m in made:
    print("%-46s keys %2d steps %d  %6d bytes" % m)
print("RBXMX_DONE", len(made))
