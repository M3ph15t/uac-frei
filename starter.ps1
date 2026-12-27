# UAC-Frei – Starter: fordert einmal Adminrechte an und öffnet dann die Oberfläche.
# Fehler beim Start werden als Meldung gezeigt (das Konsolenfenster ist ausgeblendet).
# -Design und -Sprache gehen an uac-frei.ps1 weiter.

param(
    [ValidateSet('auto', 'hell', 'dunkel')][string]$Design = 'auto',
    [ValidateSet('auto', 'de', 'en')][string]$Sprache
)

$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'sprache.ps1')
Setze-Sprache $Sprache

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
        $argListe = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-File', "`"$PSCommandPath`"", '-Design', $Design)
        if ($Sprache) { $argListe += @('-Sprache', $Sprache) }
        Start-Process -FilePath (Get-Process -Id $PID).Path -Verb RunAs -ArgumentList $argListe
    } catch {
        Zeige-Meldung (T 'UAC-Frei braucht Adminrechte, um geplante Aufgaben anzulegen. Die Abfrage wurde abgebrochen.') 'Warning'
    }
    exit
}

try {
    $weiter = @{ Design = $Design }
    if ($Sprache) { $weiter.Sprache = $Sprache }
    & (Join-Path $PSScriptRoot 'uac-frei.ps1') @weiter
} catch {
    Zeige-Meldung ((T 'UAC-Frei konnte nicht starten:') + "`n`n" + $_.Exception.Message + "`n`n" + $_.ScriptStackTrace)
}
