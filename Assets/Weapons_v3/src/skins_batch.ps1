# Build every weapon skin (skin3.SKINS) in background Blenders, one after another.
#   powershell -File skins_batch.ps1 geo            # quick Cycles previews of the procedural finishes
#   powershell -File skins_batch.ps1 finish 2048    # bake + FBX + UV check
param([string]$mode = "geo", [string]$size = "2048", [string]$only = "")
$blender = "D:\SteamLibrary\steamapps\common\Blender\blender.exe"
$src = "C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3\src"
$skins = @("WS_USP_Printstream", "WS_Marakov_NightOps", "WS_SMG_Hazard", "WS_Judge_SakuraBrass", "WS_Rifle_CedarStalker",
           "WS_Shotgun_Damascus", "WS_M4_KitsuneAzure", "WS_Magnum_Raijin", "WS_SMG_YomiCrimson", "WS_Rifle_HisameFrost",
           "WS_Shotgun_Kagutsuchi", "WS_M4_OniShogun", "WS_Magnum_Amaterasu", "WS_M4_Futsunushi")
if ($only -ne "") { $skins = $only.Split(",") }
foreach ($s in $skins) {
    $t = Get-Date
    $out = & $blender -b --factory-startup --python "$src\bgskin.py" -- $s $mode $size 2>&1 | Select-String -Pattern "BGSKIN_RESULT"
    $line = if ($out) { $out.Line } else { "no result" }
    $ok = if ($line -match '"ok": true') { "ok" } else { "FAILED" }
    $uv = if ($line -match '"uv_match": (true|false)') { "uv_match=" + $Matches[1] } else { "" }
    "{0}  {1}  {2}  {3:N0}s" -f $s, $ok, $uv, ((Get-Date) - $t).TotalSeconds
}
"BATCH_DONE"
