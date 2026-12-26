# queue4.ps1 - after the running bakes: the last six weapons, then every skin, one after another, at low priority
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
$t0=(Get-Date).AddMinutes(-15)
for($i=0;$i -lt 3000;$i++){ $f=Get-Item "$p\attach3_finish.json" -ErrorAction SilentlyContinue; if($f -and $f.LastWriteTime -gt $t0){break}; Start-Sleep 3 }
Start-Sleep 4
Set-Location "$w\src"
foreach($m in 'm29','bayonet','jaxe','steelbar','makarov','m870'){ Remove-Item "$p\${m}_finish.json" -ErrorAction SilentlyContinue; & $b -b --factory-startup --python bg3.py -- $m finish 2048 'right34,left34,side' *> "$p\$m.log"; "$(Get-Date -f HH:mm:ss) $m" | Add-Content "$p\queue4.txt" }
$skins='WS_PM9_Kamaitachi','WS_PM9_Tanuki','WS_SMG_Hazard','WS_SMG_YomiCrimson','WS_SFP9_Karasu','WS_SFP9_Hagoromo','WS_USP_Printstream','WS_Miroku_Kintsugi','WS_Miroku_Tsuchigumo','WS_Judge_SakuraBrass','WS_M1500_Yamabiko','WS_M1500_Okuri','WS_Rifle_CedarStalker','WS_Rifle_HisameFrost','WS_Type20_Homeland','WS_Type20_Shuten','WS_Shovel_Kappa','WS_Shovel_Daikoku','WS_M4_KitsuneAzure','WS_M4_OniShogun','WS_M4_Futsunushi','WS_M4_Tenku','WS_Marakov_NightOps','WS_Magnum_Raijin','WS_Magnum_Amaterasu','WS_Shotgun_Damascus','WS_Shotgun_Kagutsuchi','WS_Shotgun_Hanafubuki','WS_ASVAL_Yomotsu','WS_ASVAL_Kagura','WS_Minigun_Raitaro','WS_Minigun_Gashadokuro','WS_Katana_Muramasa','WS_Katana_Kusanagi'
foreach($s in $skins){ & $b -b --factory-startup --python bgskin.py -- $s finish 2048 *> "$p\skin_$s.log"; $j=Get-Content "$p\skin_${s}_finish.json" -Raw | ConvertFrom-Json; "$(Get-Date -f HH:mm:ss) $s ok=$($j.ok) uv=$($j.uv_match) s=$($j.s)" | Add-Content "$p\queue4.txt" }
'QUEUE_DONE' | Add-Content "$p\queue4.txt"
