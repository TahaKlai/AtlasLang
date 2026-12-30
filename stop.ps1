$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) { throw 'Install Ubuntu 24.04 on WSL2 first.' }
    wsl.exe -e bash stop.sh
    if ($LASTEXITCODE) { throw 'AtlasLang stop failed. Check WSL and the diagnostics above.' }
} finally { Pop-Location }
