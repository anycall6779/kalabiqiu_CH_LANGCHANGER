@echo off
setlocal
echo ========================================
echo   Strinova Korean Patch 26SP6 (863494)
echo ========================================
echo Auto-detecting the game folder...
echo.
if "%~1"=="" (
  powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0launch_patch.ps1"
) else (
  powershell.exe -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0launch_patch.ps1" -GameRoot "%~1"
)
set "rc=%ERRORLEVEL%"
echo.
if "%rc%"=="0" (
  echo [OK] Patch installation completed.
) else (
  echo [FAILED] Patch failed with exit code %rc%.
  echo.
)
echo.
pause
endlocal & exit /b %rc%
