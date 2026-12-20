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
if not exist "%GODOT_BIN%" (
  echo Development runtime not found. Downloading the complete player package.
  call "%~dp0download-complete-package.cmd"
  exit /b %errorlevel%
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\start.ps1" -GodotBin "%GODOT_BIN%" -LocalDuel
exit /b %errorlevel%
