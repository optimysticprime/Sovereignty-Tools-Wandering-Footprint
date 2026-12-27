@echo off
REM Wandering Home Directory - Voice Vault
REM Launches the guided PowerShell script with execution policy bypass
REM so the user does not have to fight Windows about running scripts.

cd /d "%~dp0"
title WHD Voice Vault

PowerShell -NoProfile -ExecutionPolicy Bypass -File "%~dp0voice-vault.ps1"

echo.
echo Press any key to close this window.
pause >nul
