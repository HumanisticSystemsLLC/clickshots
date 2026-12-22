@echo off
rem Double-click to record. Screenshots go to the "recordings" folder next to this file.
cd /d "%~dp0"
echo.
echo  ClickShots - a screenshot on every mouse click
echo.
set "NAME="
set /p "NAME= Short name for this recording (example: email-signature), then press Enter: "
if "%NAME%"=="" set "NAME=recording"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0clickshots.ps1" -Name "%NAME%" -OutRoot "%~dp0recordings" -Open
echo.
pause
