param(
    [string]$Destination
)

$ErrorActionPreference = 'Stop'
$projectDirectory = Split-Path -Parent $PSScriptRoot
if ([string]::IsNullOrWhiteSpace($Destination)) {
    $pubspec = Get-Content -Raw -LiteralPath (Join-Path $projectDirectory 'pubspec.yaml')
    $versionMatch = [regex]::Match($pubspec, '(?m)^version:\s*([^\s+]+)')
    if (-not $versionMatch.Success) { throw 'App version was not found in pubspec.yaml.' }
    $fileName = 'GelirGider-' + $versionMatch.Groups[1].Value + '-release.apk'
    $Destination = Join-Path ([Environment]::GetFolderPath('Desktop')) $fileName
}
$savedTemp = $env:TEMP
$savedTmp = $env:TMP
$savedJavaOptions = $env:JAVA_TOOL_OPTIONS

try {
    # Windows Java NIO requires a short, ASCII-only Unix socket path.
    $buildTemp = Join-Path $env:PUBLIC 'gelirgider-build-tmp'
    New-Item -ItemType Directory -Path $buildTemp -Force | Out-Null
    $env:TEMP = $buildTemp
    $env:TMP = $buildTemp
    $env:JAVA_TOOL_OPTIONS = "$savedJavaOptions -Djdk.net.unixdomain.tmpdir=$buildTemp -Djava.net.preferIPv4Stack=true".Trim()
    Push-Location $projectDirectory
    try {
        flutter build apk --release
        if ($LASTEXITCODE -ne 0) { throw 'Release APK build failed.' }
        $apk = Join-Path $projectDirectory 'build\app\outputs\flutter-apk\app-release.apk'
        Copy-Item -LiteralPath $apk -Destination $Destination -Force
        [pscustomobject]@{
            File = (Get-Item -LiteralPath $Destination).FullName
            Bytes = (Get-Item -LiteralPath $Destination).Length
            SHA256 = (Get-FileHash -LiteralPath $Destination -Algorithm SHA256).Hash
        } | Format-List
    } finally {
        Pop-Location
    }
} finally {
    $env:TEMP = $savedTemp
    $env:TMP = $savedTmp
    $env:JAVA_TOOL_OPTIONS = $savedJavaOptions
}
