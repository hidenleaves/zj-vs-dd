@echo off
setlocal
if exist "%~dp0versus.exe" if exist "%~dp0versus.pck" (
  if exist "%~dp0launch-game.cmd" (
    call "%~dp0launch-game.cmd"
    exit /b %errorlevel%
  )
  start "" "%~dp0versus.exe"
  exit /b 0
)
echo This is a source checkout. The game runtime is stored in the latest release package.
echo Downloading and extracting the latest complete Windows build now.
call "%~dp0download-complete-package.cmd"
exit /b %errorlevel%
