param(
    [Parameter(Mandatory = $true)]
    [string]$ViewerExeDir,

    [Parameter(Mandatory = $true)]
    [string]$LayeredExportsDir,

    [string]$ScenePrefix = "scene"
)

$ErrorActionPreference = "Stop"

$viewerExe = Join-Path $ViewerExeDir "GaussianSplattingVRViewer.exe"
$targetPly = Join-Path $ViewerExeDir "point_cloud.ply"

if (!(Test-Path $viewerExe)) {
    throw "Viewer executable not found: $viewerExe"
}

$candidates = @(
    "${ScenePrefix}_base_45000.ply",
    "${ScenePrefix}_base_plus_enh1_90000.ply",
    "${ScenePrefix}_base_plus_enh1_plus_enh2_135000.ply",
    "${ScenePrefix}_base_plus_enh1_plus_enh2_plus_enh3_180000.ply"
)

Write-Host "Layer preview order:"
$idx = 1
foreach ($name in $candidates) {
    Write-Host "[$idx] $name"
    $idx++
}

foreach ($name in $candidates) {
    $src = Join-Path $LayeredExportsDir $name
    if (!(Test-Path $src)) {
        Write-Warning "Skip missing file: $src"
        continue
    }

    Copy-Item $src $targetPly -Force
    Write-Host ""
    Write-Host "Now previewing: $name"
    Write-Host "Press Enter to launch viewer..."
    [void](Read-Host)

    Start-Process -FilePath $viewerExe -WorkingDirectory $ViewerExeDir
    Write-Host "Close viewer after inspection, then press Enter to continue."
    [void](Read-Host)
}

Write-Host ""
Write-Host "Preview session complete."
