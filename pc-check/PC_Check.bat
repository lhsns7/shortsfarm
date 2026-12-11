@echo off
rem ShortsFarm PC check - reads PC info only, installs nothing, sends nothing.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0pc_check.ps1"
echo.
pause
