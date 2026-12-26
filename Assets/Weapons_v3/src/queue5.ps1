# the four that failed because of an old jp3.py, after the skin that is running now
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
Set-Location "$w\src"
foreach($m in 'm29','steelbar','makarov','m870'){ Remove-Item "$p\${m}_finish.json" -ErrorAction SilentlyContinue; & $b -b --factory-startup --python bg3.py -- $m finish 2048 'right34,left34,side' *> "$p\$m.log"; $j=Get-Content "$p\${m}_finish.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) $m ok=$($j.ok)" | Add-Content "$p\queue5.txt" }
