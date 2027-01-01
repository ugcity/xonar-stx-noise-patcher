@echo off
setlocal EnableExtensions DisableDelayedExpansion
if not exist "%~dp0run-patch.cmd" (
    echo.
    echo   Restore cannot start. The file run-patch.cmd is missing.
    echo.
    echo   Extract the whole ZIP first.
    echo   Keep both command files next to the patcher folder.
    echo.
    pause
    exit /b 1
)
set "XONAR_RESTORE_ONLY=1"
"%~dp0run-patch.cmd"
