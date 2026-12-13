@echo off
set "APP_ROOT=%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%APP_ROOT%environment\Diagnose-Environment.ps1"
exit /b %errorlevel%
