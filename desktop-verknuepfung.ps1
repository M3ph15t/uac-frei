# Legt eine Verknüpfung zu UAC-Frei auf den Desktop. Arbeitet relativ zum eigenen Ordner –
# nach dem Verschieben des Werkzeugs einfach erneut aufrufen.
# Aufruf: Rechtsklick auf „Verknuepfung-auf-Desktop.cmd“ oder
#         powershell -NoProfile -ExecutionPolicy Bypass -File desktop-verknuepfung.ps1
# -Sprache auto|de|en: Sprache der Ausgabe; ohne Angabe gilt die gespeicherte Wahl, sonst die von Windows.
# -Ziel <Datei.lnk>:   an einen frei gewählten Ort schreiben (für Tests)

[CmdletBinding()]
param([switch]$Entfernen, [string]$Ziel, [ValidateSet('auto', 'de', 'en')][string]$Sprache)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'kern.ps1')
if ($Sprache) { Setze-Sprache $Sprache }

$desktop = [Environment]::GetFolderPath('Desktop')
$lnk = if ($Ziel) { $Ziel } else { Join-Path $desktop 'UAC-Frei.lnk' }

if ($Entfernen) {
    if (Test-Path -LiteralPath $lnk) { Remove-Item -LiteralPath $lnk -Force; Write-Host (T 'Entfernt: {0}' $lnk) }
    else { Write-Host (T 'Auf dem Desktop liegt keine Verknüpfung.') }
    return
}

$starter = Join-Path $PSScriptRoot 'starter.ps1'
if (-not (Test-Path -LiteralPath $starter)) { throw (T 'starter.ps1 fehlt neben diesem Skript: {0}' $PSScriptRoot) }

# Windows PowerShell 5.1 ist in jedem Windows enthalten (auch wenn dieses Skript unter PowerShell 7 läuft)
$powershell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'

Setze-Verknuepfung $lnk @{
    Ziel          = $powershell
    Argumente     = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$starter`""
    Arbeitsordner = $PSScriptRoot
    Symbol        = (Join-Path $env:WINDIR 'System32\imageres.dll') + ',73'   # UAC-Schild
    Beschreibung  = T 'Programme ohne UAC-Abfrage starten (geplante Aufgaben verwalten)'
    Fensterstil   = 7
}

# „Als Administrator ausführen“ in der .lnk setzen (Bit 0x20 im Header).
# Dann fragt der Explorer selbst einmal nach – ohne diesen Zwischenschritt würde
# starter.ps1 erst eine zweite PowerShell erhöht nachstarten.
$bytes = [IO.File]::ReadAllBytes($lnk)
if ($bytes.Length -gt 0x15) {
    $bytes[0x15] = $bytes[0x15] -bor 0x20
    [IO.File]::WriteAllBytes($lnk, $bytes)
}

Write-Host (T 'Angelegt: {0}' $lnk)
Write-Host (T '  Ziel:   {0}' $powershell)
Write-Host (T '  Startet: {0}' $starter)
