<#
  Pins a Windows Terminal window running `claude agents` (Claude Code's
  built-in Agent View - the live list of every running/needs-input/completed
  agent) to the top-right corner of the primary screen. This is the closest
  real equivalent to a persistent "see every running agent" widget: `claude
  agents` itself is a first-party Claude Code feature (confirmed shipped,
  `claude --version` 2.1.311+); this script only launches and positions the
  terminal window hosting it. It does not read or touch any Claude Code
  session internals itself.

  Deliberately standalone - nothing here depends on, or is referenced by,
  the CodeGen project. Run it anytime from any shell:
    powershell -NoProfile -ExecutionPolicy Bypass -File pin_agent_view.ps1

  Forces a brand-new Windows Terminal window (via `-w -1`) rather than a new
  tab in whatever Windows Terminal window the user already has open, so this
  never hijacks or repositions an existing terminal.
#>

$Width = 480
$BottomMargin = 20
$WindowTitle = "Claude Agents"

Add-Type -AssemblyName System.Windows.Forms
$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$x = $wa.Right - $Width
$y = $wa.Top
$height = $wa.Height - $BottomMargin

Start-Process wt.exe -ArgumentList @(
    "-w", "-1",
    "new-tab", "--title", "`"$WindowTitle`"",
    "--", "powershell", "-NoExit", "-Command", "claude agents"
)

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class DffAgentViewWinNative {
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);
    [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
}
"@

# Find the WindowsTerminal window by its own process handle rather than by
# a global title lookup - more reliable, and it can't accidentally match a
# different app that happens to share the title.
$deadline = (Get-Date).AddSeconds(15)
$hwnd = [IntPtr]::Zero
while ((Get-Date) -lt $deadline -and $hwnd -eq [IntPtr]::Zero) {
    Start-Sleep -Milliseconds 400
    $wtProc = Get-Process WindowsTerminal -ErrorAction SilentlyContinue |
        Where-Object { $_.MainWindowTitle -eq $WindowTitle -and $_.MainWindowHandle -ne 0 } |
        Select-Object -First 1
    if ($wtProc) { $hwnd = $wtProc.MainWindowHandle }
}

if ($hwnd -ne [IntPtr]::Zero) {
    [DffAgentViewWinNative]::ShowWindow($hwnd, 9) | Out-Null   # SW_RESTORE - undo minimize/maximize
    [DffAgentViewWinNative]::SetWindowPos($hwnd, [IntPtr]::Zero, $x, $y, $Width, $height, 0x0040) | Out-Null  # SWP_SHOWWINDOW
    Write-Output "Positioned '$WindowTitle' at ($x,$y) size ${Width}x${height}"
} else {
    Write-Output "Opened '$WindowTitle' but could not grab its window handle within 15s to position it. It's open - drag it to the corner manually, or re-run this script."
}
