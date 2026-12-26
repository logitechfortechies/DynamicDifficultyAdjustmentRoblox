# waits for the icons, then bakes the army truck, its wreck and the burnt Humvee
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
for($i=0;$i -lt 2000;$i++){ if((Get-Content "$p\icons.txt" -EA 0 | Select-Object -Last 1) -like 'ICONS_DONE*'){break}; Start-Sleep 4 }
Set-Content "$p\trucks.txt" "start $(Get-Date -Format HH:mm:ss)"
foreach($m in 'wtruck','whmv','truck6'){ & $b -b --factory-startup --python bg3.py -- $m finish 2048 'right34,left34' *> "$p\$m.log"; Add-Content "$p\trucks.txt" "$(Get-Date -Format HH:mm:ss) $m $((Get-Content "$p\${m}_finish.json" -Raw -EA 0) -match '"ok": true')" }
Add-Content "$p\trucks.txt" 'TRUCKS_DONE'
