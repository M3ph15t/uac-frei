# UAC-Frei – Selbsttest des Kerns (ohne Oberfläche).
# Legt in einem eigenen Testordner eine Verknüpfung auf eine Kopie von notepad.exe an, baut sie um,
# prüft das Ergebnis und nimmt alles wieder zurück. Eigene Datenablage – die echte Liste bleibt unberührt.
# Braucht Adminrechte (Aufgabe anlegen). Aufruf:  powershell -NoProfile -File selbsttest.ps1

[CmdletBinding()]
param([string]$TestOrdner = (Join-Path $env:TEMP ('uac-frei-test-' + (Get-Date -Format 'HHmmss'))))

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'kern.ps1')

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
    if ($Bedingung) { Write-Host "  ok    $Was" -ForegroundColor Green }
    else { Write-Host "  FEHLT $Was $Zusatz" -ForegroundColor Red; $script:Fehler++ }
}

Write-Host "Testordner: $TestOrdner"
New-Item -ItemType Directory -Path $TestOrdner -Force | Out-Null
$aufraeumen = @()

try {
    Pruefe 'läuft mit Adminrechten' (Test-Erhoeht)
    if (-not (Test-Erhoeht)) { throw 'Ohne Adminrechte kann der Test keine Aufgabe anlegen.' }

    # --- Testprogramm und Verknüpfung
    $exe = Join-Path $TestOrdner 'uac-frei-testprogramm.exe'
    Copy-Item (Join-Path $env:WINDIR 'System32\notepad.exe') $exe -Force
    $lnk = Join-Path $TestOrdner 'Testprogramm.lnk'
    Setze-Verknuepfung $lnk @{
        Ziel = $exe; Argumente = '--test "mit Leerzeichen"'; Arbeitsordner = $TestOrdner
        Symbol = ''; Beschreibung = 'Testverknüpfung'; Fensterstil = 1
    }
    Pruefe 'Testverknüpfung angelegt' (Test-Path -LiteralPath $lnk)

    # „Als Administrator ausführen“ setzen – der häufigste Ausgangsfall. Bleibt das Flag beim
    # Umbau stehen, fragt Windows weiter (für schtasks.exe), und der Umbau war umsonst.
    Setze-AdminFlag $lnk $true
    Pruefe 'Admin-Haken lässt sich setzen' (Hole-AdminFlag $lnk)

    $gelesen = Hole-Verknuepfung $lnk
    Pruefe 'Ziel wird richtig gelesen'      ($gelesen.Ziel -ieq $exe) "($($gelesen.Ziel))"
    Pruefe 'Argumente werden richtig gelesen' ($gelesen.Argumente -eq '--test "mit Leerzeichen"') "($($gelesen.Argumente))"
    Pruefe 'Admin-Haken wird gelesen'       ($gelesen.AlsAdmin)
    Pruefe 'noch nicht umgebaut'            (-not (Test-IstUmgebaut $gelesen))

    # --- Zweite Verknüpfung derselben App im „Startmenü“ (gleiches Ziel, gleiche Argumente) und eine
    #     dritte mit anderen Argumenten, die nicht mitgenommen werden darf
    New-Item -ItemType Directory -Path (Join-Path $TestStartmenue 'Unterordner') -Force | Out-Null
    $lnkStart = Join-Path $TestStartmenue 'Unterordner\Testprogramm.lnk'
    Setze-Verknuepfung $lnkStart @{
        Ziel = $exe; Argumente = '--test "mit Leerzeichen"'; Arbeitsordner = $TestOrdner
        Symbol = ''; Beschreibung = 'Startmenü'; Fensterstil = 1
    }
    $lnkAnders = Join-Path $TestStartmenue 'Testprogramm anders.lnk'
    Setze-Verknuepfung $lnkAnders @{ Ziel = $exe; Argumente = '--anders'; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }

    # --- Prüfung
    $p = Pruefe-Verknuepfung $lnk
    Pruefe 'Prüfung ohne Fehler' ($null -eq $p.Fehler) "($($p.Fehler))"
    Pruefe 'Aufgabenname kommt von der Verknüpfung' ($p.Aufgabenname -eq 'Testprogramm') "($($p.Aufgabenname))"
    Write-Host "  info  Rechtebedarf: $($p.Rechtebedarf)"
    Pruefe 'Warnung: Ordner ohne Adminrechte beschreibbar' (@($p.Unsicher).Count -gt 0) "(Temp-Ordner sollte anschlagen)"
    Pruefe 'Startmenü-Verknüpfung derselben App gefunden' (@($p.Weitere).Count -eq 1 -and $p.Weitere[0] -ieq $lnkStart) "($(@($p.Weitere) -join '; '))"
    Pruefe 'keine Startmenü-Warnung (Treffer im Startmenü)' (-not @($p.Warnungen | Where-Object { $_ -like 'Im Startmenü*' }).Count)
    Pruefe 'Test-ImStartmenue erkennt Startmenü' (Test-ImStartmenue $lnkStart)
    Pruefe 'Test-ImStartmenue: anderer Ordner nicht' (-not (Test-ImStartmenue $lnk))

    # --- Umbau (gewählte Verknüpfung + Startmenü-Verknüpfung, eine gemeinsame Aufgabe)
    $r = Baue-UmMitWeiteren $p
    $e = $r.Eintraege[0]
    $aufraeumen += $e
    Pruefe 'Umbau ohne Fehler bei weiteren Verknüpfungen' (@($r.Fehler).Count -eq 0) "($(@($r.Fehler) -join '; '))"
    Pruefe 'zwei Einträge angelegt' (@($r.Eintraege).Count -eq 2) "($(@($r.Eintraege).Count))"
    Pruefe 'beide starten dieselbe Aufgabe' ((@($r.Eintraege | ForEach-Object { $_.Aufgabe } | Select-Object -Unique)).Count -eq 1)
    $start = Hole-Verknuepfung $lnkStart
    Pruefe 'Startmenü-Verknüpfung zeigt auf schtasks' (Test-IstUmgebaut $start) "($($start.Ziel))"
    Pruefe 'Startmenü-Verknüpfung ruft dieselbe Aufgabe' ($start.Argumente -eq "/run /tn `"UAC-Frei\$($e.Aufgabe)`"") "($($start.Argumente))"
    Pruefe 'Verknüpfung mit anderen Argumenten unverändert' (-not (Test-IstUmgebaut (Hole-Verknuepfung $lnkAnders)))
    Pruefe 'Aufgabe vorhanden' ($null -ne (Hole-Aufgabe $e.Aufgabe))

    $neu = Hole-Verknuepfung $lnk
    Pruefe 'Verknüpfung zeigt auf schtasks' (Test-IstUmgebaut $neu) "($($neu.Ziel))"
    Pruefe 'Admin-Haken ist entfernt (sonst fragt Windows weiter)' (-not $neu.AlsAdmin)
    Pruefe 'Admin-Haken auch im Byte weg' (-not (Hole-AdminFlag $lnk))
    Pruefe 'Aufgabe wird mit /run aufgerufen' ($neu.Argumente -eq "/run /tn `"UAC-Frei\$($e.Aufgabe)`"") "($($neu.Argumente))"
    Pruefe 'Symbol zeigt auf das Programm' ($neu.Symbol -like "$exe*") "($($neu.Symbol))"
    Pruefe 'Verknüpfung startet minimiert' ($neu.Fensterstil -eq 7) "($($neu.Fensterstil))"
    Pruefe 'Original gesichert' (Test-Path -LiteralPath $e.Sicherung)
    Pruefe 'beide Einträge in der Liste' (@(Lade-Eintraege).Count -eq 2)
    Pruefe 'Zustand in Ordnung' ((Hole-Zustand $e) -eq 'in Ordnung') "($(Hole-Zustand $e))"

    $aufgabe = Hole-Aufgabe $e.Aufgabe
    Pruefe 'Aufgabe mit höchsten Privilegien' ($aufgabe.Principal.RunLevel -eq 'Highest') "($($aufgabe.Principal.RunLevel))"
    Pruefe 'Aufgabe ohne Zeitplan (nur manuell)' (@($aufgabe.Triggers | Where-Object { $_ }).Count -eq 0)
    Pruefe 'Aufgabe mit normaler Priorität' ($aufgabe.Settings.Priority -eq 4) "($($aufgabe.Settings.Priority))"
    Pruefe 'mehrfacher Start erlaubt' ($aufgabe.Settings.MultipleInstances -eq 'Parallel') "($($aufgabe.Settings.MultipleInstances))"
    Pruefe 'Argumente in der Aufgabe' ($aufgabe.Actions[0].Arguments -eq '--test "mit Leerzeichen"') "($($aufgabe.Actions[0].Arguments))"
    Pruefe 'Programm in der Aufgabe' ($aufgabe.Actions[0].Execute -ieq $exe) "($($aufgabe.Actions[0].Execute))"

    # --- gleichnamige Verknüpfung in einem anderen Ordner: Name darf nicht kollidieren
    $unter = Join-Path $TestOrdner 'zweiter'
    New-Item -ItemType Directory -Path $unter -Force | Out-Null
    $lnk2 = Join-Path $unter 'Testprogramm.lnk'
    Setze-Verknuepfung $lnk2 @{ Ziel = $exe; Argumente = ''; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }
    $p2 = Pruefe-Verknuepfung $lnk2
    Pruefe 'zweiter Aufgabenname mit Zähler' ($p2.Aufgabenname -eq 'Testprogramm (2)') "($($p2.Aufgabenname))"

    # --- dieselbe Verknüpfung erneut: muss abgelehnt werden
    $p3 = Pruefe-Verknuepfung $lnk
    Pruefe 'erneuter Umbau wird abgelehnt' ($null -ne $p3.Fehler) "($($p3.Fehler))"

    # --- Rücknahme einer einzelnen Verknüpfung: die Aufgabe muss bleiben (Startmenü nutzt sie noch)
    $eStart = $r.Eintraege[1]
    $m1 = Nimm-Zurueck $eStart
    Write-Host "  info  $($m1 -join ' | ')"
    Pruefe 'Aufgabe bleibt, solange eine Verknüpfung sie nutzt' ($null -ne (Hole-Aufgabe $e.Aufgabe))
    Pruefe 'Startmenü-Verknüpfung wieder auf das Programm' ((Hole-Verknuepfung $lnkStart).Ziel -ieq $exe)
    Pruefe 'ein Eintrag übrig' (@(Lade-Eintraege).Count -eq 1)
    # wieder umbauen (auf die vorhandene Aufgabe) und dann die ganze App zurücknehmen
    $eStart = Baue-Um (Pruefe-Verknuepfung $lnkStart -OhneSuche) $e.Aufgabe
    Pruefe 'Umbau auf vorhandene Aufgabe' (Test-IstUmgebaut (Hole-Verknuepfung $lnkStart))

    # --- Rücknahme der ganzen App
    $meldungen = Nimm-ZurueckAlle $e
    $aufraeumen = @()
    Write-Host "  info  $($meldungen -join ' | ')"
    Pruefe 'Aufgabe gelöscht' ($null -eq (Hole-Aufgabe $e.Aufgabe))
    Pruefe 'Startmenü-Verknüpfung zurück' ((Hole-Verknuepfung $lnkStart).Ziel -ieq $exe)
    $zurueck = Hole-Verknuepfung $lnk
    Pruefe 'Verknüpfung wieder auf das Programm' ($zurueck.Ziel -ieq $exe) "($($zurueck.Ziel))"
    Pruefe 'Argumente wiederhergestellt' ($zurueck.Argumente -eq '--test "mit Leerzeichen"') "($($zurueck.Argumente))"
    Pruefe 'Arbeitsordner wiederhergestellt' ($zurueck.Arbeitsordner -ieq $TestOrdner) "($($zurueck.Arbeitsordner))"
    Pruefe 'Fensterstil wiederhergestellt' ($zurueck.Fensterstil -eq 1) "($($zurueck.Fensterstil))"
    Pruefe 'Admin-Haken wiederhergestellt' ($zurueck.AlsAdmin)
    Pruefe 'Liste wieder leer' (@(Lade-Eintraege).Count -eq 0)

    # --- geschützter Ordner: keine Warnung erwartet
    $lnk4 = Join-Path $TestOrdner 'Editor (System32).lnk'
    Setze-Verknuepfung $lnk4 @{ Ziel = (Join-Path $env:WINDIR 'System32\notepad.exe'); Argumente = ''; Arbeitsordner = ''; Symbol = ''; Beschreibung = ''; Fensterstil = 1 }
    $p4 = Pruefe-Verknuepfung $lnk4
    Pruefe 'System32 gilt als sicher' (@($p4.Unsicher).Count -eq 0) "($($p4.Unsicher -join '; '))"
    Pruefe 'Warnung: keine Startmenü-Verknüpfung' (@($p4.Warnungen | Where-Object { $_ -like 'Im Startmenü*' }).Count -eq 1)
    Write-Host "  info  Rechtebedarf notepad.exe: $($p4.Rechtebedarf)"
    Write-Host "  info  Rechtebedarf taskmgr.exe: $(Hole-Rechtebedarf (Join-Path $env:WINDIR 'System32\taskmgr.exe'))"
}
finally {
    foreach ($e in $aufraeumen) {
        Write-Host "  Aufräumen: $($e.Aufgabe)" -ForegroundColor Yellow
        try { Nimm-ZurueckAlle $e | Out-Null } catch { Write-Host "    $($_.Exception.Message)" -ForegroundColor Red }
    }
    Remove-Item -LiteralPath $TestOrdner -Recurse -Force -ErrorAction SilentlyContinue
}

Write-Host ''
if ($script:Fehler -eq 0) { Write-Host 'Selbsttest: alles in Ordnung.' -ForegroundColor Green; exit 0 }
Write-Host "Selbsttest: $($script:Fehler) Prüfung(en) fehlgeschlagen." -ForegroundColor Red
exit 1
