@echo off
setlocal
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\preview-mobile.ps1" %*
exit /b %errorlevel%
