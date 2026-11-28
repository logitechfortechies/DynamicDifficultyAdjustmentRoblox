@echo off
rem hq_batch.cmd <size> <flags...> -- <func> [<func> ...]   e.g.  hq_batch.cmd 1024 --nobake --nosave -- build_usp build_smg
setlocal
set BL="D:\SteamLibrary\steamapps\common\Blender\blender.exe"
set T=C:\Users\ACER\Documents\TheLastNoobian\Tools
set SIZE=%1
shift
set FLAGS=
:flags
if "%1"=="--" goto funcs
set FLAGS=%FLAGS% %1
shift
goto flags
:funcs
shift
if "%1"=="" goto done
echo === %1
%BL% -b "C:\Users\ACER\Documents\TheLastNoobian\Assets\Props\Untitled.blend" --python "%T%\hq_run.py" -- "%T%\hq_guns2.py" %1 %SIZE% %FLAGS% > "%T%\hq_%1_log.txt" 2>&1
copy /Y "%T%\hq_log.json" "%T%\hq_log_%1.json" >nul
findstr /C:"HQ_RESULT" "%T%\hq_%1_log.txt" | findstr /C:"\"ok\": true" >nul && (echo     ok) || (echo     FAILED - see hq_%1_log.txt)
goto funcs
:done
echo BATCH_DONE
