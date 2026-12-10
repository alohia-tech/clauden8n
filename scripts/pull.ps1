<#
.SYNOPSIS
  Download the live workflow from n8n (N8N_BASE_URL in .env) into workflows/gmail-draft-replies.json,
  putting the placeholders back so no IDs or personal details are committed.
  Use it after editing the workflow in the n8n editor, then review with `git diff`.
#>
. "$PSScriptRoot\_env.ps1"

$cfg = Read-DotEnv
$current = [IO.File]::ReadAllText($WorkflowFile, [Text.Encoding]::UTF8) | ConvertFrom-Json
$id = Find-WorkflowId $cfg $current.name
if (-not $id) { throw "Workflow '$($current.name)' not found in n8n. Deploy it first." }

$live = Invoke-N8n $cfg 'GET' "/workflows/$id"
$keep = [ordered]@{ name = $live.name; nodes = $live.nodes; connections = $live.connections; settings = $live.settings }
$text = $keep | ConvertTo-Json -Depth 100

# Swap real values back to placeholders. Longest values first, so a value that contains
# another (e.g. the prompt containing the email) is handled before the shorter one.
$subs = Get-Substitutions $cfg
foreach ($k in ($subs.Keys | Sort-Object { $subs[$_].Length } -Descending)) {
    $text = $text.Replace($subs[$k], $k)
}
if ($text -notmatch '__SYSTEM_PROMPT_JSON__') {
    Write-Warning "The system prompt in n8n differs from prompts/reply-system-prompt.md. It was saved inline; move your edits into the prompt file and restore the __SYSTEM_PROMPT_JSON__ placeholder."
}
if ($text.Contains($cfg['MY_EMAIL'])) {
    Write-Warning "Your email address still appears in the workflow JSON. Check before committing."
}

[IO.File]::WriteAllText($WorkflowFile, $text, (New-Object Text.UTF8Encoding $false))
Write-Host "Saved to workflows\gmail-draft-replies.json. Review with: git diff"
