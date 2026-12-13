@echo off
setlocal
echo Generating environment diagnostics...
if not exist "%~dp0packaging\windows\environment\Diagnose-Environment.ps1" (
  echo Diagnostic script is missing. Run git pull and retry.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0packaging\windows\environment\Diagnose-Environment.ps1"
echo.
echo The report has been opened in Notepad.
pause
exit /b %errorlevel%
