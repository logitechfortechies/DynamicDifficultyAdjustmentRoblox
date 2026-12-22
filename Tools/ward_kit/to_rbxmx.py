# to_rbxmx.py out.rbxmx a.lua b.lua ... : packs lua files as ModuleScripts (named after the file) into one model file for upload
import sys, os
out, files = sys.argv[1], sys.argv[2:]
items = []
for n, p in enumerate(files):
    s = open(p, encoding="utf-8").read().replace("]]>", "]]]]><![CDATA[>")
    items.append('<Item class="ModuleScript" referent="R%d"><Properties><string name="Name">%s</string><ProtectedString name="Source"><![CDATA[%s]]></ProtectedString></Properties></Item>' % (n + 1, os.path.splitext(os.path.basename(p))[0], s))
open(out, "w", encoding="utf-8", newline="\n").write('<roblox version="4"><Item class="Folder" referent="R0"><Properties><string name="Name">Pack</string></Properties>' + "".join(items) + "</Item></roblox>")
print("ok", os.path.getsize(out))
