# Shared helpers for deploy.ps1 and pull.ps1. Dot-source it: . "$PSScriptRoot\_env.ps1"
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
$WorkflowFile = Join-Path $Root 'workflows\gmail-draft-replies.json'
$PromptFile = Join-Path $Root 'prompts\reply-system-prompt.md'
$IdFile = Join-Path $Root '.deploy\workflow-id'

function Read-DotEnv {
    $path = Join-Path $Root '.env'
    if (-not (Test-Path $path)) { throw ".env not found. Copy .env.example to .env and fill it in." }
    $cfg = @{}
    foreach ($line in Get-Content $path -Encoding UTF8) {
        if ($line -match '^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$') { $cfg[$Matches[1]] = $Matches[2] }
    }
    $required = 'N8N_BASE_URL', 'N8N_API_KEY', 'N8N_GMAIL_CREDENTIAL_ID', 'N8N_GEMINI_CREDENTIAL_ID', 'GMAIL_LABEL_ID', 'MY_EMAIL', 'GEMINI_MODEL'
    $missing = $required | Where-Object { -not $cfg[$_] }
    if ($missing) { throw "Missing values in .env: $($missing -join ', ')" }
    $cfg['N8N_BASE_URL'] = $cfg['N8N_BASE_URL'].TrimEnd('/')
    return $cfg
}

# Placeholder -> real value pairs. The system prompt goes into JavaScript code that sits
# inside a JSON string, so it is escaped twice: once as a JS string literal, once for JSON.
function Get-Substitutions($cfg) {
    $prompt = [IO.File]::ReadAllText($PromptFile, [Text.Encoding]::UTF8).Trim()
    $jsLiteral = ConvertTo-Json $prompt -Compress
    $jsonEscaped = (ConvertTo-Json $jsLiteral -Compress)
    $jsonEscaped = $jsonEscaped.Substring(1, $jsonEscaped.Length - 2)
    return [ordered]@{
        '__SYSTEM_PROMPT_JSON__'  = $jsonEscaped
        '__GMAIL_CRED_ID__'       = $cfg['N8N_GMAIL_CREDENTIAL_ID']
        '__GEMINI_CRED_ID__'      = $cfg['N8N_GEMINI_CREDENTIAL_ID']
        '__AI_DRAFTED_LABEL_ID__' = $cfg['GMAIL_LABEL_ID']
        '__MY_EMAIL__'            = $cfg['MY_EMAIL']
        '__GEMINI_MODEL__'        = $cfg['GEMINI_MODEL']
    }
}

function Invoke-N8n($cfg, [string]$Method, [string]$Path, [string]$Body) {
    $params = @{
        Method  = $Method
        Uri     = "$($cfg['N8N_BASE_URL'])/api/v1$Path"
        Headers = @{ 'X-N8N-API-KEY' = $cfg['N8N_API_KEY']; 'Accept' = 'application/json' }
    }
    if ($Method -ne 'GET') {
        # Always send JSON: an empty POST would otherwise go out as form data, which n8n rejects.
        if (-not $Body) { $Body = '{}' }
        $params['ContentType'] = 'application/json; charset=utf-8'
        $params['Body'] = [Text.Encoding]::UTF8.GetBytes($Body)
    }
    return Invoke-RestMethod @params
}

function Find-WorkflowId($cfg, [string]$Name) {
    if (Test-Path $IdFile) {
        $id = (Get-Content $IdFile -Raw).Trim()
        try { Invoke-N8n $cfg 'GET' "/workflows/$id" | Out-Null; return $id } catch { }
    }
    $cursor = $null
    do {
        $q = '/workflows?limit=250'
        if ($cursor) { $q += "&cursor=$cursor" }
        $page = Invoke-N8n $cfg 'GET' $q
        $hit = $page.data | Where-Object { $_.name -eq $Name } | Select-Object -First 1
        if ($hit) { return $hit.id }
        $cursor = $page.nextCursor
    } while ($cursor)
    return $null
}

function Save-WorkflowId([string]$Id) {
    New-Item -ItemType Directory -Force (Split-Path $IdFile) | Out-Null
    Set-Content -Path $IdFile -Value $Id -Encoding ASCII
}
