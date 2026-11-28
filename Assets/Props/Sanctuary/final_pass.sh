#!/bin/bash
# Re-export every asset with the orientation marker (bakes reused unless listed in REBAKE),
# regenerate the manifest, and zip the pack for delivery.
cd "$(dirname "$0")"
REBAKE="Dragon_Pillar"
NAMES=$(python3 - <<'EOF'
import sys, os
sys.path[:0] = [".", "assets"]
import build
print(" ".join(build.registry()))
EOF
)
for n in $NAMES; do
  if [[ " $REBAKE " == *" $n "* ]]; then
    timeout 900 python3 build.py "$n" --samples 12 --angle -25,12 2>&1 | grep -E "tris|Error|Traceback"
  else
    timeout 600 python3 build.py "$n" --no-preview --reuse-bake 2>&1 | grep -E "tris|Error|Traceback"
  fi
done
python3 tools/make_manifest.py
rm -f out/TLN_Sanctuary_pack.zip
zip -qr out/TLN_Sanctuary_pack.zip README.md kit.py build.py texgen.py foliage_tex.py conifer_tex.py mood_scene.py final_pass.sh \
  assets/*.py roblox tools out/fbx out/tex out/tex_assets out/preview -x "*/__pycache__/*"
ls -la out/TLN_Sanctuary_pack.zip
