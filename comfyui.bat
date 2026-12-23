@echo off
rem ComfyUI MMH3 on Modal — one-command launcher (Windows).
rem
rem   comfyui.bat start   Deploy (or wake) the app and print the URL
rem   comfyui.bat stop    Stop all containers (GPU billing stops)
rem   comfyui.bat logs    Tail app logs
rem   comfyui.bat url     Print the URL
setlocal
cd /d "%~dp0"

set "APP_NAME=comfyui-mmh3"
set "URL=https://huchukato--comfyui-mmh3-comfyui.us-east.modal.run"

where uv >nul 2>&1
if %errorlevel%==0 goto have_uv
where modal >nul 2>&1
if %errorlevel%==0 goto have_modal
if exist .venv\Scripts\modal.exe goto have_venv

echo modal CLI not found — creating .venv and installing it...
python -m venv .venv
if errorlevel 1 (echo Python not found on PATH.& exit /b 1)
.venv\Scripts\pip install -q modal
if errorlevel 1 exit /b 1
set "MODAL=.venv\Scripts\modal.exe"
goto dispatch

:have_uv
set "MODAL=uv run modal"
goto dispatch
:have_modal
set "MODAL=modal"
goto dispatch
:have_venv
set "MODAL=.venv\Scripts\modal.exe"

:dispatch
if "%~1"=="start" goto start
if "%~1"=="stop" goto stop
if "%~1"=="logs" goto logs
if "%~1"=="url" goto url
echo Usage: comfyui.bat {start^|stop^|logs^|url}
exit /b 1

:start
%MODAL% profile current >nul 2>&1
if errorlevel 1 (
    echo Modal auth needed — opening browser login...
    %MODAL% setup
    if errorlevel 1 exit /b 1
)
%MODAL% deploy modal_app.py
if errorlevel 1 exit /b 1
echo.
echo ComfyUI MMH3: %URL%
echo First open = cold start (~2-3 min). Stop billing with: comfyui.bat stop
exit /b 0

:stop
%MODAL% app stop %APP_NAME% -y
if errorlevel 1 exit /b 1
echo Stopped — GPU billing off. Models stay on the volume.
exit /b 0

:logs
%MODAL% app logs %APP_NAME%
exit /b 0

:url
echo %URL%
exit /b 0
