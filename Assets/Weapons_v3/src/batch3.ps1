param([string]$tgz, [string]$mods, [string]$mode='geo', [string]$views='right34,left34,side')
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'
if ($tgz) { tar -xzf "C:\Users\ACER\Documents\TheLastNoobian\Trailer\raw\$tgz" -C "$w\src" }
Set-Location "$w\src"
foreach ($m in $mods.Split(',')) {
  Remove-Item "$w\preview\${m}_$mode.json" -ErrorAction SilentlyContinue
  & $b -b --factory-startup --python bg3.py -- $m $mode 2048 $views *> "$w\preview\$m.log"
}
'done' | Set-Content "$w\preview\_batch_done.txt"
