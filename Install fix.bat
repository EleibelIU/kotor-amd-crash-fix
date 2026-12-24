@echo off
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0kotor-amd-crash-fix.ps1" -Action Apply -Path "%~1"
set RC=%ERRORLEVEL%
pause
exit /b %RC%
