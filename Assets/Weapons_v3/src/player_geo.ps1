$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
Set-Location "$w\src"
foreach($m in 'ak12p','qbz191p','stv215p'){ & $b -b --factory-startup --python bg3.py -- $m geo 2048 'right34,side' *> "$p\$m.log"; $j=Get-Content "$p\${m}_geo.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) geo $m ok=$($j.ok)" | Add-Content "$p\player.txt" }
