# UAC-Frei – Starter: fordert einmal Adminrechte an und öffnet dann die Oberfläche.
# Fehler beim Start werden als Meldung gezeigt (das Konsolenfenster ist ausgeblendet).

$ErrorActionPreference = 'Stop'

function Test-Erhoeht {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Zeige-Meldung([string]$Text, [string]$Art = 'Error') {
    Add-Type -AssemblyName System.Windows.Forms
    [void][Windows.Forms.MessageBox]::Show($Text, 'UAC-Frei', 'OK', $Art)
}

if (-not (Test-Erhoeht)) {
    try {
        Start-Process -FilePath (Join-Path $PSHOME 'powershell.exe') -Verb RunAs -ArgumentList @(
            '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', $PSCommandPath)
    } catch {
        Zeige-Meldung 'UAC-Frei braucht Adminrechte, um geplante Aufgaben anzulegen. Die Abfrage wurde abgebrochen.' 'Warning'
    }
    exit
}

try {
    & (Join-Path $PSScriptRoot 'uac-frei.ps1')
} catch {
    Zeige-Meldung ("UAC-Frei konnte nicht starten:`n`n" + $_.Exception.Message + "`n`n" + $_.ScriptStackTrace)
}
