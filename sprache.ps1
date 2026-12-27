# UAC-Frei – Sprache der Oberfläche und der Konsolenausgaben
#
# Jede Datei des Programms holt sich ihre sichtbaren Texte über  T 'Deutscher Text {0}' $wert.
# In den XAML-Vorlagen steht dafür {{T:Deutscher Text}}; Uebersetze-Xaml ersetzt es.
# Deutsch steht im Quelltext, die englischen Entsprechungen stehen in der Tabelle unten.
# uebersetzung-pruefen.ps1 findet fehlende und überflüssige Einträge.
#
# Sprache: -Sprache auto|de|en beim Start, sonst die gespeicherte Wahl (daten\einstellungen.json),
# sonst die Anzeigesprache von Windows (Deutsch -> Deutsch, alles andere -> Englisch).

$script:SpracheDatei = Join-Path $PSScriptRoot 'daten\einstellungen.json'

function Hole-SpracheGespeichert {
    try {
        $wahl = [string](Get-Content -LiteralPath $script:SpracheDatei -Raw -Encoding UTF8 -ErrorAction Stop | ConvertFrom-Json).Sprache
        if ($wahl -in @('auto', 'de', 'en')) { return $wahl }
    } catch { }   # keine oder unlesbare Datei: automatisch
    'auto'
}

function Speichere-Sprache([string]$Wahl) {
    $ordner = Split-Path -Parent $script:SpracheDatei
    if (-not (Test-Path -LiteralPath $ordner)) { [void](New-Item -ItemType Directory -Path $ordner -Force) }
    [IO.File]::WriteAllText($script:SpracheDatei, (ConvertTo-Json @{ Sprache = $Wahl }), (New-Object Text.UTF8Encoding $true))
}

# 'auto' -> 'de' oder 'en'
function Loese-Sprache([string]$Wahl) {
    if ($Wahl -in @('de', 'en')) { return $Wahl }
    if ([Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq 'de') { 'de' } else { 'en' }
}

# Legt die Sprache fest. Leere Vorgabe = gespeicherte Wahl.
function Setze-Sprache([string]$Vorgabe) {
    $script:SpracheWahl = if ($Vorgabe) { $Vorgabe } else { Hole-SpracheGespeichert }
    $script:SpracheAktiv = Loese-Sprache $script:SpracheWahl
    # Datum und Uhrzeit: im Englischen das Windows-Regionsformat, bei deutscher Region das amerikanische
    $script:Kultur = [Globalization.CultureInfo]::CurrentCulture
    if ($script:SpracheAktiv -eq 'en' -and $script:Kultur.TwoLetterISOLanguageName -eq 'de') {
        $script:Kultur = [Globalization.CultureInfo]::GetCultureInfo('en-US')
    }
}

function T([string]$Text) {
    if ($script:SpracheAktiv -eq 'en' -and $script:Englisch.ContainsKey($Text)) { $Text = $script:Englisch[$Text] }
    if ($args.Count) { $Text -f $args } else { $Text }
}

function Uebersetze-Xaml([string]$Xaml) {
    [regex]::Replace($Xaml, '\{\{T:(.+?)\}\}', { param($m) T $m.Groups[1].Value })
}

# Datum in der gewählten Sprache; $Deutsch ist das bisherige deutsche Format
function Zeige-Datum([datetime]$Zeit, [string]$Deutsch, [string]$Sonst) {
    if ($script:SpracheAktiv -eq 'de') { $Zeit.ToString($Deutsch) } else { $Zeit.ToString($Sonst, $script:Kultur) }
}

# Groß- und Kleinschreibung zählt, deshalb kein gewöhnliches @{}
$script:Englisch = New-Object 'System.Collections.Generic.Dictionary[string,string]' ([StringComparer]::Ordinal)
@{
    # --- Start, Meldungen
    'UAC-Frei braucht Adminrechte, um geplante Aufgaben anzulegen. Die Abfrage wurde abgebrochen.' = 'UAC-Frei needs administrator rights to create scheduled tasks. The prompt was canceled.'
    'UAC-Frei konnte nicht starten:' = 'UAC-Frei could not start:'
    'Das hat nicht geklappt' = 'That did not work'
    'FEHLER: {0}' = 'ERROR: {0}'
    'Abbrechen' = 'Cancel'
    'Bereit – Daten liegen in {0}' = 'Ready – data is stored in {0}'

    # --- Hauptfenster
    'App aus dem Startmenü' = 'App from the Start menu'
    'Ohne Adminrechte gestartet – Aufgaben lassen sich so nicht anlegen oder löschen.' = 'Started without administrator rights – tasks cannot be created or deleted.'
    'Noch nichts umgebaut' = 'Nothing converted yet'
    'Wähle oben eine App aus dem Startmenü aus. Danach startet&#x0a;sie von dort (und vom Desktop) ohne Abfrage als Administrator.' = 'Choose an app from the Start menu above. From then on it starts&#x0a;from there (and from the desktop) as administrator without a prompt.'
    'Startet das Programm über die Aufgabe (auch per Doppelklick)' = 'Starts the program through its task (double-click works too)'
    'Starten' = 'Start'
    'Zeigt die Verknüpfung im Explorer' = 'Shows the shortcut in File Explorer'
    'Im Explorer zeigen' = 'Show in File Explorer'
    'Verknüpfung wiederherstellen und Aufgabe löschen (Entf)' = 'Restore the shortcut and delete the task (Del)'
    'Zurücknehmen' = 'Undo'
    'Öffnet die Aufgabenplanung von Windows' = 'Opens Windows Task Scheduler'
    'Aufgabenplanung' = 'Task Scheduler'
    'Aktualisieren (F5)' = 'Refresh (F5)'
    'Protokoll ein- oder ausblenden' = 'Show or hide the log'
    'Programme ohne UAC-Abfrage starten' = 'Start programs without a UAC prompt'
    '1 Verknüpfung umgebaut' = '1 shortcut converted'
    '{0} Verknüpfungen umgebaut' = '{0} shortcuts converted'
    ' · {0} mit Problem' = ' · {0} with a problem'
    'ohne Abfrage' = 'no prompt'
    'Startmenü' = 'Start menu'
    'Taskleiste' = 'Taskbar'
    'Desktop' = 'Desktop'
    'Verknüpfung' = 'Shortcut'
    '{0} · Aufgabe: {1}' = '{0} · Task: {1}'

    # --- Zustand eines Eintrags
    'nicht prüfbar' = 'cannot be checked'
    'Aufgabe fehlt' = 'task missing'
    'Verknüpfung fehlt' = 'shortcut missing'
    'Verknüpfung wieder original' = 'shortcut back to original'
    'fragt noch nach (Admin-Haken gesetzt)' = 'still prompts (administrator check box set)'
    'Programm fehlt' = 'program missing'
    'in Ordnung' = 'OK'

    # --- Dialog vor dem Umbau
    'Verknüpfung umbauen' = 'Convert shortcut'
    'Künftig ohne UAC-Abfrage starten?' = 'Start without a UAC prompt from now on?'
    'DAS PASSIERT' = 'WHAT HAPPENS'
    'Gilt nur beim Start über diese Verknüpfung. Das Original wird gesichert und lässt sich zurücknehmen.' = 'Only applies when started through this shortcut. The original is backed up and can be restored.'
    'Umbauen' = 'Convert'
    'Programm' = 'Program'
    'Argumente' = 'Arguments'
    'Arbeitsordner' = 'Start in'
    'Rechtebedarf' = 'Required rights'
    'Neue Aufgabe' = 'New task'
    '{0} – höchste Privilegien, startet nur auf Abruf' = '{0} – highest privileges, runs on demand only'
    'startet künftig diese Aufgabe; Name und Symbol bleiben' = 'starts this task from now on; name and icon stay the same'
    'Ebenso umgebaut' = 'Also converted'
    'Admin-Haken' = 'Admin check box'
    'wird entfernt – sonst würde Windows weiter nachfragen' = 'is cleared – otherwise Windows would keep prompting'
    'Keine Auffälligkeiten: Das Programm liegt in einem Ordner, den nur Administratoren ändern können.' = 'Nothing unusual: The program is in a folder that only administrators can change.'

    # --- Aktionen
    'Ohne Adminrechte lässt sich keine Aufgabe anlegen. Bitte über die Desktop-Verknüpfung oder „UAC-Frei starten.cmd“ starten.' = 'A task cannot be created without administrator rights. Please start through the desktop shortcut or “UAC-Frei starten.cmd”.'
    'App im Startmenü auswählen' = 'Choose an app in the Start menu'
    'Verknüpfungen (*.lnk)|*.lnk|Alle Dateien (*.*)|*.*' = 'Shortcuts (*.lnk)|*.lnk|All files (*.*)|*.*'
    'Abgebrochen: {0}' = 'Canceled: {0}'
    'Umgebaut: {0} startet jetzt über die Aufgabe {1}' = 'Converted: {0} now starts through the task {1}'
    'Nicht umgebaut: {0}' = 'Not converted: {0}'
    '{0} ist umgebaut, aber nicht jede weitere Verknüpfung:' = '{0} was converted, but not all of the other shortcuts:'
    'Ohne Adminrechte lässt sich die Aufgabe nicht löschen.' = 'The task cannot be deleted without administrator rights.'
    'Alle {0} Verknüpfungen dieser App (Startmenü, Desktop, Taskleiste) zeigen danach wieder direkt auf das Programm, die Aufgabe wird gelöscht. Windows fragt dann wieder nach.' = 'All {0} shortcuts of this app (Start menu, desktop, taskbar) will point directly to the program again, and the task will be deleted. Windows will then prompt again.'
    'Die Verknüpfung zeigt danach wieder direkt auf das Programm, die Aufgabe wird gelöscht. Windows fragt dann wieder nach.' = 'The shortcut will point directly to the program again, and the task will be deleted. Windows will then prompt again.'
    '„{0}“ zurücknehmen?' = 'Undo “{0}”?'
    'Gestartet über die Aufgabe {0}' = 'Started through the task {0}'
    'Die Verknüpfung gibt es nicht mehr: {0}' = 'The shortcut no longer exists: {0}'
    'Liste aktualisiert' = 'List refreshed'

    # --- Sprachwahl
    'Automatisch' = 'Automatic'
    'Automatisch folgt der Anzeigesprache von Windows.' = 'Automatic follows the Windows display language.'
    'Sprache geändert' = 'Language changed'
    'Die neue Sprache gilt ab dem nächsten Start. Jetzt neu starten?' = 'The new language takes effect the next time the program starts. Restart now?'
    'Neu starten' = 'Restart'
    'Später' = 'Later'
    'Sprachwahl gespeichert.' = 'Language setting saved.'

    # --- Kern
    'Die Liste {0} ist beschädigt: {1}' = 'The list {0} is corrupted: {1}'
    'Verknüpfung nicht gefunden: {0}' = 'Shortcut not found: {0}'
    'Unbekanntes Feld der Verknüpfung: {0}' = 'Unknown shortcut field: {0}'
    'unbekannt (Datei zu groß zum Prüfen)' = 'unknown (file too large to check)'
    'verlangt immer Adminrechte (requireAdministrator)' = 'always requires administrator rights (requireAdministrator)'
    'verlangt die höchsten verfügbaren Rechte (highestAvailable)' = 'requests the highest available rights (highestAvailable)'
    'fordert beim Start keine Adminrechte (asInvoker)' = 'does not request administrator rights at startup (asInvoker)'
    'kein Manifest gefunden' = 'no manifest found'
    'nicht prüfbar ({0})' = 'cannot be checked ({0})'
    'Zum Anlegen einer Aufgabe mit höchsten Privilegien sind Adminrechte nötig.' = 'Creating a task with highest privileges requires administrator rights.'
    'UAC-Frei: startet {0} mit Adminrechten ohne Abfrage' = 'UAC-Frei: starts {0} with administrator rights without a prompt'
    'Aufgabe ''{0}'' ist nicht (mehr) vorhanden.' = 'Task ''{0}'' does not exist (anymore).'
    'Diese Verknüpfung startet schon eine geplante Aufgabe. Zum Ändern erst zurücknehmen.' = 'This shortcut already starts a scheduled task. Undo it first to make changes.'
    'Die Verknüpfung hat kein Programm als Ziel (vielleicht eine Store-App oder ein Ordner).' = 'The shortcut does not point to a program (it may be a Store app or a folder).'
    'Das Ziel der Verknüpfung gibt es nicht: {0}' = 'The shortcut target does not exist: {0}'
    'Das Ziel ist kein Programm: {0}' = 'The target is not a program: {0}'
    'Store-Apps lassen sich nicht über eine geplante Aufgabe starten.' = 'Store apps cannot be started through a scheduled task.'
    'Diese Verknüpfung steht schon in der Liste.' = 'This shortcut is already in the list.'
    'Das Programm fordert beim Start selbst keine Adminrechte an. Die Abfrage kommt dann erst aus dem Programm heraus (wie beim Task-Manager) oder von einem Updater. Über die Aufgabe läuft es von Anfang an mit Adminrechten, die Abfrage entfällt dadurch meist trotzdem – sicher ist das aber nicht.' = 'The program itself does not request administrator rights at startup. The prompt then comes from within the program (as with Task Manager) or from an updater. Through the task it runs with administrator rights from the beginning, which usually removes the prompt anyway – but this is not guaranteed.'
    'Die Programmdatei oder ihr Ordner lässt sich ohne Adminrechte ändern (betrifft: {0}). Dann könnte jedes Programm die Datei austauschen und bekäme über die Aufgabe still Adminrechte. Besser nur für Programme unter ''Program Files'' verwenden.' = 'The program file or its folder can be changed without administrator rights (affects: {0}). Any program could then replace the file and silently gain administrator rights through the task. Better use this only for programs under ''Program Files''.'
    'Im Startmenü gibt es keine Verknüpfung auf dieses Programm (mit denselben Argumenten). Der Start über das Startmenü fragt deshalb weiter nach – ohne Abfrage startet es nur über die gewählte Verknüpfung.' = 'The Start menu has no shortcut to this program (with the same arguments). Starting it from the Start menu will therefore still prompt – only the chosen shortcut starts it without a prompt.'
    'Aufgabe ''{0}'' ist nicht vorhanden.' = 'Task ''{0}'' does not exist.'
    'UAC-Frei: startet {0} über die Aufgabe {1} (ohne UAC-Abfrage)' = 'UAC-Frei: starts {0} through the task {1} (no UAC prompt)'
    'Verknüpfung zurückgesetzt: {0}' = 'Shortcut restored: {0}'
    'Verknüpfung zurückgesetzt: {0} (mit „Als Administrator ausführen“)' = 'Shortcut restored: {0} (with “Run as administrator”)'
    'Verknüpfung zeigt schon nicht mehr auf eine Aufgabe – unverändert gelassen: {0}' = 'Shortcut no longer points to a task – left unchanged: {0}'
    'Verknüpfung nicht mehr vorhanden: {0}' = 'Shortcut no longer exists: {0}'
    'Aufgabe bleibt, {0} weitere Verknüpfung(en) starten sie noch: {1}' = 'Task kept, still used by {0} other shortcut(s): {1}'
    'Aufgabe gelöscht: {0}' = 'Task deleted: {0}'
    'Aufgabe war nicht mehr vorhanden: {0}' = 'Task no longer existed: {0}'

    # --- desktop-verknuepfung.ps1
    'Entfernt: {0}' = 'Removed: {0}'
    'Auf dem Desktop liegt keine Verknüpfung.' = 'There is no shortcut on the desktop.'
    'starter.ps1 fehlt neben diesem Skript: {0}' = 'starter.ps1 is missing next to this script: {0}'
    'Programme ohne UAC-Abfrage starten (geplante Aufgaben verwalten)' = 'Start programs without a UAC prompt (manage scheduled tasks)'
    'Angelegt: {0}' = 'Created: {0}'
    '  Ziel:   {0}' = '  Target: {0}'
    '  Startet: {0}' = '  Starts: {0}'

    # --- selbsttest.ps1
    '  ok    {0}' = '  ok    {0}'
    '  FEHLT {0} {1}' = '  FAIL  {0} {1}'
    'Testordner: {0}' = 'Test folder: {0}'
    'Ohne echte Aufgaben: Die Aufgabenplanung ist durch Attrappen ersetzt.' = 'No real tasks: Task Scheduler is replaced by mocks.'
    'Attrappe für {0} greift nicht, Test abgebrochen.' = 'The mock for {0} is not in effect, test aborted.'
    'läuft mit Adminrechten' = 'runs with administrator rights'
    'Ohne Adminrechte kann der Test keine Aufgabe anlegen.' = 'The test cannot create a task without administrator rights.'
    'Testverknüpfung' = 'Test shortcut'
    'Testverknüpfung angelegt' = 'test shortcut created'
    'Admin-Haken lässt sich setzen' = 'administrator check box can be set'
    'Ziel wird richtig gelesen' = 'target is read correctly'
    'Argumente werden richtig gelesen' = 'arguments are read correctly'
    'Admin-Haken wird gelesen' = 'administrator check box is read'
    'noch nicht umgebaut' = 'not converted yet'
    'Prüfung ohne Fehler' = 'check without errors'
    'Aufgabenname kommt von der Verknüpfung' = 'task name comes from the shortcut'
    '  info  Rechtebedarf: {0}' = '  info  Required rights: {0}'
    'Warnung: Ordner ohne Adminrechte beschreibbar' = 'warning: folder writable without administrator rights'
    '(Temp-Ordner sollte anschlagen)' = '(temp folder should trigger it)'
    'Startmenü-Verknüpfung derselben App gefunden' = 'Start menu shortcut of the same app found'
    'keine Startmenü-Warnung (Treffer im Startmenü)' = 'no Start menu warning (match in the Start menu)'
    'Test-ImStartmenue erkennt Startmenü' = 'Test-ImStartmenue recognizes the Start menu'
    'Test-ImStartmenue: anderer Ordner nicht' = 'Test-ImStartmenue: not another folder'
    'Umbau ohne Fehler bei weiteren Verknüpfungen' = 'conversion without errors for the other shortcuts'
    'zwei Einträge angelegt' = 'two entries created'
    'beide starten dieselbe Aufgabe' = 'both start the same task'
    'Startmenü-Verknüpfung zeigt auf schtasks' = 'Start menu shortcut points to schtasks'
    'Startmenü-Verknüpfung ruft dieselbe Aufgabe' = 'Start menu shortcut calls the same task'
    'Verknüpfung mit anderen Argumenten unverändert' = 'shortcut with other arguments unchanged'
    'Aufgabe vorhanden' = 'task exists'
    'Verknüpfung zeigt auf schtasks' = 'shortcut points to schtasks'
    'Admin-Haken ist entfernt (sonst fragt Windows weiter)' = 'administrator check box is cleared (otherwise Windows keeps prompting)'
    'Admin-Haken auch im Byte weg' = 'administrator flag cleared in the byte as well'
    'Aufgabe wird mit /run aufgerufen' = 'task is called with /run'
    'Symbol zeigt auf das Programm' = 'icon points to the program'
    'Verknüpfung startet minimiert' = 'shortcut starts minimized'
    'Original gesichert' = 'original backed up'
    'beide Einträge in der Liste' = 'both entries in the list'
    'Zustand in Ordnung' = 'state is OK'
    'Aufgabe mit höchsten Privilegien' = 'task with highest privileges'
    'Aufgabe ohne Zeitplan (nur manuell)' = 'task without a schedule (manual only)'
    'Aufgabe mit normaler Priorität' = 'task with normal priority'
    'mehrfacher Start erlaubt' = 'multiple instances allowed'
    'Argumente in der Aufgabe' = 'arguments in the task'
    'Programm in der Aufgabe' = 'program in the task'
    'zweiter Aufgabenname mit Zähler' = 'second task name with counter'
    'erneuter Umbau wird abgelehnt' = 'converting again is rejected'
    'Aufgabe bleibt, solange eine Verknüpfung sie nutzt' = 'task stays while a shortcut uses it'
    'Startmenü-Verknüpfung wieder auf das Programm' = 'Start menu shortcut points to the program again'
    'ein Eintrag übrig' = 'one entry left'
    'Umbau auf vorhandene Aufgabe' = 'conversion to an existing task'
    'Aufgabe gelöscht' = 'task deleted'
    'Startmenü-Verknüpfung zurück' = 'Start menu shortcut restored'
    'Verknüpfung wieder auf das Programm' = 'shortcut points to the program again'
    'Argumente wiederhergestellt' = 'arguments restored'
    'Arbeitsordner wiederhergestellt' = 'working folder restored'
    'Fensterstil wiederhergestellt' = 'window style restored'
    'Admin-Haken wiederhergestellt' = 'administrator check box restored'
    'Liste wieder leer' = 'list empty again'
    'System32 gilt als sicher' = 'System32 is considered safe'
    'Warnung: keine Startmenü-Verknüpfung' = 'warning: no Start menu shortcut'
    '  info  {0}' = '  info  {0}'
    '  info  Rechtebedarf notepad.exe: {0}' = '  info  Required rights notepad.exe: {0}'
    '  info  Rechtebedarf taskmgr.exe: {0}' = '  info  Required rights taskmgr.exe: {0}'
    '  Aufräumen: {0}' = '  Cleaning up: {0}'
    'Selbsttest: alles in Ordnung.' = 'Self-test: everything OK.'
    'Selbsttest: {0} Prüfung(en) fehlgeschlagen.' = 'Self-test: {0} check(s) failed.'
}.GetEnumerator() | ForEach-Object { $script:Englisch.Add($_.Key, $_.Value) }
