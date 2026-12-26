# icons for the three heavy weapons and their ammo, after icons_all.ps1
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
New-Item -ItemType Directory -Force "$w\icons" | Out-Null; Set-Location "$w\src"
foreach($k in 'M95','Gustaf','Kanabo'){ & $b -b "$w\blend\$k.blend" --python "$w\src\icon3.py" -- $k "$w\icons\$k.png" 48 *> "$p\icon2_$k.log" }
$env:ICON_ONLY='Magazine,Mag,Rounds'; & $b -b "$w\blend\M95.blend" --python "$w\src\icon3.py" -- M95 "$w\icons\Ammo50.png" 48 *> "$p\icon2_a.log"
$env:ICON_ONLY='Round'; & $b -b "$w\blend\Gustaf.blend" --python "$w\src\icon3.py" -- Gustaf "$w\icons\Round84.png" 48 *> "$p\icon2_r.log"
"DONE" | Set-Content "$p\icons2.txt"
