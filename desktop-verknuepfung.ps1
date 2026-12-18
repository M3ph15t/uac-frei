# Legt eine Verknüpfung zu UAC-Frei auf den Desktop. Arbeitet relativ zum eigenen Ordner –
# nach dem Verschieben des Werkzeugs einfach erneut aufrufen.
# Aufruf: Rechtsklick auf „Verknuepfung-auf-Desktop.cmd“ oder
#         powershell -NoProfile -ExecutionPolicy Bypass -File desktop-verknuepfung.ps1

[CmdletBinding()]
param([switch]$Entfernen)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'kern.ps1')

$desktop = [Environment]::GetFolderPath('Desktop')
$lnk = Join-Path $desktop 'UAC-Frei.lnk'

if ($Entfernen) {
    if (Test-Path -LiteralPath $lnk) { Remove-Item -LiteralPath $lnk -Force; Write-Host "Entfernt: $lnk" }
    else { Write-Host 'Auf dem Desktop liegt keine Verknüpfung.' }
    return
}

$starter = Join-Path $PSScriptRoot 'starter.ps1'
if (-not (Test-Path -LiteralPath $starter)) { throw "starter.ps1 fehlt neben diesem Skript: $PSScriptRoot" }

Setze-Verknuepfung $lnk @{
    Ziel          = Join-Path $PSHOME 'powershell.exe'
    Argumente     = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$starter`""
    Arbeitsordner = $PSScriptRoot
    Symbol        = (Join-Path $env:WINDIR 'System32\imageres.dll') + ',73'   # UAC-Schild
    Beschreibung  = 'Programme ohne UAC-Abfrage starten (geplante Aufgaben verwalten)'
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

Write-Host "Angelegt: $lnk"
Write-Host "  Ziel:   $(Join-Path $PSHOME 'powershell.exe')"
Write-Host "  Startet: $starter"
