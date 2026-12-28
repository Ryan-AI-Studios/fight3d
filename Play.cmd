@echo off
setlocal
rem Starts the game. How Windows presents a controller is left as it is.
set "GAME_ENGINE=%~dp0.local\godot\4.8-stable\Godot_v4.8-stable_win64.exe"
if not exist "%GAME_ENGINE%" goto missing
"%GAME_ENGINE%" --path "%~dp0godot" %*
if errorlevel 1 goto failed
exit /b 0
:missing
echo The game engine has not been downloaded yet.
echo In this folder, run:  node tools\verify.mjs --setup
echo That needs Node 26 from https://nodejs.org
goto stop
:failed
echo The game stopped with an error. See the messages above.
:stop
pause
exit /b 1
