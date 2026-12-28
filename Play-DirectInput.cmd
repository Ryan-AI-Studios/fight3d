@echo off
setlocal
rem Starts the game using the older Windows controller route, for this launch
rem only. Use it when Play.cmd does not hear a controller at all.
set "SDL_XINPUT_ENABLED=0"
call "%~dp0Play.cmd" %*
exit /b %errorlevel%
