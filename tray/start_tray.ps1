<#
  Launches tray_server.ps1 hidden, unless an instance is already running
  (tracked by PID file). Safe to call repeatedly - e.g. from a SessionStart
  hook - without spawning duplicate tray icons.
#>

$dataDir = Join-Path $env:USERPROFILE ".claude\dff_tray"
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$pidFile = Join-Path $dataDir "tray_server.pid"

$running = $false
if (Test-Path $pidFile) {
    $existingPid = (Get-Content $pidFile -Raw).Trim()
    if ($existingPid -match '^\d+$') {
        $proc = Get-Process -Id ([int]$existingPid) -ErrorAction SilentlyContinue
        if ($proc -and $proc.ProcessName -match 'powershell') { $running = $true }
    }
}

if (-not $running) {
    $scriptPath = Join-Path $PSScriptRoot "tray_server.ps1"
    $p = Start-Process powershell.exe -ArgumentList @(
        "-NoProfile", "-WindowStyle", "Hidden", "-ExecutionPolicy", "Bypass", "-File", $scriptPath
    ) -WindowStyle Hidden -PassThru
    Set-Content -Path $pidFile -Value $p.Id
    Write-Output "Started DFF tray server, PID $($p.Id)"
} else {
    Write-Output "DFF tray server already running"
}
