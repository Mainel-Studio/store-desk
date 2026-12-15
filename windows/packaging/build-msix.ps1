[CmdletBinding()]
param(
    [string] $PackageName = $env:MSIX_PACKAGE_NAME,
    [string] $Publisher = $env:MSIX_PUBLISHER,
    [string] $PublisherDisplayName = $env:MSIX_PUBLISHER_DISPLAY_NAME,
    [string] $PackageVersion = ''
)

$ErrorActionPreference = 'Stop'

# Sin -PackageVersion, la versión sale de pubspec.yaml: 1.2.3+45 pasa a 1.2.3.0.
# Microsoft Store reserva la cuarta parte, que debe ser 0.
if ([string]::IsNullOrWhiteSpace($PackageVersion)) {
    $pubspec = Join-Path $PSScriptRoot '../../pubspec.yaml'
    $line = Get-Content -LiteralPath $pubspec |
        Where-Object { $_ -match '\Aversion:\s*' } |
        Select-Object -First 1
    if ($line -notmatch '\Aversion:\s*(\d+)\.(\d+)\.(\d+)(\+\d+)?\s*\z') {
        throw 'pubspec.yaml needs a version such as 1.2.3+4.'
    }
    $PackageVersion = '{0}.{1}.{2}.0' -f [int]$Matches[1], [int]$Matches[2], [int]$Matches[3]
    Write-Host "MSIX package version from pubspec.yaml: $PackageVersion"
}

if ($PackageName -notmatch '\A[A-Za-z0-9.-]{3,50}\z') {
    throw 'Set MSIX_PACKAGE_NAME to Package/Identity/Name from Partner Center.'
}
if ([string]::IsNullOrWhiteSpace($Publisher)) {
    throw 'Set MSIX_PUBLISHER to Package/Identity/Publisher from Partner Center.'
}
if ([string]::IsNullOrWhiteSpace($PublisherDisplayName)) {
    throw 'Set MSIX_PUBLISHER_DISPLAY_NAME to Package/Properties/PublisherDisplayName from Partner Center.'
}
if ($PackageVersion -notmatch '\A[1-9][0-9]{0,4}\.(0|[1-9][0-9]{0,4})\.(0|[1-9][0-9]{0,4})\.0\z' -or
    ($PackageVersion.Split('.') | Where-Object { [int]$_ -gt 65535 })) {
    throw 'Use a Store package version such as 1.0.0.0 (four parts, final part 0).'
}

$build = Join-Path $PSScriptRoot '../../build/windows/x64'
$release = Join-Path $build 'runner/Release'
foreach ($file in @('store_desk.exe', 'flutter_windows.dll', 'data/app.so',
                   'data/icudtl.dat', 'file_selector_windows_plugin.dll',
                   'flutter_secure_storage_windows_plugin.dll')) {
    if (-not (Test-Path -LiteralPath (Join-Path $release $file) -PathType Leaf)) {
        throw "Missing Release file: $file. Run flutter build windows --release for x64."
    }
}

$sdkBin = Join-Path ${env:ProgramFiles(x86)} 'Windows Kits/10/bin'
$makeAppx = Get-ChildItem -LiteralPath $sdkBin -Directory |
    Where-Object { $_.Name -match '^10\.\d+\.\d+\.\d+$' } |
    Sort-Object { [version]$_.Name } -Descending |
    ForEach-Object { Join-Path $_.FullName 'x64/MakeAppx.exe' } |
    Where-Object { Test-Path -LiteralPath $_ -PathType Leaf } |
    Select-Object -First 1
if (-not $makeAppx) {
    throw 'Install a Windows SDK with x64 MakeAppx.exe.'
}

$output = New-Item -ItemType Directory -Path (Join-Path $build 'msix') -Force
$package = Join-Path $output.FullName 'StoreDesk-x64.msix'
$staging = Join-Path ([System.IO.Path]::GetTempPath()) "store-desk-msix-$([guid]::NewGuid())"
try {
    New-Item -ItemType Directory -Path $staging | Out-Null
    Get-ChildItem -LiteralPath $release -Exclude '*.pdb', '*.exp', '*.lib' |
        Copy-Item -Destination $staging -Recurse
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Assets') -Destination $staging -Recurse

    [xml] $manifest = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'AppxManifest.xml') -Raw
    $manifest.Package.Identity.SetAttribute('Name', $PackageName)
    $manifest.Package.Identity.SetAttribute('Publisher', $Publisher)
    $manifest.Package.Identity.SetAttribute('Version', $PackageVersion)
    $publisherNameElement = $manifest.Package.Properties.GetElementsByTagName('PublisherDisplayName').Item(0)
    $publisherNameElement.InnerText = $PublisherDisplayName
    $manifest.Save((Join-Path $staging 'AppxManifest.xml'))

    & $makeAppx pack /d $staging /p $package /o
    if ($LASTEXITCODE -ne 0) {
        throw "MakeAppx failed with exit code $LASTEXITCODE."
    }
    Write-Output $package
} finally {
    if (Test-Path -LiteralPath $staging) {
        Remove-Item -LiteralPath $staging -Recurse -Force
    }
}
