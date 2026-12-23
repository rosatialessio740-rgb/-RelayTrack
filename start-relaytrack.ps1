# RelayTrack - avvio con un solo comando (Windows 11)
# Uso:  powershell -ExecutionPolicy Bypass -File .\start-relaytrack.ps1
# Avvia il backend locale Ship24 (porta 8787) in una finestra separata e poi Expo nella finestra corrente.

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$serverDir = Join-Path $root 'backend\server'
$mobileDir = Join-Path $root 'mobile'
$envFile = Join-Path $serverDir '.env'

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host 'Node.js non trovato. Installa Node.js e riprova.' -ForegroundColor Red
    exit 1
}

if (-not (Test-Path $envFile)) {
    Write-Host 'ATTENZIONE: backend\server\.env non trovato. Copia backend\server\.env.example in .env e inserisci SHIP24_API_KEY.' -ForegroundColor Yellow
} elseif (-not (Select-String -Path $envFile -Pattern '^\s*SHIP24_API_KEY\s*=\s*\S+' -Quiet)) {
    Write-Host 'ATTENZIONE: SHIP24_API_KEY vuota in backend\server\.env.' -ForegroundColor Yellow
}

# Avvia il backend solo se la porta 8787 non e' gia' occupata.
$existing = Get-NetTCPConnection -LocalPort 8787 -State Listen -ErrorAction SilentlyContinue
if ($existing) {
    Write-Host 'Backend locale gia in esecuzione sulla porta 8787.' -ForegroundColor Green
} else {
    Write-Host 'Avvio backend locale Ship24 sulla porta 8787...' -ForegroundColor Cyan
    Start-Process -FilePath 'node' -ArgumentList 'index.mjs' -WorkingDirectory $serverDir
    Start-Sleep -Seconds 2
}

try {
    $health = Invoke-RestMethod -Uri 'http://localhost:8787/health' -TimeoutSec 5
    Write-Host ("Backend OK. Ship24 configurato: " + $health.ship24Configured) -ForegroundColor Green
} catch {
    Write-Host 'Backend non raggiungibile su http://localhost:8787. Controlla la finestra del backend.' -ForegroundColor Yellow
}

if (-not (Test-Path (Join-Path $mobileDir 'node_modules'))) {
    Write-Host 'Installazione dipendenze app...' -ForegroundColor Cyan
    Push-Location $mobileDir
    npm install
    Pop-Location
}

# Rileva l'IP reale della rete locale (evita adattatori virtuali come VirtualBox 192.168.56.1)
$defaultRoute = Get-NetRoute -DestinationPrefix '0.0.0.0/0' -ErrorAction SilentlyContinue | Sort-Object RouteMetric | Select-Object -First 1
if ($defaultRoute) {
    $lanIp = (Get-NetIPAddress -InterfaceIndex $defaultRoute.InterfaceIndex -AddressFamily IPv4 -ErrorAction SilentlyContinue | Select-Object -First 1).IPAddress
    if ($lanIp) {
        $env:REACT_NATIVE_PACKAGER_HOSTNAME = $lanIp
        Write-Host ("IP rete locale rilevato per Expo: " + $lanIp) -ForegroundColor Green
    }
}

Write-Host 'Avvio Expo. Inquadra il QR code con la fotocamera dell iPhone (Expo Go).' -ForegroundColor Cyan
Write-Host 'Per fermare il backend chiudi la sua finestra.' -ForegroundColor DarkGray
Push-Location $mobileDir
try {
    npx expo start
} finally {
    Pop-Location
}

