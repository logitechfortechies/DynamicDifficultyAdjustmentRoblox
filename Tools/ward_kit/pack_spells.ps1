# packs the spell sources into pack.rbxm (uploaded as asset 106191782445984, read by SpellInstall in Studio)
$s = "C:\Users\ACER\Documents\TheLastNoobian\Assets\_sync"
python "$PSScriptRoot\to_rbxm.py" "C:\Users\ACER\Documents\TheLastNoobian\Assets\Props\Highway\pack.rbxm" "$s\SpellModelKit.lua" "$s\SpellModelIds.lua" "$s\SpellYokai.lua" "$s\SpellYokaiFx.lua" "$s\SpellInstallA.lua" "$s\SpellInstallB.lua" "$s\SpellInstall.lua"
