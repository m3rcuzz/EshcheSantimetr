@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "game=%~dp0EshcheSantimetr.exe"
if not exist "%game%" goto :missing
if not exist "%~dp0EshcheSantimetr.pck" goto :missing
set "port=%~1"
if not defined port set "port=7777"

start "Just One More Inch - Host" /D "%~dp0." "%game%" --position 24,60 -- --host --port "%port%" --test-mode --low-graphics --auto-start
if errorlevel 1 exit /b 1
start "Just One More Inch - Client" /D "%~dp0." "%game%" --position 404,96 -- --join 127.0.0.1 --port "%port%" --test-mode --low-graphics --auto-start
exit /b %errorlevel%

:missing
echo Extract EshcheSantimetr.exe, EshcheSantimetr.pck and this launcher into the same folder.
exit /b 1
