@echo off
setlocal
rem Writes the two balance tables from the game's numbers and opens them.
cd /d "%~dp0"
rem With --dry it only says what it would open.
set "OPEN=start"
if "%~1"=="--dry" set "OPEN=echo start"
node tools\balance.mjs out
if errorlevel 1 goto stop
%OPEN% "" ".local\balance\fighters.csv"
%OPEN% "" ".local\balance\moves.csv"
echo.
echo Change the numbers, save in Excel as CSV, then run balance-save.cmd.
:stop
pause
