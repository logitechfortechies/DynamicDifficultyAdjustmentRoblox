$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
Set-Location "$w\src"
Set-Content "$p\player_fin.txt" 'start'
foreach($x in @('ak12p','AK12P','WI_AK12'),@('qbz191p','QBZ191P','WI_QBZ191'),@('stv215p','STV215P','WI_STV215')){ & $b -b --factory-startup --python bg3.py -- $x[0] finish 2048 'right34' *> "$p\$($x[0]).log"; $j=Get-Content "$p\$($x[0])_finish.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) finish $($x[0]) ok=$($j.ok)" | Add-Content "$p\player_fin.txt" }
$env:ICON_ONLY='Receiver,Rail,Bolt,Charge,Port,Handguard,Barrel,Sights,Muzzle,Grip,Stock,Rubber,Mag,Text,Dark'
foreach($x in @('ak12p','AK12P','WI_AK12'),@('qbz191p','QBZ191P','WI_QBZ191'),@('stv215p','STV215P','WI_STV215')){ & $b -b "$w\blend\$($x[1]).blend" --python icon3.py -- $x[1] "$w\icons\$($x[2]).png" 64 *> "$p\icon_$($x[1]).log" }
$env:ICON_ONLY=''
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P1_guns.glb" gun:AK12P gun:QBZ191P gun:STV215P *> "$p\P1.log"
Add-Content "$p\player_fin.txt" ('PACK ' + (Select-String -Path "$p\P1.log" -Pattern 'GLB_RESULT' | % Line))
