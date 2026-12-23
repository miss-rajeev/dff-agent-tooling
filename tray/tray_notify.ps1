<#
  DFF agent status tray icon — hook endpoint.

  Invoked by the PreToolUse(AskUserQuestion) hook configured in CodeGen's
  .claude/settings.json. Reads the hook's JSON payload from stdin, maps the
  question's header to a pipeline stage/color, and writes the status file
  tray_server.ps1 polls. Does not touch the tray UI directly - the server
  process owns that, so this stays fast and never blocks Claude's tool call.

  Header -> color contract (set by .claude/skills/dff-fix/SKILL.md):
    "Diagnose" -> orange   "Debug" -> yellow   "Verify" -> green
  Anything else (a plain permission question, etc.) -> blue, generic message.
#>

$raw = [Console]::In.ReadToEnd()

$dataDir = Join-Path $env:USERPROFILE ".claude\dff_tray"
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null
$statusFile = Join-Path $dataDir "status.json"

$color = "blue"
$message = "Claude needs your input"

try {
    $payload = $raw | ConvertFrom-Json -ErrorAction Stop
    $headers = @()
    foreach ($q in $payload.tool_input.questions) {
        if ($q.header) { $headers += [string]$q.header }
    }
    $joined = ($headers -join " ").ToLowerInvariant()

    if ($joined -match "diagnos") {
        $color = "orange"; $message = "Diagnosis ready - approve to continue"
    } elseif ($joined -match "debug") {
        $color = "yellow"; $message = "Fix ready - approve to verify"
    } elseif ($joined -match "verif") {
        $color = "green"; $message = "Verification done - review the report"
    } elseif ($headers.Count -gt 0) {
        $message = "Claude needs your input: $($headers[0])"
    }
} catch {
    # Stdin wasn't parseable JSON (or had no questions) - keep the generic
    # blue "needs input" default rather than failing the hook.
}

$obj = [PSCustomObject]@{
    color   = $color
    message = $message
    ts      = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
}
$obj | ConvertTo-Json -Compress | Set-Content -Path $statusFile -Encoding UTF8
