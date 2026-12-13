@echo off
set "APP_ROOT=%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%APP_ROOT%environment\Launch-Game.ps1"
exit /b %errorlevel%
