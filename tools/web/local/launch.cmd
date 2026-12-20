@echo off
setlocal
cd /d "%~dp0"
powershell.exe -NoProfile -Command "Add-Type -Path '.\local\Preview.cs'; [SixPeaksPreview]::Run((Get-Location).Path, 18761, $true)"
if errorlevel 1 pause
