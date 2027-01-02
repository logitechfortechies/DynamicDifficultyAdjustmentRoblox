$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'; $r='C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
foreach ($k in @(@('WS_AK12M_Takemikazuchi','AK12M'),@('WS_AK12_ZharPtitsa','AK12P'),@('WS_AK12_Morozko','AK12P'))) {
  & $b -b --factory-startup --python bgskin.py -- $k[0] finish 2048 *> "$p\$($k[0]).log"
  & $b -b "$s\$($k[0])\$($k[0]).blend" --python icon3.py -- $k[1] "$w\icons\$($k[0]).png" 48 *> "$p\$($k[0])_ic.log"
  Copy-Item "$p\$($k[1])_$($k[0])_right34.png" $r -Force; Copy-Item "$w\icons\$($k[0]).png" "$r\ic_$($k[0]).png" -Force
}
"DONE" | Set-Content "$p\g6A.txt"
