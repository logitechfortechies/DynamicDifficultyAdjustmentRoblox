# Gashadokuro's icon, then the last seven skins and all icons as .glb packs
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"; $b='D:\SteamLibrary\steamapps\common\Blender\blender.exe'; $s='C:\Users\ACER\Documents\TheLastNoobian\Assets\Skins'
Set-Location "$w\src"; Set-Content "$p\packlast.txt" 'start'
$n='WS_Minigun_Gashadokuro'; & $b -b "$s\$n\$n.blend" --python icon3.py -- Minigun "$w\icons\$n.png" 48 *> "$p\icon.log"
function pack($out,$items){ & $b -b --factory-startup --python glbpack.py -- "$w\glb\$out.glb" @items *> "$p\$out.log"; Add-Content "$p\packlast.txt" ((Select-String -Path "$p\$out.log" -Pattern 'GLB_RESULT' | % Line) + " $out") }
pack 'S8' @('skin:WS_Shotgun_Hanafubuki:PumpShotgun','skin:WS_ASVAL_Yomotsu:ASVAL','skin:WS_ASVAL_Kagura:ASVAL','skin:WS_Katana_Muramasa:Katana')
pack 'S9' @('skin:WS_Minigun_Raitaro:Minigun','skin:WS_Minigun_Gashadokuro:Minigun','skin:WS_Katana_Kusanagi:Katana')
$ic=Get-ChildItem "$w\icons\*.png" | ? LastWriteTime -gt (Get-Date '2026-12-24') | % { "icon:$($_.BaseName)" }
pack 'I1' $ic
Add-Content "$p\packlast.txt" "PACK_DONE $($ic.Count)"
