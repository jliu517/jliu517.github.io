# Makes a 1000px-wide thumbnail for each photo in street and event,
# saved in a thumbs folder inside each one.
# Photos that already have a thumbnail are skipped; delete one to remake it.
# Run: powershell -ExecutionPolicy Bypass -File make-thumbnails.ps1
# Photos should be exported as sRGB, or thumbnail colors may shift.

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$maxWidth = 1000
$quality = 80
$folders = 'street', 'event'

$jpeg = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
$options = New-Object System.Drawing.Imaging.EncoderParameters 1
$options.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter ([System.Drawing.Imaging.Encoder]::Quality), ([long]$quality)

# EXIF orientation value -> rotation needed to display upright
$rotations = @{ 2 = 'RotateNoneFlipX'; 3 = 'Rotate180FlipNone'; 4 = 'Rotate180FlipX'; 5 = 'Rotate90FlipX'
                6 = 'Rotate90FlipNone'; 7 = 'Rotate270FlipX'; 8 = 'Rotate270FlipNone' }

foreach ($folder in $folders) {
    $source = Join-Path $PSScriptRoot $folder
    if (-not (Test-Path $source)) { continue }
    $thumbs = Join-Path $source 'thumbs'
    New-Item -ItemType Directory -Force $thumbs | Out-Null

    foreach ($file in Get-ChildItem (Join-Path $source '*.jpg') | Sort-Object { $_.BaseName.PadLeft(8, '0') }) {
        $target = Join-Path $thumbs $file.Name
        if (Test-Path $target) { continue }

        $photo = [System.Drawing.Image]::FromFile($file.FullName)
        if ($photo.PropertyIdList -contains 274) {
            $orientation = [int]$photo.GetPropertyItem(274).Value[0]
            if ($rotations.ContainsKey($orientation)) { $photo.RotateFlip($rotations[$orientation]) }
        }

        $width = [Math]::Min($maxWidth, $photo.Width)
        $height = [int][Math]::Round($photo.Height * $width / $photo.Width)
        $thumb = New-Object System.Drawing.Bitmap $width, $height, ([System.Drawing.Imaging.PixelFormat]::Format24bppRgb)
        $canvas = [System.Drawing.Graphics]::FromImage($thumb)
        $canvas.InterpolationMode = 'HighQualityBicubic'
        $canvas.PixelOffsetMode = 'HighQuality'
        $canvas.CompositingQuality = 'HighQuality'
        $edges = New-Object System.Drawing.Imaging.ImageAttributes
        $edges.SetWrapMode('TileFlipXY')   # avoids a faint border around the edges
        $area = New-Object System.Drawing.Rectangle 0, 0, $width, $height
        $canvas.DrawImage($photo, $area, 0, 0, $photo.Width, $photo.Height, 'Pixel', $edges)
        $thumb.Save($target, $jpeg, $options)

        $edges.Dispose(); $canvas.Dispose(); $thumb.Dispose(); $photo.Dispose()

        # Print the line to paste into the gallery in index.html
        $n = $file.BaseName
        $label = if ($folder -eq 'street') { 'Portfolio' } else { 'Event' }
        "      <figure><a href=`"$folder/$n.jpg`"><img src=`"$folder/thumbs/$n.jpg`" width=`"$width`" height=`"$height`" alt=`"$label image $n`" loading=`"lazy`"></a></figure>"
    }
}
