@echo off
setlocal
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" set "PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" (
 echo Windows PowerShell is required. This patch is for Windows.
 pause
 exit /b 1
)
if not exist "%~dp0launch_patch.ps1" (
 echo Please extract ALL files from the ZIP first, then run this file again.
 pause
 exit /b 1
)
"%PS%" -NoProfile -Command "if ($PSVersionTable.PSVersion.Major -lt 5) { exit 5 }"
if errorlevel 1 (
 echo Windows PowerShell 5.1 or later is required.
 pause
 exit /b 1
)
echo Auto-detecting the game folder...
"%PS%" -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0launch_patch.ps1" -GameRoot "%~1" -Action Remove
set "rc=%ERRORLEVEL%"
echo.
if "%rc%"=="0" echo [OK] Completed.
if not "%rc%"=="0" echo [STOPPED] See the message above.
pause
endlocal & exit /b %rc%
