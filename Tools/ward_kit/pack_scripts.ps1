# unpacks Trailer\raw\mvsync.tgz (if there) into Assets\_sync\mv and packs every .lua there into pack.rbxm
# (uploaded as asset 106191782445984; in Studio: LoadAssetVersion(GetLatestAssetVersionAsync(...)).Pack)
$r = "C:\Users\ACER\Documents\TheLastNoobian"
$d = "$r\Assets\_sync\mv"
if (Test-Path "$r\Trailer\raw\mvsync.tgz") {
  if (Test-Path $d) { Remove-Item "$d\*.lua" }
  New-Item -ItemType Directory -Force $d | Out-Null
  tar -xzf "$r\Trailer\raw\mvsync.tgz" -C $d
  Remove-Item "$r\Trailer\raw\mvsync.tgz"
}
$f = Get-ChildItem $d -Filter *.lua | ForEach-Object { $_.FullName }
python "$PSScriptRoot\to_rbxm.py" "$r\Assets\Props\Highway\pack.rbxm" @f
$f | ForEach-Object { Split-Path $_ -Leaf }
