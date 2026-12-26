$w='C:\Users\ACER\Documents\TheLastNoobian\Assets\Weapons_v3'; $p="$w\preview"
Remove-Item "$p\worker1.done","$p\worker2.done","$p\lock_*" -ErrorAction SilentlyContinue
Wait-Process -Id 11344 -ErrorAction SilentlyContinue
for($i=0;$i -lt 20 -and -not (Select-String -Path "$p\queue4.txt" -Pattern 'WS_PM9_Tanuki' -Quiet);$i++){Start-Sleep 1}
$kids=Get-CimInstance Win32_Process -Filter "ParentProcessId=7132 and Name='blender.exe'"
Stop-Process -Id 7132 -Force; $kids | % { Stop-Process -Id $_.ProcessId -Force }
'WS_PM9_Kamaitachi','WS_PM9_Tanuki' | % { New-Item "$p\lock_$_" -Force | Out-Null }
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"$w\src\skinpool.ps1",'-n','1'
Start-Process powershell -WindowStyle Hidden -ArgumentList '-NoProfile','-ExecutionPolicy','Bypass','-File',"$w\src\skinpool.ps1",'-n','2','-waitPid','21816'
"swapped $(Get-Date -f HH:mm:ss)" | Set-Content "$p\swap.txt"
