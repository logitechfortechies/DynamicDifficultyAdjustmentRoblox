@echo off
set BL="D:\SteamLibrary\steamapps\common\Blender\blender.exe"
cd /d C:\Users\ACER\Documents\TheLastNoobian\Tools\vehicles
:loop
if "%1"=="" goto done
echo === %1
%BL% -b --factory-startup --python veh_kit.py -- %1 > run_%1.txt 2>&1
findstr /C:"VEH_RESULT" run_%1.txt
shift
goto loop
:done
echo BATCH_DONE
