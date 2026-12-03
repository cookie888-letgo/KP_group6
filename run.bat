@echo off
chcp 65001 >nul
cd /d "%~dp0"

rem ---- 1. If swipl is in PATH, use it directly ----
where swipl >nul 2>nul
if %errorlevel%==0 (
    swipl -q -g "start,halt" clockwork_vault.pl
    goto finish
)

rem ---- 2. Then try common install locations ----
if exist "D:\Tools\swipl\bin\swipl.exe" (
    "D:\Tools\swipl\bin\swipl.exe" -q -g "start,halt" clockwork_vault.pl
    goto finish
)
if exist "C:\Program Files\swipl\bin\swipl.exe" (
    "C:\Program Files\swipl\bin\swipl.exe" -q -g "start,halt" clockwork_vault.pl
    goto finish
)

rem ---- 3. Not found: show install hint ----
echo [!] SWI-Prolog not found on this computer.
echo     1. Download it from https://www.swi-prolog.org/download/stable
echo     2. During install, allow it to be added to PATH
echo     3. Then double-click run.bat again
set "EXIT_CODE=1"
goto done

:finish
set "EXIT_CODE=%ERRORLEVEL%"
:done
pause
exit /b %EXIT_CODE%
