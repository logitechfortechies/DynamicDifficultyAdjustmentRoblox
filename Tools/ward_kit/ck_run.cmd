@echo off
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b --factory-startup --python truck_kit.py -- TK_Side TK_Ward > tk2.log 2>&1
"D:\SteamLibrary\steamapps\common\Blender\blender.exe" -b --factory-startup --python ..\vehicles\hmv_wheel.py > wh.log 2>&1
