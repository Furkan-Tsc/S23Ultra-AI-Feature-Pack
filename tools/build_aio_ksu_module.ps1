param(
    [switch]$NoBundledApks
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ModSrc = Join-Path $RepoRoot 'modules\s23u_ai_feature_pack'
$ReleasesDir = Join-Path $RepoRoot 'releases'

$AudioModSrc = Join-Path $ReleasesDir 'module'
$FanCamSrc = Join-Path $ReleasesDir 'S23U_MyFanCam_AudioEraser'

$ModPropPath = Join-Path $ModSrc 'module.prop'
$ModVer = 'v2.3'
if (Test-Path $ModPropPath) {
    $verLine = Get-Content $ModPropPath | Where-Object { $_ -match '^version=(.+)$' } | Select-Object -First 1
    if ($verLine -match '^version=(.+)$') { $ModVer = $Matches[1].Trim() }
}

$OutName = if ($NoBundledApks) { "S23U_AI_Feature_Pack_KSU_Lite_$ModVer.zip" } else { "S23U_AI_Feature_Pack_KSU_$ModVer.zip" }
$OutZip = Join-Path $ReleasesDir $OutName
$SumName = if ($NoBundledApks) { "SHA256SUMS_AllInOne_KSU_Lite_$ModVer.txt" } else { "SHA256SUMS_AllInOne_KSU_$ModVer.txt" }
$SumFile = Join-Path $ReleasesDir $SumName

if (-not (Test-Path $ModSrc)) { throw "Missing module source dir: $ModSrc" }
if (-not (Test-Path $AudioModSrc)) { throw "Missing audio module binaries dir: $AudioModSrc" }
if (-not (Test-Path $FanCamSrc)) { throw "Missing FanCam/AudioEraser payload dir: $FanCamSrc" }

$entries = New-Object System.Collections.Generic.List[object]

function Add-Entry {
    param(
        [string]$EntryPath,
        [string]$SourceFile,
        [bool]$NormalizeLf = $false
    )
    if (-not (Test-Path $SourceFile)) {
        throw "Missing required file for ZIP entry '$EntryPath': $SourceFile"
    }
    $entries.Add([pscustomobject]@{
        EntryPath   = ($EntryPath -replace '\\', '/').TrimStart('/')
        SourceFile  = $SourceFile
        NormalizeLf = $NormalizeLf
    })
}

# 1. Module metadata & scripts (normalize to LF on disk and in ZIP)
$textRelPaths = @(
    'META-INF/com/google/android/update-binary',
    'META-INF/com/google/android/updater-script',
    'module.prop',
    'customize.sh',
    'post-fs-data.sh',
    'service.sh',
    'action.sh',
    'uninstall.sh',
    'README.md'
)
foreach ($rel in $textRelPaths) {
    $src = Join-Path $ModSrc ($rel -replace '/', '\')
    if (-not (Test-Path $src)) { throw "Missing module file: $src" }
    $raw = [System.IO.File]::ReadAllText($src, [System.Text.UTF8Encoding]::new($false))
    $lf = $raw -replace "`r`n", "`n"
    if ($lf -ne $raw) {
        [System.IO.File]::WriteAllText($src, $lf, [System.Text.UTF8Encoding]::new($false))
    }
    Add-Entry -EntryPath $rel -SourceFile $src -NormalizeLf $true
}

# 2. Real-Time Audio Eraser binaries (payload/audio/bin/audioserver + payload/audio/lib64/*.so)
Add-Entry -EntryPath 'payload/audio/bin/audioserver' -SourceFile (Join-Path $AudioModSrc 'system\bin\audioserver')
$audioLibs = @(
    'lib_sag_ai_sound_sep_v2.00.so',
    'libaudioflinger.so',
    'libaudioflinger_fastpath.so',
    'libcorefx.so',
    'libtensorflowlite.audio.samsung.so',
    'libvoice_booster.so'
)
foreach ($lib in $audioLibs) {
    Add-Entry -EntryPath "payload/audio/lib64/$lib" -SourceFile (Join-Path $AudioModSrc "system\lib64\$lib")
}

# 3. FanCam + Gallery Audio Eraser bind libs
foreach ($lib in @('libveframework.videoeditor.samsung.so', 'libcontextanalyzer_jni.media.samsung.so')) {
    Add-Entry -EntryPath "payload/fancam/$lib" -SourceFile (Join-Path $FanCamSrc "libs\bind\$lib")
}

# 3.5 VisualCloudCore C2PA V2 compatibility shim
$c2paShim = Join-Path $ModSrc 'payload\c2pa\libC2paDps.camera.samsung.so'
Add-Entry -EntryPath 'payload/c2pa/libC2paDps.camera.samsung.so' -SourceFile $c2paShim

# 4. MCA + SNAP-to-TFLite runtime libs
$mcaLibs = @(
    'c++.so',
    'g.so',
    'libmcactxanalyzer.so',
    'librefr.so',
    'libsbs.so',
    'libsnap_tfl.so',
    'libtflgpu.so',
    'libvhlgt.so'
)
foreach ($lib in $mcaLibs) {
    Add-Entry -EntryPath "payload/mca/$lib" -SourceFile (Join-Path $FanCamSrc "libs\mca\$lib")
}

# 5. Audio Eraser SBS models
$sbsFiles = @(
    'audio_ae_intervals.conf',
    'fastScanner.tflite',
    'mss_v0.23.0_VMWO_2_fp32.sorione'
)
foreach ($f in $sbsFiles) {
    Add-Entry -EntryPath "payload/sbs/$f" -SourceFile (Join-Path $FanCamSrc "models\sbs\$f")
}

# 6. Optional bundled One UI 9 APKs (Gallery + VideoEditor)
if (-not $NoBundledApks) {
    foreach ($apk in @('Gallery_15.9_MyFanCam.apk', 'VideoEditor_OneUI9_MyFanCam.apk')) {
        Add-Entry -EntryPath "payload/apks/$apk" -SourceFile (Join-Path $FanCamSrc "apks\$apk")
    }
}

if (Test-Path $OutZip) { Remove-Item -Force $OutZip }

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem

$zip = [System.IO.Compression.ZipFile]::Open($OutZip, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($item in $entries) {
        $entry = $zip.CreateEntry($item.EntryPath, [System.IO.Compression.CompressionLevel]::Optimal)
        $outStream = $entry.Open()
        try {
            if ($item.NormalizeLf) {
                $txt = [System.IO.File]::ReadAllText($item.SourceFile, [System.Text.UTF8Encoding]::new($false))
                $lfBytes = [System.Text.UTF8Encoding]::new($false).GetBytes(($txt -replace "`r`n", "`n"))
                $outStream.Write($lfBytes, 0, $lfBytes.Length)
            } else {
                $inStream = [System.IO.File]::OpenRead($item.SourceFile)
                try {
                    $inStream.CopyTo($outStream)
                } finally {
                    $inStream.Dispose()
                }
            }
        } finally {
            $outStream.Dispose()
        }
    }
} finally {
    $zip.Dispose()
}

$zipHash = (Get-FileHash -Path $OutZip -Algorithm SHA256).Hash.ToLowerInvariant()
$veHash = (Get-FileHash -Path (Join-Path $FanCamSrc 'libs\bind\libveframework.videoeditor.samsung.so') -Algorithm SHA256).Hash.ToLowerInvariant()
$c2paHash = (Get-FileHash -Path $c2paShim -Algorithm SHA256).Hash.ToLowerInvariant()
$sumContent = @"
$zipHash  $OutName
$veHash  payload/fancam/libveframework.videoeditor.samsung.so
$c2paHash  payload/c2pa/libC2paDps.camera.samsung.so
"@ -replace "`r`n", "`n"
[System.IO.File]::WriteAllText($SumFile, $sumContent, [System.Text.UTF8Encoding]::new($false))

$sizeMb = [Math]::Round((Get-Item $OutZip).Length / 1MB, 2)
Write-Host "SUCCESS: Built $OutZip ($sizeMb MB, $($entries.Count) entries)"
Write-Host "SHA256 ($OutName): $zipHash"
