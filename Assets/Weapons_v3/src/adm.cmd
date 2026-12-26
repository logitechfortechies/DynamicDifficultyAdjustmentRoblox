@echo off
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b --factory-startup --python bg3.py -- katana3 finish > ..\preview\katana3.log 2>&1
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b --factory-startup --python bg3.py -- val3 finish > ..\preview\val3.log 2>&1
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b --factory-startup --python bg3.py -- minigun3 finish > ..\preview\minigun3.log 2>&1
