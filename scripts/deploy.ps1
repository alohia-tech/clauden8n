<#
.SYNOPSIS
  Create or update the workflow in n8n (N8N_BASE_URL in .env) from workflows/gmail-draft-replies.json.
.PARAMETER Activate
  Also activate the workflow (start polling Gmail).
.PARAMETER DryRun
  Write the filled-in JSON to .deploy/rendered.local.json and stop; nothing is sent.
#>
param([switch]$Activate, [switch]$DryRun)
. "$PSScriptRoot\_env.ps1"

$cfg = Read-DotEnv
$text = [IO.File]::ReadAllText($WorkflowFile, [Text.Encoding]::UTF8)
$subs = Get-Substitutions $cfg
foreach ($k in $subs.Keys) { $text = $text.Replace($k, $subs[$k]) }

if ($text -match '__[A-Z_]+__') { throw "Unfilled placeholder left in workflow: $($Matches[0])" }
$wf = $text | ConvertFrom-Json   # fails here if the result is not valid JSON

if ($DryRun) {
    New-Item -ItemType Directory -Force (Join-Path $Root '.deploy') | Out-Null
    $out = Join-Path $Root '.deploy\rendered.local.json'
    [IO.File]::WriteAllText($out, $text, (New-Object Text.UTF8Encoding $false))
    Write-Host "Dry run: rendered workflow written to $out"
    return
}

$id = Find-WorkflowId $cfg $wf.name
if ($id) {
    Write-Host "Updating workflow $id ..."
    $result = Invoke-N8n $cfg 'PUT' "/workflows/$id" $text
} else {
    Write-Host "Creating workflow '$($wf.name)' ..."
    $result = Invoke-N8n $cfg 'POST' '/workflows' $text
    $id = $result.id
}
Save-WorkflowId $id

if ($Activate) {
    Invoke-N8n $cfg 'POST' "/workflows/$id/activate" | Out-Null
    Write-Host "Activated."
}
Write-Host "Done: $($cfg['N8N_BASE_URL'])/workflow/$id"
