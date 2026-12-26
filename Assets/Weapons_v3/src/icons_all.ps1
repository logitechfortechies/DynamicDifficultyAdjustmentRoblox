# icons for every weapon and skin, after the bakes. icons\<id>.png (512 x 320, transparent)
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'
(Get-Process -Id $PID).PriorityClass='BelowNormal'
for($i=0;$i -lt 4000;$i++){ if((Get-Content "$p\queue4.txt" -Tail 1) -eq 'QUEUE_DONE'){break}; Start-Sleep 5 }
New-Item -ItemType Directory -Force "$w\icons" | Out-Null; Set-Location "$w\src"
$g=[ordered]@{SMG='SMG';USP='USP';Judge='Judge';HuntingRifle='HuntingRifle';M4='M4';Type20='Type20';ASVAL='ASVAL';Magnum44='Magnum';Handgun='Marakov';Shotgun='PumpShotgun';Shovel='Shovel';CombatKnife='Bayonet89';FireAxe='BrigadeAxe';Crowbar='Crowbar'}
foreach($k in $g.Keys){ & $b -b "$w\blend\$($g[$k]).blend" --python "$w\src\icon3.py" -- $g[$k] "$w\icons\$k.png" 48 *> "$p\icon.log" }
Get-ChildItem $s -Directory -Filter 'WS_*' | % { $n=$_.Name; $f="$s\$n\$n.blend"; $j="$p\skin_${n}_finish.json"; if((Test-Path $f) -and (Test-Path $j) -and (Get-Item $f).LastWriteTime -gt (Get-Date '2026-12-24')){ $c=(Get-Content $j -Raw | ConvertFrom-Json).cname; & $b -b $f --python "$w\src\icon3.py" -- $c "$w\icons\$n.png" 48 *> "$p\icon.log" } }
"ICONS_DONE $((Get-ChildItem "$w\icons\*.png" | ? LastWriteTime -gt (Get-Date '2026-12-24')).Count)" | Set-Content "$p\icons.txt"
