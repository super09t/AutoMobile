@echo off
setlocal
cd /d "%~dp0"

set "PYTHON=D:\Automobile\env\Scripts\python.exe"
if not exist "%PYTHON%" (
  echo Khong tim thay Python venv: %PYTHON%
  pause
  exit /b 1
)

"%PYTHON%" src\lineagew_usb_bot_starter.py
set "EC=%ERRORLEVEL%"
if not "%EC%"=="0" (
  echo.
  echo Script loi, nhan phim bat ky de dong...
  pause >nul
)
exit /b %EC%
