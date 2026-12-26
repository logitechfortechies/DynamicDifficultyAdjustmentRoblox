# after queue5: the three new weapons, then the second skin worker
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
Wait-Process -Id 21816 -ErrorAction SilentlyContinue
Set-Location "$w\src"
foreach($m in 'm95','gustaf','kanabo'){ & $b -b --factory-startup --python bg3.py -- $m finish 2048 'right34,left34' *> "$p\$m.log"; $j=Get-Content "$p\${m}_finish.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) $m ok=$($j.ok)" | Add-Content "$p\queue5.txt" }
& "$w\src\skinpool.ps1" -n 2
