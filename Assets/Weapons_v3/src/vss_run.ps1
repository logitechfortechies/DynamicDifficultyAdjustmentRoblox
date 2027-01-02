$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
& $b -b --factory-startup --python bgskin.py -- WS_VSS_Tsukuyomi finish 2048 *> "$p\vss_skin.log"
& $b -b "$s\WS_VSS_Tsukuyomi\WS_VSS_Tsukuyomi.blend" --python icon3.py -- VSS "$w\icons\WS_VSS_Tsukuyomi.png" 48 *> "$p\vss_ic2.log"
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P3_vss_skin.glb" skin:WS_VSS_Tsukuyomi:VSS *> "$p\vss_pk.log"
Copy-Item "$p\VSS_WS_VSS_Tsukuyomi_left34.png" C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw\ -Force
"DONE" | Set-Content "$p\vss_done.txt"
