$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'; $r='C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
$n=0; while (-not (Test-Path "$p\g5_done.txt") -and $n -lt 300) { Start-Sleep 2; $n++ }
& $b -b --factory-startup --python bg3.py -- m16 finish 2048 left34 *> "$p\m16.log"
& $b -b "$w\blend\M16.blend" --python icon3.py -- M16 "$w\icons\M16.png" 48 *> "$p\m16_ic.log"
Copy-Item "$p\M16_left34.png" $r -Force; Copy-Item "$w\icons\M16.png" "$r\ic_M16.png" -Force
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P4_guns.glb" gun:RPG7 gun:SIG552 gun:M16 *> "$p\p4_pk.log"
"GUNS" | Set-Content "$p\g5b_guns.txt"
& $b -b --factory-startup --python bgskin.py -- WS_M16_Amaterasu finish 2048 *> "$p\WS_M16_Amaterasu.log"
& $b -b "$s\WS_M16_Amaterasu\WS_M16_Amaterasu.blend" --python icon3.py -- M16 "$w\icons\WS_M16_Amaterasu.png" 48 *> "$p\WS_M16_Amaterasu_ic.log"
Copy-Item "$p\M16_WS_M16_Amaterasu_right34.png" $r -Force; Copy-Item "$w\icons\WS_M16_Amaterasu.png" "$r\ic_WS_M16_Amaterasu.png" -Force
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P4_skins.glb" skin:WS_SIG552_Susanoo:SIG552 skin:WS_M16_Amaterasu:M16 *> "$p\p4_sk.log"
"DONE" | Set-Content "$p\g5b_done.txt"
