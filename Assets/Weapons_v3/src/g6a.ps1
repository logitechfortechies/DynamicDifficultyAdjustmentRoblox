$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $r='C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
& $b -b --factory-startup --python bg3.py -- ak12m finish 2048 left34 *> "$p\ak12m.log"
& $b -b "$w\blend\AK12M.blend" --python icon3.py -- AK12M "$w\icons\AK12M.png" 48 *> "$p\ak12m_ic.log"
Copy-Item "$p\AK12M_left34.png" $r -Force; Copy-Item "$w\icons\AK12M.png" "$r\ic_AK12M.png" -Force
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P5_gun.glb" gun:AK12M *> "$p\p5_pk.log"
"GUN" | Set-Content "$p\g6a.txt"
