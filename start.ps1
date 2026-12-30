$ErrorActionPreference = 'Stop'
Push-Location $PSScriptRoot
try {
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) { throw 'Install Ubuntu 24.04 on WSL2 first.' }
    $listeners = [Net.NetworkInformation.IPGlobalProperties]::GetIPGlobalProperties().GetActiveTcpListeners()
    if ($listeners.Port -contains 50921) {
        wsl.exe -e python3 server.py status
        if ($LASTEXITCODE -eq 0) {
            $page = Invoke-WebRequest -UseBasicParsing -Uri 'http://127.0.0.1:50921/' -TimeoutSec 3 -MaximumRedirection 0
            if ($page.Content.Contains('<title>AtlasLang')) {
                Write-Host 'AtlasLang is already running at http://127.0.0.1:50921/'
                return
            }
        }
        throw 'Port 50921 is in use. Check Get-NetTCPConnection -LocalPort 50921.'
    }
    wsl.exe -e bash start.sh
    if ($LASTEXITCODE) { throw 'AtlasLang start failed. Check WSL and the diagnostics above.' }
} finally { Pop-Location }
