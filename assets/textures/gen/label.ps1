param([string]$Png, [string]$Labels)
Add-Type -AssemblyName System.Drawing
$bytes = [System.IO.File]::ReadAllBytes($Png)
$ms = New-Object System.IO.MemoryStream(,$bytes)
$src = [System.Drawing.Image]::FromStream($ms)
$bmp = New-Object System.Drawing.Bitmap($src.Width, $src.Height, [System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
$g = [System.Drawing.Graphics]::FromImage($bmp)
$g.DrawImage($src, 0, 0, $src.Width, $src.Height)
$g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAlias
$font = New-Object System.Drawing.Font('Segoe UI', 11)
$brush = [System.Drawing.Brushes]::White
foreach ($l in (Get-Content $Labels -Raw | ConvertFrom-Json)) { $g.DrawString($l.text, $font, $brush, [single]$l.x, [single]$l.y) }
$g.Dispose(); $src.Dispose(); $ms.Dispose()
$bmp.Save($Png, [System.Drawing.Imaging.ImageFormat]::Png)
"$($bmp.Width)x$($bmp.Height) saved"
$bmp.Dispose()
