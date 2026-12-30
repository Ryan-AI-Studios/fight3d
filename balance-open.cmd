@echo off
setlocal
rem Writes the two balance tables from the game's numbers and opens them.
cd /d "%~dp0"
node tools\balance.mjs out
if errorlevel 1 goto stop
start "" ".local\balance\fighters.csv"
start "" ".local\balance\moves.csv"
echo.
echo Change the numbers, save in Excel as CSV, then run balance-save.cmd.
:stop
pause
