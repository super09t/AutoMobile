$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

function Write-Step([string]$message) {
    Write-Host "[doctor] $message" -ForegroundColor Cyan
}

function Resolve-ProjectPath([string]$pathValue) {
    if ([string]::IsNullOrWhiteSpace($pathValue)) {
        return $null
    }
    if ([System.IO.Path]::IsPathRooted($pathValue)) {
        return $pathValue
    }
    return Join-Path $root $pathValue
}

$configPath = Join-Path $root "config.json"
$templatePath = Join-Path $root "config.template.json"

if (-not (Test-Path -LiteralPath $configPath)) {
    if (Test-Path -LiteralPath $templatePath) {
        Copy-Item -Force $templatePath $configPath
        Write-Warning "Da tao config.json tu template. Hay sua phone_serial roi chay lai doctor."
    } else {
        throw "Khong tim thay config.json va config.template.json"
    }
}

$config = Get-Content -Raw $configPath | ConvertFrom-Json
$adbPath = Resolve-ProjectPath $config.adb_path
$scrcpyPath = Resolve-ProjectPath $config.scrcpy_path
$venvPython = Join-Path $root "env\Scripts\python.exe"
$envSerial = [string]$env:ADB_SERIAL
$cfgSerial = [string]$config.phone_serial
$serial = if (-not [string]::IsNullOrWhiteSpace($envSerial) -and $envSerial.Trim() -ne "YOUR_DEVICE_SERIAL") {
    $envSerial.Trim()
} else {
    $cfgSerial.Trim()
}

Write-Step "Kiem tra Python env"
if (-not (Test-Path -LiteralPath $venvPython)) {
    throw "Thieu venv Python: $venvPython. Chay .\setup.ps1 truoc."
}
& $venvPython --version

Write-Step "Kiem tra thu vien Python"
& $venvPython -c "import cv2, numpy, mss, pyautogui, PIL; print('python-deps: OK')"

Write-Step "Kiem tra adb/scrcpy"
if (-not (Test-Path -LiteralPath $adbPath)) {
    throw "Khong tim thay adb.exe: $adbPath"
}
if (-not (Test-Path -LiteralPath $scrcpyPath)) {
    throw "Khong tim thay scrcpy.exe: $scrcpyPath"
}
Write-Host "adb: $adbPath"
Write-Host "scrcpy: $scrcpyPath"

Write-Step "Kiem tra ket noi USB"
& $adbPath start-server | Out-Host
$adbOut = & $adbPath devices
$adbOut | Out-Host

$online = @()
foreach ($line in $adbOut) {
    if ($line -match "^([\w\.:\-]+)\s+device$") {
        $online += $matches[1]
    }
}

if ($serial -eq "YOUR_DEVICE_SERIAL") {
    Write-Warning "config.json dang de YOUR_DEVICE_SERIAL"
    if ($online.Count -gt 0) {
        Write-Host "Goi y serial dang online:" -ForegroundColor Yellow
        $online | ForEach-Object { Write-Host "- $_" }
    }
    exit 0
}

Write-Host "Serial dang dung: $serial"
if ($online -notcontains $serial) {
    Write-Warning "Serial '$serial' chua online. Kiem tra cap USB, USB debugging, va pop-up Allow RSA tren dien thoai."
    exit 1
}

Write-Step "Chay test chup man hinh"
$env:ADB_SERIAL = $serial
& $venvPython (Join-Path $root "src\lineagew_usb_bot_starter.py") --once --no-scrcpy
if ($LASTEXITCODE -ne 0) {
    throw "Starter script test that bai"
}

Write-Host "[doctor] OK - moi thu san sang." -ForegroundColor Green
