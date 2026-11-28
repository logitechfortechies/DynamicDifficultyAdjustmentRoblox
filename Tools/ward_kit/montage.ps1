param([string]$Out, [string]$List, [int]$Cols = 3, [int]$CellW = 640, [int]$CellH = 480)
Add-Type -AssemblyName System.Drawing
$Files = $List.Split(",") | ForEach-Object { (Resolve-Path $_.Trim()).Path }
$Out = [System.IO.Path]::GetFullPath((Join-Path (Get-Location) $Out))
$rows = [math]::Ceiling($Files.Count / $Cols)
$bmp = New-Object System.Drawing.Bitmap ($Cols * $CellW), ($rows * $CellH)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.Clear([System.Drawing.Color]::FromArgb(40, 40, 40))
$font = New-Object System.Drawing.Font "Arial", 14
for ($i = 0; $i -lt $Files.Count; $i++) {
    $img = [System.Drawing.Image]::FromFile($Files[$i])
    $x = ($i % $Cols) * $CellW; $y = [math]::Floor($i / $Cols) * $CellH
    $g.DrawImage($img, $x, $y, $CellW, $CellH)
    $g.DrawString([System.IO.Path]::GetFileNameWithoutExtension($Files[$i]), $font, [System.Drawing.Brushes]::White, $x + 6, $y + 6)
    $img.Dispose()
}
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
$g.Dispose(); $bmp.Dispose()
"saved $Out"
