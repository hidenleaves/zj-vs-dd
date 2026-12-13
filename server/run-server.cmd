@echo off
setlocal
cd /d "%~dp0"
title zj vs dd room server
if not exist "logs" mkdir "logs"
set "GODOT=%~dp0Godot\Godot_v4.8-stable_win64_console.exe"
if not exist "%GODOT%" (
  echo [ERROR] Godot not found: %GODOT%
  pause
  exit /b 1
)
if not exist "app\.godot\imported" (
  echo [FIRST RUN] Importing assets. This can take a minute...
  "%GODOT%" --headless --path "%~dp0app" --editor --import --log-file "%~dp0logs\import.log"
  if errorlevel 1 (
    echo [ERROR] Import failed. See logs\import.log
    pause
    exit /b 1
  )
)
:loop
echo [%date% %time%] start >> "%~dp0logs\history.log"
"%GODOT%" --headless --path "%~dp0app" --log-file "%~dp0logs\server.log" -- --server --port 24760 --panel 8080 --panel-bind 127.0.0.1
set "CODE=%errorlevel%"
echo [%date% %time%] stopped code=%CODE% >> "%~dp0logs\history.log"
echo.
echo Server stopped (code %CODE%). Restarting in 3 seconds. Press Ctrl+C to stop.
timeout /t 3 /nobreak >nul
goto loop
