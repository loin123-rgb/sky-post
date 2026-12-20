@echo off
chcp 65001 >nul
cd /d "%~dp0"
where node >nul 2>&1
if %errorlevel%==0 (
  start "" http://localhost:8765
  node server.js
) else (
  powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0local-server.ps1"
)
