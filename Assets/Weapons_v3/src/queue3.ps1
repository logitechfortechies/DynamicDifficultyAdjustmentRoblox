# waits for the running batch, then does the next one (queue3.ps1 -tgz x -mods a,b -mode finish)
param([string]$tgz, [string]$mods, [string]$mode='finish')
$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'
for($i=0;$i -lt 2000 -and -not (Test-Path "$w\preview\_batch_done.txt");$i++){Start-Sleep 2}
Remove-Item "$w\preview\_batch_done.txt" -ErrorAction SilentlyContinue
& powershell -NoProfile -ExecutionPolicy Bypass -File "$w\src\batch3.ps1" -tgz $tgz -mods $mods -mode $mode
