<#
.SYNOPSIS
Concurrent Burst Load Test for Team-AR analyze-food Edge Function.
Verifies health pools, then fires parallel requests simultaneously using RunspacePool.
#>
param(
    [int]$Concurrency = 10,
    [string]$ImagePath = "",
    [string]$Endpoint = "https://exiovcdrkakpwpvuplzb.supabase.co/functions/v1/analyze-food",
    [string]$AnonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImV4aW92Y2Rya2FrcHdwdnVwbHpiIiwicm9sZSI6ImFub24iLCJpYXQiOjE3ODcwNzY4NjMsImV4cCI6MjEwMjY1Mjg2M30.faEeC_8uh4CaxFJ50Ua8Et9OJtqcR57RB9Z6WZAxb3g"
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Net.ServicePointManager]::DefaultConnectionLimit = [Math]::Max(64, $Concurrency * 2)
[Net.ServicePointManager]::Expect100Continue = $false

function New-SyntheticTestJpegBase64 {
    Add-Type -AssemblyName System.Drawing
    $bmp = New-Object System.Drawing.Bitmap(96, 96)
    $ms = New-Object System.IO.MemoryStream
    try {
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.Clear([System.Drawing.Color]::FromArgb(245, 248, 250))
        $g.Dispose()
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Jpeg)
        return [Convert]::ToBase64String($ms.ToArray())
    } finally {
        $ms.Dispose()
        $bmp.Dispose()
    }
}

Write-Host "1) Checking live Edge Function health..." -ForegroundColor Cyan
$headers = @{ "apikey" = $AnonKey; "Content-Type" = "application/json" }
$health = $null
for ($attempt = 1; $attempt -le 2; $attempt++) {
    try {
        $health = Invoke-RestMethod -Uri $Endpoint -Method Post -Headers $headers -Body '{"action":"health"}' -TimeoutSec 25
        break
    } catch {
        if ($attempt -eq 2) { Write-Warning "Health check skipped due to network blip: $($_.Exception.Message)" }
        else { Start-Sleep -Milliseconds 600 }
    }
}
if ($health) { $health | ConvertTo-Json -Depth 4 | Write-Host }

if ($ImagePath -and (Test-Path -LiteralPath $ImagePath)) {
    $imgB64 = [Convert]::ToBase64String([System.IO.File]::ReadAllBytes($ImagePath))
    Write-Host "Loaded image from $ImagePath ($([Math]::Round($imgB64.Length / 1024, 1)) KB base64)"
} else {
    $imgB64 = New-SyntheticTestJpegBase64
    Write-Host "Using synthetic 96x96 JPEG test payload (triggers real AI vision without writing meal cache)."
}

Write-Host "2) Launching $Concurrency simultaneous image requests..." -ForegroundColor Cyan
$pool = [RunspaceFactory]::CreateRunspacePool(1, $Concurrency)
$pool.Open()

$scriptBlock = {
    param($Index, $Url, $Key, $B64)
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    [Net.ServicePointManager]::DefaultConnectionLimit = 64
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $reqBody = @{
        imageBase64 = $B64
        mimeType = "image/jpeg"
        scanMode = "plate"
        locale = "ar"
        traineeRole = "trainer"
    } | ConvertTo-Json -Compress
    try {
        $resp = Invoke-RestMethod -Uri $Url -Method Post `
            -Headers @{ "apikey" = $Key; "Content-Type" = "application/json" } `
            -Body $reqBody -TimeoutSec 55
        $sw.Stop()
        [pscustomobject]@{
            Id = $Index
            Status = 200
            Ms = $sw.ElapsedMilliseconds
            Provider = $resp.provider_used
            Model = $resp.model_used
            CacheHit = [bool]$resp.cache_hit
            Error = ""
        }
    } catch {
        $sw.Stop()
        $code = 0
        $detail = $_.Exception.Message
        if ($_.Exception.Response) {
            $code = [int]$_.Exception.Response.StatusCode
            try {
                $sr = New-Object System.IO.StreamReader($_.Exception.Response.GetResponseStream())
                $rawBody = $sr.ReadToEnd()
                $sr.Dispose()
                if ($rawBody) { $detail = $rawBody }
            } catch {}
        }
        [pscustomobject]@{
            Id = $Index
            Status = $code
            Ms = $sw.ElapsedMilliseconds
            Provider = "-"
            Model = "-"
            CacheHit = $false
            Error = $detail
        }
    }
}

$jobs = @()
$totalSw = [System.Diagnostics.Stopwatch]::StartNew()
for ($i = 1; $i -le $Concurrency; $i++) {
    $ps = [PowerShell]::Create()
    $ps.RunspacePool = $pool
    [void]$ps.AddScript($scriptBlock).AddArgument($i).AddArgument($Endpoint).AddArgument($AnonKey).AddArgument($imgB64)
    $jobs += [pscustomobject]@{ Pipe = $ps; Handle = $ps.BeginInvoke() }
}

$results = foreach ($j in $jobs) {
    $j.Pipe.EndInvoke($j.Handle)
    $j.Pipe.Dispose()
}
$totalSw.Stop()
$pool.Close()
$pool.Dispose()

$results | Sort-Object Id | Format-Table -AutoSize
$okCount = @($results | Where-Object { $_.Status -eq 200 }).Count
$avgMs = [Math]::Round(($results | Measure-Object -Property Ms -Average).Average, 0)
Write-Host "Summary: $okCount / $Concurrency succeeded | Wall-clock: $($totalSw.ElapsedMilliseconds) ms | Avg latency: $avgMs ms" -ForegroundColor Green
$firstErr = $results | Where-Object { $_.Status -ne 200 -and $_.Error } | Select-Object -First 1
if ($firstErr) { Write-Host "`nDiagnostic Response (Request #$($firstErr.Id)):`n$($firstErr.Error)" -ForegroundColor Yellow }
