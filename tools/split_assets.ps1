# Windows PowerShell 5.1+ or PowerShell 7 on Windows. No external modules required.
[CmdletBinding()]
param(
    [string] $Destination = (Join-Path $PSScriptRoot '../assets'),
    [switch] $Replace
)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

function Export-SpriteSheet {
    param([string] $Sheet, [int[]] $Columns, [int[]] $Rows, [string[]] $Sprites)

    $inputFile = Join-Path $PSScriptRoot "split_assets_sources/$Sheet.png"
    $bitmap = [System.Drawing.Bitmap]::FromFile($inputFile)
    try {
        if ($bitmap.Width -ne $Columns[-1] -or $bitmap.Height -ne $Rows[-1] -or
            $Sprites.Count -ne ($Rows.Length - 1) * ($Columns.Length - 1)) {
            throw "$Sheet has unexpected dimensions or cell count"
        }

        $index = 0
        for ($row = 0; $row -lt $Rows.Length - 1; $row++) {
            for ($col = 0; $col -lt $Columns.Length - 1; $col++) {
                $name = $Sprites[$index++]
                $output = Join-Path $Destination "$name.png"
                if ((Test-Path -LiteralPath $output) -and !$Replace) {
                    throw "$output exists. Use -Replace or specify a new destination."
                }

                # The visible silhouette must be complete and surrounded by a clear gutter.
                $x0 = $Columns[$col]
                $y0 = $Rows[$row]
                $x1 = $Columns[$col + 1]
                $y1 = $Rows[$row + 1]
                $left = $x1
                $right = $x0
                $top = $y1
                $bottom = $y0
                $visible = 0
                for ($y = $y0; $y -lt $y1; $y++) {
                    for ($x = $x0; $x -lt $x1; $x++) {
                        if ($bitmap.GetPixel($x, $y).A -lt 24) { continue }
                        if ($x -lt $left) { $left = $x }
                        if ($x -gt $right) { $right = $x }
                        if ($y -lt $top) { $top = $y }
                        if ($y -gt $bottom) { $bottom = $y }
                        $visible++
                    }
                }
                if ($visible -lt 0.1 * ($x1 - $x0) * ($y1 - $y0)) {
                    throw "$name cell is empty or has too little visible detail"
                }
                $gutter = ($left - $x0), ($top - $y0), ($x1 - $right - 1), ($y1 - $bottom - 1)
                if (($gutter | Measure-Object -Minimum).Minimum -lt 4) {
                    throw "$name touches a cell edge. Margins (L T R B) = $gutter"
                }
                # Copy at native resolution. Reserve space below tree trunks for the 92% pivot.
                $width = $right - $left + 9
                $height = $bottom - $top + 9
                if ($Sheet -eq 'vegetation') { $height = [math]::Ceiling($height / 0.94) }
                $sprite = [System.Drawing.Bitmap]::new($width, $height)
                $graphics = [System.Drawing.Graphics]::FromImage($sprite)
                try {
                    $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
                    $source = [System.Drawing.Rectangle]::new($left - 4, $top - 4, $width, $bottom - $top + 9)
                    $graphics.DrawImage($bitmap, 0, 0, $source, [System.Drawing.GraphicsUnit]::Pixel)
                    $folder = Split-Path -Parent $output
                    [void][System.IO.Directory]::CreateDirectory($folder)
                    $sprite.Save($output, [System.Drawing.Imaging.ImageFormat]::Png)
                    Write-Output "$name ${width}x${height} visible=$visible margins=$gutter"
                }
                finally {
                    $graphics.Dispose()
                    $sprite.Dispose()
                }
            }
        }
    }
    finally { $bitmap.Dispose() }
}

# The painterly subjects are not perfectly centered. Cut through verified gaps.
Export-SpriteSheet 'buildings' @(0,418,829,1254) @(0,425,812,1254) @(
    'buildings/house', 'buildings/shop', 'buildings/bakery',
    'buildings/mill', 'buildings/market', 'buildings/farm',
    'buildings/church', 'buildings/hall', 'buildings/warehouse'
)
Export-SpriteSheet 'vegetation' @(0,724,1448,2172) @(0,724) @(
    'vegetation/oak', 'vegetation/elm', 'vegetation/willow'
)
Export-SpriteSheet 'riverside' @(0,627,1254) @(0,627,1254) @(
    'decorations/barge', 'decorations/skiff', 'vegetation/hedge', 'vegetation/bush'
)
Export-SpriteSheet 'characters' @(0,418,836,1254) @(0,418,836,1254) @(
    'characters/person0', 'characters/person1', 'characters/person2',
    'characters/person3', 'characters/person4', 'characters/person5',
    'characters/person6', 'characters/person7', 'characters/person8'
)
