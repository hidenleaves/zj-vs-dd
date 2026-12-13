@echo off
REM 在项目目录启动 Claude Code，并强制非 auto 的权限模式
REM 之所以要固定 cwd + 显式模式：权限模式在启动时读取，cwd 决定加载哪个 .claude\settings.local.json
cd /d "%~dp0"
echo [claude] cwd = %CD%
echo [claude] permission-mode = acceptEdits
claude --permission-mode acceptEdits %*
