@echo off
chcp 65001 >nul
setlocal
if exist "%~dp0versus.exe" if exist "%~dp0versus.pck" (
  if exist "%~dp0launch-game.cmd" (
    call "%~dp0launch-game.cmd"
    exit /b %errorlevel%
  )
  start "" "%~dp0versus.exe"
  exit /b 0
)
if not defined GODOT_BIN if exist "C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe" set "GODOT_BIN=C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe"
if not defined GODOT_BIN if exist "C:\Godot\Godot_v4.8-stable_win64_console.exe" set "GODOT_BIN=C:\Godot\Godot_v4.8-stable_win64_console.exe"
if defined GODOT_BIN if exist "%GODOT_BIN%" (
  powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\start.ps1" -GodotBin "%GODOT_BIN%"
  exit /b %errorlevel%
)
echo Local Godot 4.8 stable was not found. Downloading the published player package instead.
call "%~dp0download-complete-package.cmd"
exit /b %errorlevel%
