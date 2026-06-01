param(
    [Parameter(Mandatory = $true)]
    [string]$Serial
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$configPath = Join-Path $root "config.json"
$templatePath = Join-Path $root "config.template.json"

if (-not (Test-Path -LiteralPath $configPath)) {
    if (-not (Test-Path -LiteralPath $templatePath)) {
        throw "Khong tim thay config.json hoac config.template.json"
    }
    Copy-Item -Force $templatePath $configPath
}

$config = Get-Content -Raw $configPath | ConvertFrom-Json
$config.phone_serial = $Serial

$config | ConvertTo-Json -Depth 5 | Set-Content -Encoding ASCII $configPath
Write-Host "Da cap nhat phone_serial=$Serial trong config.json" -ForegroundColor Green
