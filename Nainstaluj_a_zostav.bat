@echo off
rem Chameo - stiahne potrebne nastroje a zostavi appku (Windows).
rem Spusti dvojklikom. Pred instalaciou ukaze zoznam a opyta sa.
rem Volitelne: Nainstaluj_a_zostav.bat -ToolsDir D:\dev
cd /d "%~dp0"
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\setup_windows.ps1" %*
echo.
pause
