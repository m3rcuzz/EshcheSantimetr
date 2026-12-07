@echo off
setlocal EnableExtensions DisableDelayedExpansion
set "game=%~dp0EshcheSantimetr.exe"
if not exist "%game%" goto :missing
if not exist "%~dp0EshcheSantimetr.pck" goto :missing
set "address=%~1"
set "port=%~2"
if not defined address set "address=127.0.0.1"
if not defined port set "port=7777"

start "Just One More Inch - Client" /D "%~dp0." "%game%" -- --join "%address%" --port "%port%" --test-mode --low-graphics
exit /b %errorlevel%

:missing
echo Extract EshcheSantimetr.exe, EshcheSantimetr.pck and this launcher into the same folder.
exit /b 1
