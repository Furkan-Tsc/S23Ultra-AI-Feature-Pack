param(
    [string]$KeystorePath = '',
    [string]$KeystorePass = 'android',
    [string]$KeyAlias = 'debug',
    [string]$KeyPass = 'android'
)

$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
$ModDir = Join-Path $RepoRoot 'modules\customcard_sis_fix'
$ReleasesDir = Join-Path $RepoRoot 'releases'
New-Item -ItemType Directory -Force -Path $ReleasesDir | Out-Null

# 1. Locate Android SDK
$sdkCandidates = @($env:ANDROID_HOME, $env:ANDROID_SDK_ROOT, (Join-Path $env:LOCALAPPDATA 'Android\Sdk')) |
    Where-Object { $_ -and (Test-Path $_) }
if ($sdkCandidates.Count -eq 0) {
    throw 'Android SDK not found. Set ANDROID_HOME or ANDROID_SDK_ROOT.'
}
$sdk = $sdkCandidates[0]

$btDir = Get-ChildItem (Join-Path $sdk 'build-tools') -Directory |
    Sort-Object { [version]($_.Name -replace '-.*$', '') } -Descending |
    Select-Object -First 1
if (-not $btDir) { throw "No build-tools directory found under $sdk" }
$bt = $btDir.FullName

$platDir = Get-ChildItem (Join-Path $sdk 'platforms') -Directory |
    Where-Object { Test-Path (Join-Path $_.FullName 'android.jar') } |
    Sort-Object { [int](($_.Name -replace '^android-', '') -replace '\..*$', '') } -Descending |
    Select-Object -First 1
if (-not $platDir) { throw "No android.jar found under $sdk\platforms" }
$androidJar = Join-Path $platDir.FullName 'android.jar'

# 2. Locate JDK (javac & keytool)
$javac = (Get-Command javac -ErrorAction SilentlyContinue).Source
$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $javac -or -not $keytool) {
    $jdkDir = Get-ChildItem (Join-Path $env:USERPROFILE '.jdks') -Directory -Filter 'ms-17*' -ErrorAction SilentlyContinue |
        Select-Object -First 1
    if ($jdkDir) {
        if (-not $javac) { $javac = Join-Path $jdkDir.FullName 'bin\javac.exe' }
        if (-not $keytool) { $keytool = Join-Path $jdkDir.FullName 'bin\keytool.exe' }
    }
}
if (-not $javac -or -not (Test-Path $javac)) { throw 'javac not found in PATH or ~/.jdks/ms-17*' }
if (-not $keytool -or -not (Test-Path $keytool)) { throw 'keytool not found in PATH or ~/.jdks/ms-17*' }

# 3. Prepare temporary build directory & keystore outside repo
$build = Join-Path $env:TEMP 's23u_customcard_sisfix_build'
if (Test-Path $build) { Remove-Item -Recurse -Force $build }
New-Item -ItemType Directory -Force -Path "$build\stubs_cls", "$build\app_cls", "$build\dex", "$build\res_flat" | Out-Null

if (-not $KeystorePath) {
    $KeystorePath = Join-Path $env:TEMP 's23u_customcard_sisfix_debug.jks'
    if (-not (Test-Path $KeystorePath)) {
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        & $keytool -genkeypair -keystore $KeystorePath -storepass $KeystorePass -keypass $KeyPass `
            -alias $KeyAlias -keyalg RSA -keysize 2048 -validity 10000 `
            -dname 'CN=S23U CustomCard SIS Fix,O=S23Ultra-AI-Feature-Pack,C=TR' 2>&1 | Out-Null
        $ktCode = $LASTEXITCODE
        $ErrorActionPreference = $prevEap
        if ($ktCode -ne 0) { throw 'keytool failed' }
    }
}

# 4. Compile compile-only Xposed stubs and module source
$stubFiles = Get-ChildItem -Recurse (Join-Path $ModDir 'stubs') -Filter '*.java' | ForEach-Object { $_.FullName }
& $javac --release 11 -d "$build\stubs_cls" $stubFiles
if ($LASTEXITCODE -ne 0) { throw 'Stub compile failed' }

$srcFiles = Get-ChildItem -Recurse (Join-Path $ModDir 'src') -Filter '*.java' | ForEach-Object { $_.FullName }
& $javac --release 11 -cp "$androidJar;$build\stubs_cls" -d "$build\app_cls" $srcFiles
if ($LASTEXITCODE -ne 0) { throw 'Module compile failed' }

# 5. Dex ONLY module classes (never stubs)
$appClasses = Get-ChildItem -Recurse "$build\app_cls\com\s23u\customcard\sisfix" -Filter '*.class' | ForEach-Object { $_.FullName }
& (Join-Path $bt 'd8.bat') --min-api 31 --output "$build\dex" $appClasses
if ($LASTEXITCODE -ne 0) { throw 'd8 failed' }

# 6. Normalize xposed_init to LF and link resources
$xInitPath = Join-Path $ModDir 'assets\xposed_init'
$xInitRaw = [System.IO.File]::ReadAllText($xInitPath, [System.Text.UTF8Encoding]::new($false))
$xInitLf = $xInitRaw -replace "`r`n", "`n"
if ($xInitLf -ne $xInitRaw) {
    [System.IO.File]::WriteAllText($xInitPath, $xInitLf, [System.Text.UTF8Encoding]::new($false))
}

& (Join-Path $bt 'aapt2.exe') compile --dir (Join-Path $ModDir 'res') -o "$build\res_flat"
if ($LASTEXITCODE -ne 0) { throw 'aapt2 compile failed' }
$flatFiles = Get-ChildItem "$build\res_flat" -Filter '*.flat' | ForEach-Object { $_.FullName }
& (Join-Path $bt 'aapt2.exe') link -I $androidJar `
    --manifest (Join-Path $ModDir 'AndroidManifest.xml') `
    -A (Join-Path $ModDir 'assets') `
    -o "$build\unsigned.apk" $flatFiles
if ($LASTEXITCODE -ne 0) { throw 'aapt2 link failed' }

# 7. Inject classes.dex cleanly
Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open("$build\unsigned.apk", [System.IO.Compression.ZipArchiveMode]::Update)
try {
    [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$build\dex\classes.dex", 'classes.dex', [System.IO.Compression.CompressionLevel]::Optimal) | Out-Null
} finally {
    $zip.Dispose()
}

# 8. Zipalign & sign
& (Join-Path $bt 'zipalign.exe') -f -p 4 "$build\unsigned.apk" "$build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw 'zipalign failed' }

$OutName = 'S23U_CustomCard_SIS_Fix_v1.0.apk'
$OutApk = Join-Path $ReleasesDir $OutName
$SumName = 'SHA256SUMS_CustomCard_SIS_Fix_v1.0.txt'
$SumFile = Join-Path $ReleasesDir $SumName
if (Test-Path $OutApk) { Remove-Item -Force $OutApk }

& (Join-Path $bt 'apksigner.bat') sign --ks $KeystorePath --ks-pass "pass:$KeystorePass" --ks-key-alias $KeyAlias --key-pass "pass:$KeyPass" --out $OutApk "$build\aligned.apk"
if ($LASTEXITCODE -ne 0) { throw 'apksigner failed' }

$apkHash = (Get-FileHash -Path $OutApk -Algorithm SHA256).Hash.ToLowerInvariant()
[System.IO.File]::WriteAllText($SumFile, "$apkHash  $OutName`n", [System.Text.UTF8Encoding]::new($false))

Write-Host "SUCCESS: Built $OutApk ($((Get-Item $OutApk).Length) bytes)"
Write-Host "SHA256 ($OutName): $apkHash"
Write-Host "SDK: $sdk | build-tools: $($btDir.Name) | platform: $($platDir.Name)"
