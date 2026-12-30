$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) { throw 'Install Ubuntu 24.04 on WSL2 first.' }
    $listeners = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
    if ($listeners.Port -contains 50921) { throw 'Port 50921 is in use. Check Get-NetTCPConnection -LocalPort 50921.' }
    wsl.exe -e bash start.sh
    if ($LASTEXITCODE) { throw 'AtlasLang start failed. Check WSL and the diagnostics above.' }
} finally { Pop-Location }
