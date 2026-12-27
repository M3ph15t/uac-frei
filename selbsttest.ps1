# UAC-Frei – Selbsttest des Kerns (ohne Oberfläche).
# Legt in einem eigenen Testordner eine Verknüpfung auf eine Kopie von notepad.exe an, baut sie um,
# prüft das Ergebnis und nimmt alles wieder zurück. Eigene Datenablage – die echte Liste bleibt unberührt.
# Braucht Adminrechte (Aufgabe anlegen). Aufruf:  powershell -NoProfile -File selbsttest.ps1
#
# -OhneAufgaben: legt keine echte Aufgabe an, sondern merkt sie sich nur im Speicher. Braucht keine
#                Adminrechte und ändert außerhalb des Testordners nichts.
# -Sprache auto|de|en: Sprache der Ausgabe

[CmdletBinding()]
param(
    [string]$TestOrdner = (Join-Path $env:TEMP ('uac-frei-test-' + (Get-Date -Format 'HHmmss'))),
    [switch]$OhneAufgaben,
    [ValidateSet('auto', 'de', 'en')][string]$Sprache
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'kern.ps1')
if ($Sprache) { Setze-Sprache $Sprache }

# Attrappen für die Aufgabenplanung. Das Modul muss vorher geladen sein: Lädt es Windows erst beim ersten
# Aufruf nach, überschreibt es bei "powershell -File" die Attrappen, und es entstünden echte Aufgaben.
if ($OhneAufgaben) {
    Import-Module ScheduledTasks
    $script:Attrappen = @{}
    function Test-Erhoeht { $true }
    function Get-ScheduledTask { param($TaskPath, $TaskName, $ErrorAction) $script:Attrappen["$TaskPath$TaskName"] }
    function Test-AufgabeVorhanden([string]$Name) { [bool](Hole-Aufgabe $Name) }
    function Register-ScheduledTask {
        param($TaskPath, $TaskName, $Action, $Principal, $Settings, $Description, [switch]$Force)
        $script:Attrappen["$TaskPath$TaskName"] = [pscustomobject]@{
            Actions = @($Action); Principal = $Principal; Settings = $Settings; Description = $Description; Triggers = @()
        }
    }
    function Unregister-ScheduledTask { param($TaskPath, $TaskName, $Confirm) $script:Attrappen.Remove("$TaskPath$TaskName") }
    function Start-ScheduledTask { throw 'Start-ScheduledTask' }
    [void](New-ScheduledTaskSettingsSet)
    foreach ($b in @('Get-ScheduledTask', 'Register-ScheduledTask', 'Unregister-ScheduledTask', 'Start-ScheduledTask')) {
        if ((Get-Command $b).ModuleName) { throw (T 'Attrappe für {0} greift nicht, Test abgebrochen.' $b) }
    }
}

# Eigene Datenablage, damit der Test die echte Liste nicht anfasst
$script:DatenOrdner     = Join-Path $TestOrdner 'daten'
$script:EintraegeDatei  = Join-Path $script:DatenOrdner 'eintraege.json'
$script:SicherungOrdner = Join-Path $script:DatenOrdner 'sicherung'
# Eigenes „Startmenü“ und eigene Suchorte, damit der Test keine echten Verknüpfungen findet
$TestStartmenue = Join-Path $TestOrdner 'startmenue'
$script:StartmenueOrdner = @($TestStartmenue)
$script:SuchOrdner       = @($TestOrdner)

$script:Fehler = 0
function Pruefe([string]$Was, [bool]$Bedingung, [string]$Zusatz = '') {
    if ($Bedingung) { Write-Host (T '  ok    {0}' $Was) -ForegroundColor Green }
    else { Write-Host (T '  FEHLT {0} {1}' $Was $Zusatz) -ForegroundColor Red; $script:Fehler++ }
}

Write-Host (T 'Testordner: {0}' $TestOrdner)
if ($OhneAufgaben) { Write-Host (T 'Ohne echte Aufgaben: Die Aufgabenplanung ist durch Attrappen ersetzt.') -ForegroundColor Yellow }
New-Item -ItemType Directory -Path $TestOrdner -Force | Out-Null
$aufraeumen = @()

try {
    Pruefe (T 'läuft mit Adminrechten') (Test-Erhoeht)
    if (-not (Test-Erhoeht)) { throw (T 'Ohne Adminrechte kann der Test keine Aufgabe anlegen.') }

    # --- Testprogramm und Verknüpfung
    $exe = Join-Path $TestOrdner 'uac-frei-testprogramm.exe'
    Copy-Item (Join-Path $env:WINDIR 'System32\notepad.exe') $exe -Force
    $lnk = Join-Path $TestOrdner 'Testprogramm.lnk'
    Setze-Verknuepfung $lnk @{
        Ziel = $exe; Argumente = '--test "mit Leerzeichen"'; Arbeitsordner = $TestOrdner
        Symbol = ''; Beschreibung = (T 'Testverknüpfung'); Fensterstil = 1
    }
    Pruefe (T 'Testverknüpfung angelegt') (Test-Path -LiteralPath $lnk)

    # „Als Administrator ausführen“ setzen – der häufigste Ausgangsfall. Bleibt das Flag beim
    # Umbau stehen, fragt Windows weiter (für schtasks.exe), und der Umbau war umsonst.
    Setze-AdminFlag $lnk $true
    Pruefe (T 'Admin-Haken lässt sich setzen') (Hole-AdminFlag $lnk)

    $gelesen = Hole-Verknuepfung $lnk
    Pruefe (T 'Ziel wird richtig gelesen')      ($gelesen.Ziel -ieq $exe) "($($gelesen.Ziel))"
    Pruefe (T 'Argumente werden richtig gelesen') ($gelesen.Argumente -eq '--test "mit Leerzeichen"') "($($gelesen.Argumente))"
    Pruefe (T 'Admin-Haken wird gelesen')       ($gelesen.AlsAdmin)
    Pruefe (T 'noch nicht umgebaut')            (-not (Test-IstUmgebaut $gelesen))

    # --- Zweite Verknüpfung derselben App im „Startmenü“ (gleiches Ziel, gleiche Argumente) und eine
    #     dritte mit anderen Argumenten, die nicht mitgenommen werden darf
    New-Item -ItemType Directory -Path (Join-Path $TestStartmenue 'Unterordner') -Force | Out-Null
    $lnkStart = Join-Path $TestStartmenue 'Unterordner\Testprogramm.lnk'
    Setze-Verknuepfung $lnkStart @{
        Ziel = $exe; Argumente = '--test "mit Leerzeichen"'; Arbeitsordner = $TestOrdner
        Symbol = ''; Beschreibung = (T 'Startmenü'); Fensterstil = 1
    }
    $lnkAnders = Join-Path $TestStartmenue 'Testprogramm anders.lnk'
    Setze-Verknuepfung $lnkAnders @{ Ziel = $exe; Argumente = '--anders'; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }

    # --- Prüfung
    $p = Pruefe-Verknuepfung $lnk
    Pruefe (T 'Prüfung ohne Fehler') ($null -eq $p.Fehler) "($($p.Fehler))"
    Pruefe (T 'Aufgabenname kommt von der Verknüpfung') ($p.Aufgabenname -eq 'Testprogramm') "($($p.Aufgabenname))"
    Write-Host (T '  info  Rechtebedarf: {0}' $p.Rechtebedarf)
    Pruefe (T 'Warnung: Ordner ohne Adminrechte beschreibbar') (@($p.Unsicher).Count -gt 0) (T '(Temp-Ordner sollte anschlagen)')
    Pruefe (T 'Startmenü-Verknüpfung derselben App gefunden') (@($p.Weitere).Count -eq 1 -and $p.Weitere[0] -ieq $lnkStart) "($(@($p.Weitere) -join '; '))"
    Pruefe (T 'keine Startmenü-Warnung (Treffer im Startmenü)') (-not $p.OhneStartmenue)
    Pruefe (T 'Test-ImStartmenue erkennt Startmenü') (Test-ImStartmenue $lnkStart)
    Pruefe (T 'Test-ImStartmenue: anderer Ordner nicht') (-not (Test-ImStartmenue $lnk))

    # --- Umbau (gewählte Verknüpfung + Startmenü-Verknüpfung, eine gemeinsame Aufgabe)
    $r = Baue-UmMitWeiteren $p
    $e = $r.Eintraege[0]
    $aufraeumen += $e
    Pruefe (T 'Umbau ohne Fehler bei weiteren Verknüpfungen') (@($r.Fehler).Count -eq 0) "($(@($r.Fehler) -join '; '))"
    Pruefe (T 'zwei Einträge angelegt') (@($r.Eintraege).Count -eq 2) "($(@($r.Eintraege).Count))"
    Pruefe (T 'beide starten dieselbe Aufgabe') ((@($r.Eintraege | ForEach-Object { $_.Aufgabe } | Select-Object -Unique)).Count -eq 1)
    $start = Hole-Verknuepfung $lnkStart
    Pruefe (T 'Startmenü-Verknüpfung zeigt auf schtasks') (Test-IstUmgebaut $start) "($($start.Ziel))"
    Pruefe (T 'Startmenü-Verknüpfung ruft dieselbe Aufgabe') ($start.Argumente -eq "/run /tn `"UAC-Frei\$($e.Aufgabe)`"") "($($start.Argumente))"
    Pruefe (T 'Verknüpfung mit anderen Argumenten unverändert') (-not (Test-IstUmgebaut (Hole-Verknuepfung $lnkAnders)))
    Pruefe (T 'Aufgabe vorhanden') ($null -ne (Hole-Aufgabe $e.Aufgabe))

    $neu = Hole-Verknuepfung $lnk
    Pruefe (T 'Verknüpfung zeigt auf schtasks') (Test-IstUmgebaut $neu) "($($neu.Ziel))"
    Pruefe (T 'Admin-Haken ist entfernt (sonst fragt Windows weiter)') (-not $neu.AlsAdmin)
    Pruefe (T 'Admin-Haken auch im Byte weg') (-not (Hole-AdminFlag $lnk))
    Pruefe (T 'Aufgabe wird mit /run aufgerufen') ($neu.Argumente -eq "/run /tn `"UAC-Frei\$($e.Aufgabe)`"") "($($neu.Argumente))"
    Pruefe (T 'Symbol zeigt auf das Programm') ($neu.Symbol -like "$exe*") "($($neu.Symbol))"
    Pruefe (T 'Verknüpfung startet minimiert') ($neu.Fensterstil -eq 7) "($($neu.Fensterstil))"
    Pruefe (T 'Original gesichert') (Test-Path -LiteralPath $e.Sicherung)
    Pruefe (T 'beide Einträge in der Liste') (@(Lade-Eintraege).Count -eq 2)
    Pruefe (T 'Zustand in Ordnung') ((Hole-Zustand $e).Ok) "($((Hole-Zustand $e).Text))"

    $aufgabe = Hole-Aufgabe $e.Aufgabe
    Pruefe (T 'Aufgabe mit höchsten Privilegien') ($aufgabe.Principal.RunLevel -eq 'Highest') "($($aufgabe.Principal.RunLevel))"
    Pruefe (T 'Aufgabe ohne Zeitplan (nur manuell)') (@($aufgabe.Triggers | Where-Object { $_ }).Count -eq 0)
    Pruefe (T 'Aufgabe mit normaler Priorität') ($aufgabe.Settings.Priority -eq 4) "($($aufgabe.Settings.Priority))"
    Pruefe (T 'mehrfacher Start erlaubt') ($aufgabe.Settings.MultipleInstances -eq 'Parallel') "($($aufgabe.Settings.MultipleInstances))"
    Pruefe (T 'Argumente in der Aufgabe') ($aufgabe.Actions[0].Arguments -eq '--test "mit Leerzeichen"') "($($aufgabe.Actions[0].Arguments))"
    Pruefe (T 'Programm in der Aufgabe') ($aufgabe.Actions[0].Execute -ieq $exe) "($($aufgabe.Actions[0].Execute))"

    # --- gleichnamige Verknüpfung in einem anderen Ordner: Name darf nicht kollidieren
    $unter = Join-Path $TestOrdner 'zweiter'
    New-Item -ItemType Directory -Path $unter -Force | Out-Null
    $lnk2 = Join-Path $unter 'Testprogramm.lnk'
    Setze-Verknuepfung $lnk2 @{ Ziel = $exe; Argumente = ''; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }
    $p2 = Pruefe-Verknuepfung $lnk2
    Pruefe (T 'zweiter Aufgabenname mit Zähler') ($p2.Aufgabenname -eq 'Testprogramm (2)') "($($p2.Aufgabenname))"

    # --- dieselbe Verknüpfung erneut: muss abgelehnt werden
    $p3 = Pruefe-Verknuepfung $lnk
    Pruefe (T 'erneuter Umbau wird abgelehnt') ($null -ne $p3.Fehler) "($($p3.Fehler))"

    # --- Rücknahme einer einzelnen Verknüpfung: die Aufgabe muss bleiben (Startmenü nutzt sie noch)
    $eStart = $r.Eintraege[1]
    $m1 = Nimm-Zurueck $eStart
    Write-Host (T '  info  {0}' ($m1 -join ' | '))
    Pruefe (T 'Aufgabe bleibt, solange eine Verknüpfung sie nutzt') ($null -ne (Hole-Aufgabe $e.Aufgabe))
    Pruefe (T 'Startmenü-Verknüpfung wieder auf das Programm') ((Hole-Verknuepfung $lnkStart).Ziel -ieq $exe)
    Pruefe (T 'ein Eintrag übrig') (@(Lade-Eintraege).Count -eq 1)
    # wieder umbauen (auf die vorhandene Aufgabe) und dann die ganze App zurücknehmen
    $eStart = Baue-Um (Pruefe-Verknuepfung $lnkStart -OhneSuche) $e.Aufgabe
    Pruefe (T 'Umbau auf vorhandene Aufgabe') (Test-IstUmgebaut (Hole-Verknuepfung $lnkStart))

    # --- Rücknahme der ganzen App
    $meldungen = Nimm-ZurueckAlle $e
    $aufraeumen = @()
    Write-Host (T '  info  {0}' ($meldungen -join ' | '))
    Pruefe (T 'Aufgabe gelöscht') ($null -eq (Hole-Aufgabe $e.Aufgabe))
    Pruefe (T 'Startmenü-Verknüpfung zurück') ((Hole-Verknuepfung $lnkStart).Ziel -ieq $exe)
    $zurueck = Hole-Verknuepfung $lnk
    Pruefe (T 'Verknüpfung wieder auf das Programm') ($zurueck.Ziel -ieq $exe) "($($zurueck.Ziel))"
    Pruefe (T 'Argumente wiederhergestellt') ($zurueck.Argumente -eq '--test "mit Leerzeichen"') "($($zurueck.Argumente))"
    Pruefe (T 'Arbeitsordner wiederhergestellt') ($zurueck.Arbeitsordner -ieq $TestOrdner) "($($zurueck.Arbeitsordner))"
    Pruefe (T 'Fensterstil wiederhergestellt') ($zurueck.Fensterstil -eq 1) "($($zurueck.Fensterstil))"
    Pruefe (T 'Admin-Haken wiederhergestellt') ($zurueck.AlsAdmin)
    Pruefe (T 'Liste wieder leer') (@(Lade-Eintraege).Count -eq 0)

    # --- geschützter Ordner: keine Warnung erwartet
    $lnk4 = Join-Path $TestOrdner 'Editor (System32).lnk'
    Setze-Verknuepfung $lnk4 @{ Ziel = (Join-Path $env:WINDIR 'System32\notepad.exe'); Argumente = ''; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }
    $p4 = Pruefe-Verknuepfung $lnk4
    Pruefe (T 'System32 gilt als sicher') (@($p4.Unsicher).Count -eq 0) "($($p4.Unsicher -join '; '))"
    Pruefe (T 'Warnung: keine Startmenü-Verknüpfung') ($p4.OhneStartmenue -and @($p4.Warnungen).Count -ge 1)
    Write-Host (T '  info  Rechtebedarf notepad.exe: {0}' $p4.Rechtebedarf)
    Write-Host (T '  info  Rechtebedarf taskmgr.exe: {0}' (Hole-Rechtebedarf (Join-Path $env:WINDIR 'System32\taskmgr.exe')).Text)
}
finally {
    foreach ($e in $aufraeumen) {
        Write-Host (T '  Aufräumen: {0}' $e.Aufgabe) -ForegroundColor Yellow
        try { Nimm-ZurueckAlle $e | Out-Null } catch { Write-Host "    $($_.Exception.Message)" -ForegroundColor Red }
    }
    Remove-Item -LiteralPath $TestOrdner -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Fehler -eq 0) { Write-Host (T 'Selbsttest: alles in Ordnung.') -ForegroundColor Green; exit 0 }
Write-Host (T 'Selbsttest: {0} Prüfung(en) fehlgeschlagen.' $script:Fehler) -ForegroundColor Red
exit 1
