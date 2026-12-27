# DatieLao CAD (datielao) installer for Windows (PowerShell 5.1+ / 7+).
#
#   irm https://raw.githubusercontent.com/balongtan888/datielao-cad/main/install.ps1 | iex
#
# Environment overrides:
#   $env:DATIELAO_VERSION = "v0.1.0"     install a specific release tag
#   $env:DATIELAO_INSTALL = "C:\bin"     install directory (default: $env:LOCALAPPDATA\Programs\datielao)
#   $env:DATIELAO_FROM_SOURCE = "1"      build from source with cargo
$ErrorActionPreference = "Stop"

$Repo = if ($env:DATIELAO_REPO) { $env:DATIELAO_REPO } else { "balongtan888/datielao-cad" }
$Version = if ($env:DATIELAO_VERSION) { $env:DATIELAO_VERSION } else { "latest" }
$InstallDir = if ($env:DATIELAO_INSTALL) { $env:DATIELAO_INSTALL } else { Join-Path $env:LOCALAPPDATA "Programs\datielao" }
$Bin = "datielao.exe"

function Info($msg) { Write-Host "[datielao] $msg" -ForegroundColor Cyan }
function Fail($msg) { Write-Host "[datielao] $msg" -ForegroundColor Red; exit 1 }

$arch = if ([Environment]::Is64BitOperatingSystem) {
    if ($env:PROCESSOR_ARCHITECTURE -eq "ARM64" -or $env:PROCESSOR_ARCHITEW6432 -eq "ARM64") { "aarch64" } else { "x86_64" }
} else { Fail "32-bit Windows is not supported" }

New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null

if ($env:DATIELAO_FROM_SOURCE -eq "1") {
    if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) { Fail "cargo not found; install Rust from https://rustup.rs first" }
    Info "building from source (cargo install --git https://github.com/$Repo)"
    cargo install --git "https://github.com/$Repo" --bin datielao --root (Split-Path $InstallDir) --locked
} else {
    if ($Version -eq "latest") {
        $Asset = "datielao-windows-$arch.zip"
        $Url = "https://github.com/$Repo/releases/latest/download/$Asset"
    } else {
        $Asset = "datielao-$Version-windows-$arch.zip"
        $Url = "https://github.com/$Repo/releases/download/$Version/$Asset"
    }
    $Tmp = Join-Path ([IO.Path]::GetTempPath()) ("datielao-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
    try {
        Info "downloading $Url"
        try {
            Invoke-WebRequest -Uri $Url -OutFile (Join-Path $Tmp $Asset) -UseBasicParsing
            Expand-Archive -Path (Join-Path $Tmp $Asset) -DestinationPath $Tmp -Force
            $found = Get-ChildItem -Path $Tmp -Filter $Bin -Recurse | Select-Object -First 1
            if (-not $found) { Fail "archive did not contain $Bin" }
            Copy-Item $found.FullName (Join-Path $InstallDir $Bin) -Force
        } catch {
            Info "no prebuilt release asset found; falling back to building from source"
            if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) { Fail "cargo not found; install Rust from https://rustup.rs first" }
            cargo install --git "https://github.com/$Repo" --bin datielao --root (Split-Path $InstallDir) --locked
        }
    } finally {
        Remove-Item -Recurse -Force $Tmp -ErrorAction SilentlyContinue
    }
}

$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if (($userPath -split ';') -notcontains $InstallDir) {
    [Environment]::SetEnvironmentVariable("Path", ($userPath.TrimEnd(';') + ";" + $InstallDir), "User")
    Info "added $InstallDir to your user PATH (open a new terminal to pick it up)"
}

Info "installed: $(& (Join-Path $InstallDir $Bin) version 2>$null)"
Info "try: datielao formats; datielao create --example -o mounting_plate.step --mesh mounting_plate.stl"
