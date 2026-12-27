@echo off
rem Legt eine Verknuepfung zu UAC-Frei auf den Desktop (nach dem Verschieben erneut aufrufen).
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0desktop-verknuepfung.ps1" %*
pause
