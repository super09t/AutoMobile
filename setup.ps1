param(
    [switch]$SkipWinget
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

function Write-Step([string]$message) {
    Write-Host "[setup] $message" -ForegroundColor Cyan
}

function Ensure-Directory([string]$path) {
    if (-not (Test-Path -LiteralPath $path)) {
        New-Item -ItemType Directory -Path $path | Out-Null
    }
}

function Get-PythonCommand {
    $candidates = @(
        @{ Exe = "py"; Args = @("-3.12") },
        @{ Exe = "py"; Args = @("-3") },
        @{ Exe = "python"; Args = @() }
    )

    foreach ($candidate in $candidates) {
        try {
            & $candidate.Exe @($candidate.Args) --version *> $null
            if ($LASTEXITCODE -eq 0) {
                return $candidate
            }
        } catch {
            continue
        }
    }

    throw "Khong tim thay Python launcher (py/python). Cai Python 3.12 truoc khi setup."
}

function Install-WithWinget([string]$id) {
    Write-Step "Cai package $id bang winget"
    winget install --id $id --source winget --silent --accept-source-agreements --accept-package-agreements | Out-Host
}

function Copy-ToolFromWinget([string]$exeName, [string]$idHint, [string]$destDir) {
    $wingetBase = Join-Path $env:LOCALAPPDATA "Microsoft\WinGet\Packages"
    if (-not (Test-Path -LiteralPath $wingetBase)) {
        return $false
    }

    $exe = Get-ChildItem -Path $wingetBase -Recurse -Filter $exeName -ErrorAction SilentlyContinue |
        Where-Object { $_.FullName -match [regex]::Escape($idHint) } |
        Select-Object -First 1

    if (-not $exe) {
        return $false
    }

    $srcDir = Split-Path -Parent $exe.FullName
    if (Test-Path -LiteralPath $destDir) {
        Remove-Item -Recurse -Force -LiteralPath $destDir
    }
    Copy-Item -Recurse -Force -LiteralPath $srcDir -Destination $destDir
    return $true
}

Write-Step "Tao cau truc thu muc"
Ensure-Directory (Join-Path $root "src")
Ensure-Directory (Join-Path $root "tools")
Ensure-Directory (Join-Path $root "captures")
Ensure-Directory (Join-Path $root "logs")
Ensure-Directory (Join-Path $root "templates")

$adbPath = Join-Path $root "tools\platform-tools\adb.exe"
$scrcpyPath = Join-Path $root "tools\scrcpy\scrcpy.exe"

if ((-not (Test-Path -LiteralPath $adbPath)) -or (-not (Test-Path -LiteralPath $scrcpyPath))) {
    if ($SkipWinget) {
        Write-Warning "Thieu adb/scrcpy va ban dang dung -SkipWinget. Tu copy vao tools hoac chay lai khong co -SkipWinget."
    } else {
        if (Get-Command winget -ErrorAction SilentlyContinue) {
            Install-WithWinget "Google.PlatformTools"
            Install-WithWinget "Genymobile.scrcpy"

            $okAdb = Copy-ToolFromWinget -exeName "adb.exe" -idHint "Google.PlatformTools_Microsoft.Winget.Source_8wekyb3d8bbwe" -destDir (Join-Path $root "tools\platform-tools")
            $okScrcpy = Copy-ToolFromWinget -exeName "scrcpy.exe" -idHint "Genymobile.scrcpy_Microsoft.Winget.Source_8wekyb3d8bbwe" -destDir (Join-Path $root "tools\scrcpy")

            if (-not $okAdb) {
                Write-Warning "Khong copy duoc adb.exe tu winget cache."
            }
            if (-not $okScrcpy) {
                Write-Warning "Khong copy duoc scrcpy.exe tu winget cache."
            }
        } else {
            Write-Warning "Khong co winget. Cai thu cong platform-tools + scrcpy vao tools/."
        }
    }
}

Write-Step "Khoi tao/cap nhat Python virtualenv"
$py = Get-PythonCommand
$venvPython = Join-Path $root "env\Scripts\python.exe"
if (-not (Test-Path -LiteralPath $venvPython)) {
    & $py.Exe @($py.Args) -m venv (Join-Path $root "env")
}

& $venvPython -m pip install --upgrade pip
& $venvPython -m pip install -r (Join-Path $root "requirements.txt")

if (-not (Test-Path -LiteralPath (Join-Path $root "config.json"))) {
    Write-Step "Tao config.json tu config.template.json"
    Copy-Item -Force (Join-Path $root "config.template.json") (Join-Path $root "config.json")
}

Write-Step "Setup xong"
Write-Host "- Sua config.json (phone_serial)" -ForegroundColor Green
Write-Host "- Chay: .\doctor.ps1" -ForegroundColor Green
Write-Host "- Chay: .\launch_lineagew_usb.bat" -ForegroundColor Green
