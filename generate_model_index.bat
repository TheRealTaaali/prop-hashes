@echo off
setlocal EnableExtensions

REM ---- EDIT THIS ----
set "ROOT=PATH_GOES_HERE"

REM Output JSON next to this bat
set "OUT=%~dp0model_index.json"

REM Log in TEMP (guaranteed writable)
set "LOG=%TEMP%\prop_hashes_generate_model_index.log"

echo [INFO] BAT folder: "%~dp0"
echo [INFO] ROOT      : "%ROOT%"
echo [INFO] OUT       : "%OUT%"
echo [INFO] LOG       : "%LOG%"
echo.

REM Create the log first
> "%LOG%" (
  echo ==========================================
  echo Generating model_index.json
  echo ROOT: "%ROOT%"
  echo OUT : "%OUT%"
  echo TIME: %date% %time%
  echo ==========================================
  echo.
)

if not exist "%ROOT%" (
  echo [ERROR] ROOT path not found: "%ROOT%" >> "%LOG%"
  echo [ERROR] ROOT path not found: "%ROOT%"
  echo Log: "%LOG%"
  pause
  exit /b 1
)

if not exist "%~dp0generate_model_index.ps1" (
  echo [ERROR] Missing generate_model_index.ps1 next to the BAT >> "%LOG%"
  echo [ERROR] Missing generate_model_index.ps1 next to the BAT
  echo Put it here: "%~dp0"
  echo Log: "%LOG%"
  pause
  exit /b 1
)

echo [INFO] Running PowerShell... this can take a bit
powershell -NoProfile -ExecutionPolicy Bypass ^
  -File "%~dp0generate_model_index.ps1" ^
  -Root "%ROOT%" ^
  -Out "%OUT%" ^
  >> "%LOG%" 2>&1

set "EC=%ERRORLEVEL%"
echo.>>"%LOG%"
echo ExitCode: %EC%>>"%LOG%"

echo.
echo Finished with ExitCode: %EC%
echo Log file is here:
echo %LOG%
echo.

powershell -NoProfile -Command "Get-Content -LiteralPath '%LOG%' -Tail 80"
pause
endlocal
exit /b %EC%
