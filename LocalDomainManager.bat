@echo off
set SCRIPT=C:\local-dev\LocalDomainManager\LocalDomainManager.ps1

net session >nul 2>&1
if %errorlevel% neq 0 (
    echo Requesting Administrator permission...
    powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process powershell.exe -Verb RunAs -ArgumentList '-NoProfile -ExecutionPolicy Bypass -STA -NoExit -File ""%SCRIPT%""'"
    exit /b
)

powershell -NoProfile -ExecutionPolicy Bypass -STA -NoExit -File "%SCRIPT%"