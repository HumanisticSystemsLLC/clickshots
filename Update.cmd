@echo off
rem Double-click to get the newest version of ClickShots.
cd /d "%~dp0"
echo.
echo  Getting the newest version...
echo.
git pull --ff-only
if errorlevel 1 (
  echo.
  echo  The update did not work. Copy the text above and send it to the person who gave you ClickShots,
  echo  or open Claude Code in this folder and paste it there.
) else (
  echo.
  echo  ClickShots is up to date.
)
echo.
pause
