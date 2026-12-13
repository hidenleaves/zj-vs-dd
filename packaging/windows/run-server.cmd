@echo off
cd /d "%~dp0"
echo UDP 24760 - http://127.0.0.1:8080/
"versus.exe" --headless --main-pack "%~dp0versus.pck" --log-file "%~dp0server.log" -- --server --port 24760 --panel 8080 --panel-bind 127.0.0.1
pause
