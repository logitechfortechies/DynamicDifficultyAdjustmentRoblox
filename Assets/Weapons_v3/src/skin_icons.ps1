# Render the 512x320 case / armory icon for finished skins (Assets\Skins\<skin>\<skin>.blend -> Assets\Skins\icons\<skin>.png)
param([string]$only = "")
$blender = "D:\SteamLibrary\steamapps\common\Blender\blender.exe"
$src = "C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3\src"
$root = "C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins"
$cname = @{ "USP" = "USP"; "Marakov" = "Marakov"; "SMG" = "SMG"; "Judge" = "Judge"; "Rifle" = "HuntingRifle"; "Shotgun" = "PumpShotgun"; "M4" = "M4"; "Magnum" = "Magnum" }
foreach ($s in $only.Split(",")) {
    $gun = $s.Split("_")[1]
    $b = "$root\$s\$s.blend"
    if (-not (Test-Path $b)) { "$s  no blend"; continue }
    $r = & $blender -b $b --python "$src\icon3.py" -- $cname[$gun] "$root\icons\$s.png" 48 2>&1 | Select-String "ICON3_DONE|Traceback"
    "$s  $r"
}
"ICONS_DONE"
