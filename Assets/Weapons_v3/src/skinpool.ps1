# skinpool.ps1 -n 1|2 : two workers share the list of skins (a lock file per skin), so a skin is baked once
param([int]$n=1,[int]$waitPid=0)
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
if($waitPid){ Wait-Process -Id $waitPid -ErrorAction SilentlyContinue }
Set-Location "$w\src"
$skins='WS_PM9_Kamaitachi','WS_PM9_Tanuki','WS_SMG_Hazard','WS_SMG_YomiCrimson','WS_SFP9_Karasu','WS_SFP9_Hagoromo','WS_USP_Printstream','WS_Miroku_Kintsugi','WS_Miroku_Tsuchigumo','WS_Judge_SakuraBrass','WS_M1500_Yamabiko','WS_M1500_Okuri','WS_Rifle_CedarStalker','WS_Rifle_HisameFrost','WS_Type20_Homeland','WS_Type20_Shuten','WS_Shovel_Kappa','WS_Shovel_Daikoku','WS_M4_KitsuneAzure','WS_M4_OniShogun','WS_M4_Futsunushi','WS_M4_Tenku','WS_Marakov_NightOps','WS_Magnum_Raijin','WS_Magnum_Amaterasu','WS_Shotgun_Damascus','WS_Shotgun_Kagutsuchi','WS_Shotgun_Hanafubuki','WS_ASVAL_Yomotsu','WS_ASVAL_Kagura','WS_Minigun_Raitaro','WS_Minigun_Gashadokuro','WS_Katana_Muramasa','WS_Katana_Kusanagi'
$needs=@{WS_Marakov_NightOps='makarov';WS_Shotgun_Damascus='m870';WS_Shotgun_Kagutsuchi='m870';WS_Shotgun_Hanafubuki='m870'}
foreach($s in $skins){
  $l="$p\lock_$s"
  try { $h=[IO.File]::Open($l,'CreateNew'); $h.Close() } catch { continue }
  if($needs[$s]){ for($i=0;$i -lt 400 -and -not (Test-Path "$p\$($needs[$s])_finish.json");$i++){ Start-Sleep 3 } }
  & $b -b --factory-startup --python bgskin.py -- $s finish 2048 *> "$p\skin_$s.log"
  $j=Get-Content "$p\skin_${s}_finish.json" -Raw | ConvertFrom-Json
  "$(Get-Date -f HH:mm:ss) $s ok=$($j.ok) uv=$($j.uv_match) s=$($j.s)" | Add-Content "$p\queue4.txt"
}
New-Item "$p\worker$n.done" -Force | Out-Null
if((Test-Path "$p\worker1.done") -and (Test-Path "$p\worker2.done")){ 'QUEUE_DONE' | Add-Content "$p\queue4.txt" }
