@echo off
rem Startet UAC-Frei. Fragt einmal nach Adminrechten (zum Anlegen geplanter Aufgaben).
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "%~dp0starter.ps1" %*
