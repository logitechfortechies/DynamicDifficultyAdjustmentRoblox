$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'; $r='C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
foreach ($g in @(@('rpg7','RPG7'),@('sig552','SIG552'),@('m16','M16'))) {
  & $b -b --factory-startup --python bg3.py -- $g[0] finish 2048 left34 *> "$p\$($g[0]).log"
  & $b -b "$w\blend\$($g[1]).blend" --python icon3.py -- $g[1] "$w\icons\$($g[1]).png" 48 *> "$p\$($g[0])_ic.log"
  Copy-Item "$p\$($g[1])_left34.png" $r -Force; Copy-Item "$w\icons\$($g[1]).png" "$r\ic_$($g[1]).png" -Force
}
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P4_guns.glb" gun:RPG7 gun:SIG552 gun:M16 *> "$p\p4_pk.log"
"GUNS" | Set-Content "$p\g5_guns.txt"
foreach ($k in @(@('WS_SIG552_Susanoo','SIG552'),@('WS_M16_Amaterasu','M16'))) {
  & $b -b --factory-startup --python bgskin.py -- $k[0] finish 2048 *> "$p\$($k[0]).log"
  & $b -b "$s\$($k[0])\$($k[0]).blend" --python icon3.py -- $k[1] "$w\icons\$($k[0]).png" 48 *> "$p\$($k[0])_ic.log"
  Copy-Item "$p\$($k[1])_$($k[0])_right34.png" $r -Force; Copy-Item "$w\icons\$($k[0]).png" "$r\ic_$($k[0]).png" -Force
}
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P4_skins.glb" skin:WS_SIG552_Susanoo:SIG552 skin:WS_M16_Amaterasu:M16 *> "$p\p4_sk.log"
"DONE" | Set-Content "$p\g5_done.txt"
