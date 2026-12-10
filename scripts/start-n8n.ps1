<#
.SYNOPSIS
  Start the local n8n server at http://localhost:5678. Leave this window open:
  the workflow only checks Gmail while n8n is running. Stop with Ctrl+C.

  Uses the portable Node 24 + n8n installed in %LOCALAPPDATA%\n8n-local
  (n8n's native modules have no builds for Node 26 yet).
  n8n's data (workflows, credentials, encryption key) is kept in %USERPROFILE%\.n8n.
.PARAMETER TimeZone
  Optional IANA time zone for schedules and dates, e.g. Europe/London.
#>
param([string]$TimeZone)
$ErrorActionPreference = 'Stop'
$base = Join-Path $env:LOCALAPPDATA 'n8n-local'
$node = Join-Path $base 'node-v24.22.3-win-x64'
$n8n  = Join-Path $base 'app\node_modules\n8n\bin\n8n'
if (-not (Test-Path $n8n)) { throw "n8n not found at $n8n. See README: Install n8n locally." }

$env:Path = "$node;$env:Path"
if ($TimeZone) { $env:GENERIC_TIMEZONE = $TimeZone }
$env:N8N_DIAGNOSTICS_ENABLED = 'false'
$env:N8N_PERSONALIZATION_ENABLED = 'false'
& (Join-Path $node 'node.exe') $n8n start
