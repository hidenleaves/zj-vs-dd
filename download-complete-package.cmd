@echo off
set "APP_ROOT=%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%APP_ROOT%tools\DownloadCompletePackage.ps1"
if errorlevel 1 pause
exit /b %errorlevel%
