#requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Engine = "$PSScriptRoot/../build/godot/Godot_v4.8-stable_win64_console.exe",
    [switch]$Graphics
)

$ErrorActionPreference = 'Stop'
$project = Split-Path -Parent $PSScriptRoot
$reports = Join-Path $project 'build/tests'
New-Item -ItemType Directory -Path $reports -Force | Out-Null
New-Item -ItemType File -Path "$project/build/.gdignore" -Force | Out-Null

function Invoke-LondonCheck([string]$Label, [string[]]$Options) {
    $file = Join-Path $reports "$Label.log"
    $output = & $Engine --path $project --log-file $file @Options 2>&1
    $code = $LASTEXITCODE
    $issues = $output | Select-String 'ERROR:|WARNING:|SCRIPT ERROR|Failed to load'
    if ($code -ne 0 -or $issues) {
        $output | Write-Host
        throw "$Label failed ($code). See $file"
    }
    $output | Select-String 'checks,|pass|frames|^Screenshot|^Start:|MiB|ms' | ForEach-Object { Write-Host $_.Line }
    Write-Host "PASS $Label"
}

Invoke-LondonCheck 'import' @('--headless','--import','--quiet')
Invoke-LondonCheck 'main' @('--headless','--quit-after','8')
foreach ($test in Get-ChildItem -LiteralPath "$project/tests" -Filter 'test_*.gd' | Sort-Object Name) {
    Invoke-LondonCheck $test.BaseName @('--headless','--script',"res://tests/$($test.Name)")
}
if ($Graphics) {
    foreach ($size in '1024x768','1600x720') {
        Invoke-LondonCheck "flow-$size" @('--resolution',$size,'--script','res://tests/test_flow.gd')
    }
    Invoke-LondonCheck 'capture' @('--resolution','1280x720','--script','res://tests/capture.gd')
}
