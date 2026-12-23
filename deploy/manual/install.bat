@echo off
REM DIBANGKITKAN dari deploy/deploy.yaml oleh bidics-deploykit - jangan ubah manual (ubah deploy.yaml lalu jalankan `deploykit render`).
REM sample-deploy (aplikasi latihan deploy) - pembungkus cmd untuk install.ps1 (logika ada di install.ps1).
REM   install.bat [up|status|logs|down]
setlocal
set "ACTION=%~1"
if "%ACTION%"=="" set "ACTION=up"
where powershell >nul 2>&1 || (echo GAGAL: PowerShell tidak ditemukan & exit /b 1)
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1" %ACTION%
exit /b %ERRORLEVEL%
