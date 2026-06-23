Add-Type -AssemblyName System.Drawing

$inputPath = Resolve-Path "assets\logo.png"
$outputPath = Join-Path (Get-Location) "assets\logo_icon.png"

$srcImage = [System.Drawing.Image]::FromFile($inputPath)

# We want the original image to take up about 55% of the new canvas so it's not too big
$paddingFactor = 0.55
$newWidth = [int]($srcImage.Width / $paddingFactor)
$newHeight = [int]($srcImage.Height / $paddingFactor)

$maxDim = [Math]::Max($newWidth, $newHeight)

$bmp = New-Object System.Drawing.Bitmap($maxDim, $maxDim)
$graphics = [System.Drawing.Graphics]::FromImage($bmp)

# Fill with transparent
$graphics.Clear([System.Drawing.Color]::Transparent)

# Calculate paste coordinates
$x = [int](($maxDim - $srcImage.Width) / 2)
$y = [int](($maxDim - $srcImage.Height) / 2)

$graphics.DrawImage($srcImage, $x, $y, $srcImage.Width, $srcImage.Height)

$bmp.Save($outputPath, [System.Drawing.Imaging.ImageFormat]::Png)

$graphics.Dispose()
$bmp.Dispose()
$srcImage.Dispose()

Write-Host "Success"
