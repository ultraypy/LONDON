#requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Windows', 'Linux', 'Android', 'macOS')]
    [string[]] $Target = @('Windows', 'Linux', 'Android'),
    [string] $AndroidSdk = "$env:LOCALAPPDATA/Android/Sdk",
    [string] $JavaSdk = "$env:ProgramFiles/Android/Android Studio/jbr",
    [string] $DebugKeystore = "$env:USERPROFILE/.android/debug.keystore"
)

$ErrorActionPreference = 'Stop'
$projectDir = Split-Path -Parent $PSScriptRoot
$buildDir = Join-Path $projectDir 'build'
$editorDir = Join-Path $buildDir 'export-editor'
$distDir = Join-Path $buildDir 'dist'
$engineName = 'Godot_v4.8-stable_win64'
$editor = Join-Path $editorDir "${engineName}_console.exe"
$profiles = @{
    Windows = @{ Template = 'windows_release_x86_64.exe'; File = 'LONDON.exe'; Mode = '--export-release' }
    Linux   = @{ Template = 'linux_release.x86_64'; File = 'LONDON.x86_64'; Mode = '--export-release' }
    Android = @{ Template = 'android_debug.apk'; File = 'LONDON-debug.apk'; Mode = '--export-debug' }
    macOS   = @{ Template = 'macos.zip'; File = 'LONDON-macOS.zip'; Mode = '--export-release' }
}

foreach ($platform in $Target) {
    $template = Join-Path "$buildDir/templates" $profiles[$platform].Template
    if (-not (Test-Path -LiteralPath $template -PathType Leaf)) {
        throw "Missing Godot 4.8 stable template: $template"
    }
}

# Keep SDK paths, keystore references and editor caches local to this build.
New-Item -ItemType Directory -Path "$editorDir/editor_data", $distDir -Force | Out-Null
foreach ($marker in "$buildDir/.gdignore", "$editorDir/_sc_") {
    if (-not (Test-Path -LiteralPath $marker)) {
        New-Item -ItemType File -Path $marker | Out-Null
    }
}
Copy-Item -LiteralPath "$buildDir/godot/$engineName.exe", "$buildDir/godot/${engineName}_console.exe" -Destination $editorDir -Force
$settings = @(
    '[gd_resource type="EditorSettings" format=3]'
    '[resource]'
    'network/connection/network_mode = 0'
)
if ($Target -contains 'Android') {
    $java = (Get-Item -LiteralPath "$JavaSdk/bin/java.exe").FullName
    $apkSigner = (Get-Item -LiteralPath "$AndroidSdk/build-tools/36.1.0/lib/apksigner.jar").FullName
    $settings += @(
        'export/android/java_sdk_path = "' + (Resolve-Path -LiteralPath $JavaSdk).Path.Replace('\', '/') + '"'
        'export/android/android_sdk_path = "' + (Resolve-Path -LiteralPath $AndroidSdk).Path.Replace('\', '/') + '"'
        'export/android/debug_keystore = "' + (Resolve-Path -LiteralPath $DebugKeystore).Path.Replace('\', '/') + '"'
    )
}
Set-Content -LiteralPath "$editorDir/editor_data/editor_settings-4.8.tres" -Value $settings -Encoding utf8NoBOM

function Invoke-LondonGodot {
    param([string] $Step, [string[]] $Arguments)
    $log = Join-Path $buildDir "$Step.log"
    & $editor --headless --path $projectDir @Arguments 2>&1 | Tee-Object -FilePath $log
    if ($LASTEXITCODE -ne 0 -or (Select-String -Path $log -Pattern 'ERROR:' -Quiet)) {
        throw "Failed $Step. See $log"
    }
}

Invoke-LondonGodot 'export-import' @('--import')
$stage = Join-Path $buildDir ("stage-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $stage | Out-Null
foreach ($platform in $Target) {
    $profile = $profiles[$platform]
    $file = Join-Path $stage $profile.File
    Invoke-LondonGodot "export-$platform" @($profile.Mode, $platform, $file)
    if ($platform -eq 'Android') {
        & $java -jar $apkSigner verify --verbose $file
        if ($LASTEXITCODE -ne 0) { throw "APK verification failed: $file" }
    }
    $destination = Join-Path $distDir $profile.File
    [System.IO.File]::Move($file, $destination, $true)
    if (Test-Path -LiteralPath "$file.idsig") {
        [System.IO.File]::Move("$file.idsig", "$destination.idsig", $true)
    }
    Get-FileHash -LiteralPath $destination -Algorithm SHA256
}
Remove-Item -LiteralPath $stage -ErrorAction SilentlyContinue
