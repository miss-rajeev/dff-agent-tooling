<#
  DFF agent status tray icon — persistent host process.

  Shows one icon in the system tray whose color reflects the last /dff-fix
  pipeline gate that needs your input: orange = diagnosis ready, yellow = fix
  ready, green = verification done, gray = idle/no pending gate. Polls a
  small status file that tray_notify.ps1 writes every time the PreToolUse
  hook on AskUserQuestion fires, and pops a Windows toast each time the
  status changes so you don't have to be looking at the tray to notice.

  Not auto-started by anything outside this project's choice to do so — run
  start_tray.ps1 (or this file directly) to launch it. Right-click the icon
  and choose Exit to stop it.
#>

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$dataDir = Join-Path $env:USERPROFILE ".claude\dff_tray"
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$statusFile = Join-Path $dataDir "status.json"
if (-not (Test-Path $statusFile)) {
    '{"color":"gray","message":"DFF agent idle","ts":0}' | Set-Content -Path $statusFile -Encoding UTF8
}

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class DffTrayIconNative {
    [DllImport("user32.dll")]
    public static extern bool DestroyIcon(IntPtr handle);
}
"@

function New-ColorIcon([string]$colorName) {
    $color = switch ($colorName) {
        "orange" { [System.Drawing.Color]::FromArgb(255,165,0) }
        "yellow" { [System.Drawing.Color]::FromArgb(255,215,0) }
        "green"  { [System.Drawing.Color]::FromArgb(40,167,69) }
        "blue"   { [System.Drawing.Color]::FromArgb(0,120,215) }
        default  { [System.Drawing.Color]::FromArgb(128,128,128) }
    }
    $bmp = New-Object System.Drawing.Bitmap 32,32
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $brush = New-Object System.Drawing.SolidBrush($color)
    $pen = New-Object System.Drawing.Pen([System.Drawing.Color]::Black, 1)
    $g.FillEllipse($brush, 2, 2, 28, 28)
    $g.DrawEllipse($pen, 2, 2, 28, 28)
    $g.Dispose()
    $brush.Dispose()
    $pen.Dispose()
    $hIcon = $bmp.GetHicon()
    $icon = [System.Drawing.Icon]::FromHandle($hIcon)
    return [PSCustomObject]@{ Icon = $icon; Handle = $hIcon; Bitmap = $bmp }
}

$notifyIcon = New-Object System.Windows.Forms.NotifyIcon
$script:current = New-ColorIcon "gray"
$notifyIcon.Icon = $script:current.Icon
$notifyIcon.Text = "DFF Agent - idle"
$notifyIcon.Visible = $true

$contextMenu = New-Object System.Windows.Forms.ContextMenuStrip
$exitItem = $contextMenu.Items.Add("Exit DFF Agent tray")
$exitItem.Add_Click({
    $notifyIcon.Visible = $false
    [System.Windows.Forms.Application]::Exit()
})
$notifyIcon.ContextMenuStrip = $contextMenu

$script:lastWrite = [DateTime]::MinValue

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000
$timer.Add_Tick({
    try {
        $fi = Get-Item $statusFile -ErrorAction Stop
        if ($fi.LastWriteTimeUtc -ne $script:lastWrite) {
            $script:lastWrite = $fi.LastWriteTimeUtc
            $json = Get-Content $statusFile -Raw | ConvertFrom-Json
            $old = $script:current
            $script:current = New-ColorIcon $json.color
            $notifyIcon.Icon = $script:current.Icon
            $label = "DFF Agent - $($json.message)"
            if ($label.Length -gt 63) { $label = $label.Substring(0, 63) }
            $notifyIcon.Text = $label
            $notifyIcon.ShowBalloonTip(6000, "DFF Agent", $json.message, [System.Windows.Forms.ToolTipIcon]::Info)
            if ($old -and $old.Handle) { [DffTrayIconNative]::DestroyIcon($old.Handle) | Out-Null }
            if ($old -and $old.Bitmap) { $old.Bitmap.Dispose() }
        }
    } catch {
        # transient read while the file is being written - ignore, retry next tick
    }
})
$timer.Start()

[System.Windows.Forms.Application]::Run()
