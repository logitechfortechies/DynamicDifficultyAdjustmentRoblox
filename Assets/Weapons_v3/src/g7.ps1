$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'; $r='C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw'
(Get-Process -Id $PID).PriorityClass='BelowNormal'; Set-Location "$w\src"
$list=@(@('WS_STV215_DongSon','STV215P'),@('WS_STV215_ThanhGiong','STV215P'),@('WS_SVD_BabaYaga','SVD'),@('WS_SVD_Rusalka','SVD'),@('WS_PP19_Leshy','PP19'),@('WS_PP19_Volk','PP19'),@('WS_M95_Yatagarasu','M95'),@('WS_Kanabo_Ibaraki','Kanabo'),@('WS_Axe_Hikeshi','BrigadeAxe'),@('WS_Knife_Kuchisake','Bayonet89'))
$items=@()
foreach ($k in $list) {
  & $b -b --factory-startup --python bgskin.py -- $k[0] finish 2048 *> "$p\$($k[0]).log"
  & $b -b "$s\$($k[0])\$($k[0]).blend" --python icon3.py -- $k[1] "$w\icons\$($k[0]).png" 48 *> "$p\$($k[0])_ic.log"
  Copy-Item "$p\$($k[1])_$($k[0])_right34.png" $r -Force; Copy-Item "$w\icons\$($k[0]).png" "$r\ic_$($k[0]).png" -Force
  $items += "skin:$($k[0]):$($k[1])"
}
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P6_skins.glb" @($items[0..4]) *> "$p\p6.log"
& $b -b --factory-startup --python glbpack.py -- "$w\glb\P7_skins.glb" @($items[5..9]) *> "$p\p7.log"
"DONE" | Set-Content "$p\g7.txt"
