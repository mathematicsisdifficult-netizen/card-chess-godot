param(
    [string]$Prompt = "Epic orchestral video game opening theme for an action RPG, featuring a heroic battle against a colossal stone golem. Dramatic brass, sweeping strings, thundering war drums, and powerful English vocals/lyrics about rising up to shatter the ancient giant.",
    [string]$OutputPrefix = "golem_rpg_opening",
    [string]$OutputDir = "d:\Task",
    [ValidateSet("clip", "pro", "google/lyria-3-clip-preview", "google/lyria-3-pro-preview")]
    [string]$Model = "clip"
)

$ErrorActionPreference = "Stop"

$modelMap = @{
    "clip"                        = "google/lyria-3-clip-preview"
    "pro"                         = "google/lyria-3-pro-preview"
    "google/lyria-3-clip-preview" = "google/lyria-3-clip-preview"
    "google/lyria-3-pro-preview"  = "google/lyria-3-pro-preview"
}
$resolvedModel = $modelMap[$Model]

# 1. Load OpenRouter API Key from env or Cline secrets.json
$apiKey = $env:OPENROUTER_API_KEY
if (-not $apiKey) {
    $clineSecretsPath = Join-Path $env:USERPROFILE ".cline\data\secrets.json"
    if (Test-Path $clineSecretsPath) {
        $secrets = Get-Content $clineSecretsPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $apiKey = $secrets.openRouterApiKey
    }
}

if (-not $apiKey) {
    throw "OpenRouter API key not found. Set OPENROUTER_API_KEY or configure Cline."
}

if (-not (Test-Path $OutputDir)) {
    New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
}

# 2. Build SSE streaming request payload with audio modality
$payload = @{
    model      = $resolvedModel
    modalities = @("text", "audio")
    audio      = @{
        format = "mp3"
    }
    stream     = $true
    messages   = @(
        @{
            role    = "user"
            content = $Prompt
        }
    )
} | ConvertTo-Json -Depth 10

$requestBytes = [System.Text.Encoding]::UTF8.GetBytes($payload)

Write-Host "Calling OpenRouter API ($resolvedModel, streaming audio)..."

Add-Type -AssemblyName System.Net.Http
$httpClient = New-Object System.Net.Http.HttpClient
$httpClient.Timeout = [TimeSpan]::FromMinutes(5)
$httpClient.DefaultRequestHeaders.Authorization = New-Object System.Net.Http.Headers.AuthenticationHeaderValue("Bearer", $apiKey)

$content = New-Object System.Net.Http.ByteArrayContent(,$requestBytes)
$content.Headers.ContentType = [System.Net.Http.Headers.MediaTypeHeaderValue]::Parse("application/json; charset=utf-8")

$requestMsg = New-Object System.Net.Http.HttpRequestMessage([System.Net.Http.HttpMethod]::Post, "https://openrouter.ai/api/v1/chat/completions")
$requestMsg.Content = $content

$response = $httpClient.SendAsync($requestMsg, [System.Net.Http.HttpCompletionOption]::ResponseHeadersRead).Result

if (-not $response.IsSuccessStatusCode) {
    $errBody = $response.Content.ReadAsStringAsync().Result
    throw "API Error ($($response.StatusCode)): $errBody"
}

$stream = $response.Content.ReadAsStreamAsync().Result
$reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::UTF8)

$audioBase64Builder = New-Object System.Text.StringBuilder
$textBuilder = New-Object System.Text.StringBuilder
$audioFormat = "mp3"
$chunkCount = 0

try {
    while (-not $reader.EndOfStream) {
        $line = $reader.ReadLine()
        if ([string]::IsNullOrWhiteSpace($line)) { continue }
        if (-not $line.StartsWith("data: ")) { continue }

        $jsonStr = $line.Substring(6).Trim()
        if ($jsonStr -eq "[DONE]") { break }

        $chunk = $jsonStr | ConvertFrom-Json
        if ($chunk.error) {
            throw "Stream Error: $($chunk.error | ConvertTo-Json -Depth 5)"
        }

        if ($chunk.choices -and $chunk.choices.Count -gt 0) {
            $delta = $chunk.choices[0].delta
            if ($delta) {
                if ($delta.content) {
                    [void]$textBuilder.Append($delta.content)
                }
                if ($delta.audio) {
                    if ($delta.audio.data) {
                        [void]$audioBase64Builder.Append($delta.audio.data)
                        $chunkCount++
                    }
                    if ($delta.audio.transcript) {
                        [void]$textBuilder.Append($delta.audio.transcript)
                    }
                    if ($delta.audio.format) {
                        $audioFormat = $delta.audio.format
                    }
                }
            }
        }
    }
}
finally {
    $reader.Dispose()
    $stream.Dispose()
    $response.Dispose()
    $httpClient.Dispose()
}

$fullText = $textBuilder.ToString().Trim()
if ($fullText) {
    $lyricsPath = Join-Path $OutputDir "${OutputPrefix}_lyrics.txt"
    $fullText | Set-Content -Path $lyricsPath -Encoding UTF8
    Write-Host "Saved text/lyrics: $lyricsPath"
}

$fullBase64 = $audioBase64Builder.ToString()
if ($fullBase64.Length -gt 0) {
    if ($fullBase64 -match "^data:audio/([^;]+);base64,(.+)$") {
        $audioFormat = $Matches[1] -replace "mpeg", "mp3"
        $fullBase64 = $Matches[2]
    }
    $audioBytes = [Convert]::FromBase64String($fullBase64)
    $outPath = Join-Path $OutputDir "${OutputPrefix}.${audioFormat}"
    [System.IO.File]::WriteAllBytes($outPath, $audioBytes)
    Write-Host "Saved audio ($chunkCount chunks, $($audioBytes.Length) bytes): $outPath"
} else {
    Write-Warning "No audio chunks received in stream."
}
