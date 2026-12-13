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
if not defined GODOT_BIN set "GODOT_BIN=C:\全局工具\godot-4.8-stable\app\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT_BIN%" (
  echo Godot 4.8 stable not found. Set GODOT_BIN to the official executable.
  pause
  exit /b 1
)
"%GODOT_BIN%" --version | findstr /b /c:"4.8.stable." >nul
if errorlevel 1 (
  echo Expected Godot 4.8 stable. Please check GODOT_BIN.
  pause
  exit /b 1
)
if not exist "%~dp0artifacts" mkdir "%~dp0artifacts"
"%GODOT_BIN%" --headless --path "%~dp0." --editor --import --log-file "%~dp0artifacts\import.log"
if errorlevel 1 exit /b 1
findstr /b /c:"SCRIPT ERROR:" /c:"ERROR:" "%~dp0artifacts\import.log" >nul
if not errorlevel 1 (
  echo Godot import logged errors. See artifacts\import.log.
  exit /b 1
)
"%GODOT_BIN%" --path "%~dp0." --log-file "%~dp0artifacts\arena.log" res://scenes/arena.tscn
