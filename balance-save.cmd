@echo off
setlocal
rem Reads the two balance tables back into the game's numbers.
cd /d "%~dp0"
node tools\balance.mjs in
pause
