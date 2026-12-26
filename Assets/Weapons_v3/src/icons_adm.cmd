@echo off
:w1
if not exist ..\blend\Minigun.blend (timeout /t 5 /nobreak >nul & goto w1)
timeout /t 5 /nobreak >nul
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b ..\blend\ASVAL.blend --python icon3.py -- ASVAL ..\icons\ASVAL.png 48 > ..\preview\icon_ASVAL.log 2>&1
 "D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b ..\blend\Katana.blend --python icon3.py -- Katana ..\icons\Katana.png 48 > ..\preview\icon_Katana.log 2>&1
 "D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b ..\blend\Minigun.blend --python icon3.py -- Minigun ..\icons\Minigun.png 48 > ..\preview\icon_Minigun.log 2>&1

