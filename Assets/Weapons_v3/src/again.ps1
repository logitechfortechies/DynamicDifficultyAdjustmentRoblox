$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
foreach($m in 'kanabo','gustaf'){ & $b -b --factory-startup --python bg3.py -- $m finish 2048 'left34' *> "$p\$m.log"; $j=Get-Content "$p\${m}_finish.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) $m again ok=$($j.ok)" | Add-Content "$p\queue5.txt" }
