# Rebake the glow parts of every HQ spell (spell_glow.py), one background Blender each.
param([string]$only = "")
$blender = "D:\SteamLibrary\steamapps\common\Blender\blender.exe"
$wk = "C:\Users\ACER\Documents\TheLastNoobian\Tools\ward_kit"
$all = @("SK_Ofuda","SK_Ibara","SK_Shimenawa","SK_Onibi","SK_Kodama","SK_Ishigaki","SK_Iwanami","SK_Kiri","SK_Hisame","SK_Suikyo",
         "SK_Mizuchi","SK_Yaiba","SK_Inazuma","SK_Kanashibari","SK_Futsunushi","SK_YomiBaku","SK_Shikigami")
if ($only -ne "") { $all = $only.Split(",") }
foreach ($s in $all) {
    $t = Get-Date
    $r = & $blender -b --factory-startup --python "$wk\spell_glow.py" -- $s 1024 2>&1 | Select-String "GLOW_RESULT|Traceback"
    $line = if ($r) { ($r | Select-Object -First 1).Line } else { "no result" }
    $parts = if ($line -match '"glow_parts": \[([^\]]*)\]') { $Matches[1] } else { "" }
    $ok = if ($line -match '"ok": true') { "ok" } else { "FAILED" }
    "{0}  {1}  [{2}]  {3:N0}s" -f $s, $ok, $parts, ((Get-Date) - $t).TotalSeconds
}
"GLOW_BATCH_DONE"
