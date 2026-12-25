<#
.SYNOPSIS
Zero-leak sync of Vision AI fleet keys (Gemini, Groq, OpenRouter) from
AI-Execution-Engine\.env into Team-AR Supabase Edge Function Secrets.

Never prints or commits secret values. Deletes temporary file in finally{}.
#>
param(
    [string]$ProjectRef = "exiovcdrkakpwpvuplzb",
    [string]$SourceEnv = (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) "AI-Execution-Engine\.env")
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $SourceEnv)) {
    Write-Error "Source .env file not found at: $SourceEnv"
}

$allowedPattern = '^(GEMINI_API_KEY|GEMINI_API_KEY_\d+|GEMINI_OVERFLOW_API_KEY|GROQ_API_KEY|GROQ_API_KEY_\d+|OPENROUTER_API_KEY|OPENROUTER_API_KEY_\d+|AI_ENGINE_VISION_URL|AI_ENGINE_VISION_TOKEN)$'
$selectedLines = New-Object System.Collections.Generic.List[string]
$syncedNames = New-Object System.Collections.Generic.List[string]

foreach ($rawLine in Get-Content -LiteralPath $SourceEnv) {
    $line = $rawLine.Trim()
    if ($line.Length -eq 0 -or $line.StartsWith("#")) { continue }
    $idx = $line.IndexOf("=")
    if ($idx -le 0) { continue }
    $key = $line.Substring(0, $idx).Trim()
    $val = $line.Substring($idx + 1).Trim().Trim('"').Trim("'")
    if ($key -match $allowedPattern -and $val.Length -gt 0) {
        $selectedLines.Add("$key=$val")
        $syncedNames.Add($key)
    }
}

if ($selectedLines.Count -eq 0) {
    Write-Error "No matching Gemini/Groq/OpenRouter keys with values found in $SourceEnv"
}

$tempFile = Join-Path $env:TEMP ("team_ar_secrets_" + [guid]::NewGuid().ToString("N") + ".env")
try {
    [System.IO.File]::WriteAllLines($tempFile, $selectedLines, [System.Text.UTF8Encoding]::new($false))
    Write-Host "Syncing $($syncedNames.Count) secret names to Supabase ($ProjectRef): $($syncedNames -join ', ')"
    supabase secrets set --project-ref $ProjectRef --env-file $tempFile
    if ($LASTEXITCODE -ne 0) {
        throw "supabase secrets set failed (exit $LASTEXITCODE). Run 'supabase login' or check network/proxy SSL, or add the listed key names in Supabase Dashboard -> Edge Functions -> Secrets."
    }
    Write-Host "Done. All $($syncedNames.Count) AI fleet keys synced securely."
}
finally {
    if (Test-Path -LiteralPath $tempFile) {
        Remove-Item -LiteralPath $tempFile -Force -ErrorAction SilentlyContinue
    }
}
