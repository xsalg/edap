@echo off
setlocal

if /I "%~1"=="--help" goto :help

set "DRY_RUN="
if /I "%~1"=="--dry-run" set "DRY_RUN=1"

for %%I in ("%~dp0.") do set "ROOT=%%~fI"

set "BACKEND_DIR=%ROOT%\edap-backend"
set "ADMIN_DIR=%ROOT%\edap-vue-admin"
set "DASHBOARD_DIR=%ROOT%\edap-vue-dashboard"
set "VENV_PYTHON=%ROOT%\.venv\Scripts\python.exe"
set "PYTHON=python"
set "NPM=npm.cmd"

if exist "%VENV_PYTHON%" (
  set "PYTHON=%VENV_PYTHON%"
) else (
  call :require_cmd python "python" || exit /b 1
)

call :require_cmd "%NPM%" "npm.cmd" || exit /b 1
call :require_dir "%BACKEND_DIR%" "edap-backend" || exit /b 1
call :require_dir "%ADMIN_DIR%" "edap-vue-admin" || exit /b 1
call :require_dir "%DASHBOARD_DIR%" "edap-vue-dashboard" || exit /b 1

echo Root: %ROOT%
echo.

call :start_service 5000 "EDAP Backend :5000" "%BACKEND_DIR%" "\"%PYTHON%\" main.py"
call :start_service 3000 "EDAP Admin :3000" "%ADMIN_DIR%" "%NPM% run dev -- --host 127.0.0.1 --port 3000"
call :start_service 8080 "EDAP Dashboard :8080" "%DASHBOARD_DIR%" "%NPM% run dev -- --host 127.0.0.1 --port 8080"

echo.
echo Admin     http://127.0.0.1:3000
echo Dashboard http://127.0.0.1:8080
echo Backend   http://127.0.0.1:5000
echo.
echo Use Ctrl+C in each service window to stop it.
exit /b 0

:help
echo Usage:
echo   start-edap-all.cmd
echo   start-edap-all.cmd --dry-run
exit /b 0

:require_dir
if exist "%~1" exit /b 0
echo [ERROR] Missing directory: %~2
echo         %~1
exit /b 1

:require_cmd
where %~1 >nul 2>nul
if %errorlevel%==0 exit /b 0
echo [ERROR] Required command not found: %~2
exit /b 1

:start_service
setlocal
set "PORT=%~1"
set "TITLE=%~2"
set "WORKDIR=%~3"
set "COMMAND=%~4"

powershell -NoProfile -Command "$conn = Get-NetTCPConnection -State Listen -LocalPort %PORT% -ErrorAction SilentlyContinue; if ($conn) { exit 0 } else { exit 1 }" >nul 2>nul
if %errorlevel%==0 (
  echo [SKIP] Port %PORT% is already listening. %TITLE%
  endlocal
  exit /b 0
)

if defined DRY_RUN (
  echo [DRY ] start "%TITLE%" cmd /k "cd /d ""%WORKDIR%"" ^&^& %COMMAND%"
  endlocal
  exit /b 0
)

echo [START] %TITLE%
start "%TITLE%" cmd /k "cd /d ""%WORKDIR%"" && %COMMAND%"
endlocal
exit /b 0
