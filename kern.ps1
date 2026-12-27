# UAC-Frei – Kern (Logik ohne Oberfläche)
# Legt für ein Programm eine geplante Aufgabe mit höchsten Privilegien an und schreibt die
# Verknüpfung so um, dass sie diese Aufgabe startet. Dadurch entfällt die UAC-Abfrage beim Start
# über diese Verknüpfung. Nur Windows-Bordmittel (Aufgabenplanung, WScript.Shell).
#
# Alle Funktionen hier arbeiten ohne Oberfläche und sind einzeln testbar (siehe selbsttest.ps1).

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# Texte in der gespeicherten Sprache; die Aufrufer setzen mit Setze-Sprache ihren Schalter -Sprache durch
. (Join-Path $PSScriptRoot 'sprache.ps1')
Setze-Sprache ''

$script:AufgabenOrdner = '\UAC-Frei\'
$script:DatenOrdner     = Join-Path $PSScriptRoot 'daten'
$script:EintraegeDatei  = Join-Path $script:DatenOrdner 'eintraege.json'
$script:SicherungOrdner = Join-Path $script:DatenOrdner 'sicherung'
$script:Schtasks        = Join-Path $env:WINDIR 'System32\schtasks.exe'

# Startmenü (Benutzer und alle Benutzer) – von dort starten die meisten Programme
$script:StartmenueOrdner = @(
    [Environment]::GetFolderPath('Programs'),
    [Environment]::GetFolderPath('CommonPrograms')
) | Where-Object { $_ }
# Wo weitere Verknüpfungen auf dasselbe Programm liegen können; sie werden beim Umbau mitgenommen
$script:SuchOrdner = @($script:StartmenueOrdner) + @(
    [Environment]::GetFolderPath('Desktop'),
    [Environment]::GetFolderPath('CommonDesktopDirectory'),
    (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned')
) | Where-Object { $_ }

# ---------------------------------------------------------------- Hilfsfunktionen

function Test-Erhoeht {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    (New-Object Security.Principal.WindowsPrincipal $id).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Initialisiere-Daten {
    foreach ($o in @($script:DatenOrdner, $script:SicherungOrdner)) {
        if (-not (Test-Path -LiteralPath $o)) { New-Item -ItemType Directory -Path $o -Force | Out-Null }
    }
}

function Lade-Eintraege {
    Initialisiere-Daten
    if (-not (Test-Path -LiteralPath $script:EintraegeDatei)) { return @() }
    try {
        $roh = Get-Content -LiteralPath $script:EintraegeDatei -Raw -Encoding UTF8
        if ([string]::IsNullOrWhiteSpace($roh)) { return @() }
        $d = $roh | ConvertFrom-Json
        if ($null -eq $d) { return @() }
        return @($d)
    } catch {
        throw (T 'Die Liste {0} ist beschädigt: {1}' $script:EintraegeDatei $_.Exception.Message)
    }
}

function Speichere-Eintraege($Eintraege) {
    Initialisiere-Daten
    $text = if (@($Eintraege).Count -eq 0) { '[]' } else { ConvertTo-Json @($Eintraege) -Depth 6 }
    # UTF-8 mit BOM, damit Umlaute in jeder PowerShell-Fassung stimmen
    [IO.File]::WriteAllText($script:EintraegeDatei, $text, (New-Object Text.UTF8Encoding $true))
}

# ---------------------------------------------------------------- Verknüpfungen

# „Als Administrator ausführen“ steckt nicht in den Feldern, die WScript.Shell kennt, sondern als
# Bit 13 der LinkFlags im Kopf der .lnk (Byte 0x15, Wert 0x20). Bleibt das Flag beim Umbau stehen,
# fragt Windows weiterhin nach – dann eben für schtasks.exe.
function Hole-AdminFlag([string]$Pfad) {
    $b = [IO.File]::ReadAllBytes($Pfad)
    if ($b.Length -le 0x15) { return $false }
    ($b[0x15] -band 0x20) -ne 0
}

function Setze-AdminFlag([string]$Pfad, [bool]$An) {
    $b = [IO.File]::ReadAllBytes($Pfad)
    if ($b.Length -le 0x15) { return }
    $neu = if ($An) { $b[0x15] -bor 0x20 } else { $b[0x15] -band 0xDF }
    if ($neu -ne $b[0x15]) {
        $b[0x15] = [byte]$neu
        [IO.File]::WriteAllBytes($Pfad, $b)
    }
}

function Hole-Verknuepfung([string]$Pfad) {
    if (-not (Test-Path -LiteralPath $Pfad -PathType Leaf)) { throw (T 'Verknüpfung nicht gefunden: {0}' $Pfad) }
    $voll = (Resolve-Path -LiteralPath $Pfad).ProviderPath
    $sh = New-Object -ComObject WScript.Shell
    try {
        $l = $sh.CreateShortcut($voll)
        [pscustomobject]@{
            Pfad           = $voll
            Ziel           = $l.TargetPath
            Argumente      = $l.Arguments
            Arbeitsordner  = $l.WorkingDirectory
            Symbol         = $l.IconLocation
            Beschreibung   = $l.Description
            Fensterstil    = [int]$l.WindowStyle
            Tastenkombi    = $l.Hotkey
            AlsAdmin       = Hole-AdminFlag $voll
        }
    } finally {
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh)
    }
}

function Setze-Verknuepfung([string]$Pfad, [hashtable]$Felder) {
    $sh = New-Object -ComObject WScript.Shell
    try {
        $l = $sh.CreateShortcut($Pfad)
        foreach ($k in $Felder.Keys) {
            $wert = [string]$Felder[$k]
            switch ($k) {
                'Ziel'          { $l.TargetPath       = $wert }
                'Argumente'     { $l.Arguments        = $wert }
                'Arbeitsordner' { $l.WorkingDirectory = $wert }
                # IconLocation und Hotkey nehmen keinen Leerwert an (ArgumentException) – dann unverändert lassen
                'Symbol'        { if (-not [string]::IsNullOrWhiteSpace($wert)) { $l.IconLocation = $wert } }
                'Tastenkombi'   { if (-not [string]::IsNullOrWhiteSpace($wert)) { $l.Hotkey       = $wert } }
                'Beschreibung'  { $l.Description      = $wert }
                # erlaubt sind nur 1 (normal), 3 (maximiert), 7 (minimiert)
                'Fensterstil'   { $l.WindowStyle = if ([int]$Felder[$k] -in @(1, 3, 7)) { [int]$Felder[$k] } else { 1 } }
                default         { throw (T 'Unbekanntes Feld der Verknüpfung: {0}' $k) }
            }
        }
        $l.Save()
    } finally {
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh)
    }
}

function Test-IstUmgebaut($Verknuepfung) {
    $z = [string]$Verknuepfung.Ziel
    $z -and ([IO.Path]::GetFileName($z) -ieq 'schtasks.exe')
}

function Test-ImStartmenue([string]$Pfad) {
    foreach ($o in $script:StartmenueOrdner) {
        if ($Pfad -like ((Join-Path $o '') + '*')) { return $true }
    }
    $false
}

# Sucht im Startmenü, auf den Desktops und bei den angehefteten Symbolen nach Verknüpfungen, die
# dasselbe Programm mit denselben Argumenten starten. Eine App hat oft mehrere davon – würde nur
# eine umgebaut, fragt Windows beim Start über die anderen (z. B. das Startmenü) weiter nach.
function Finde-PassendeVerknuepfungen([string]$Ziel, [string]$Argumente, [string]$Ausser) {
    $treffer = New-Object System.Collections.ArrayList
    if (-not $Ziel) { return @() }
    $sh = New-Object -ComObject WScript.Shell
    try {
        foreach ($o in $script:SuchOrdner) {
            if (-not (Test-Path -LiteralPath $o -PathType Container)) { continue }
            foreach ($f in @(Get-ChildItem -LiteralPath $o -Filter *.lnk -Recurse -File -ErrorAction SilentlyContinue)) {
                if ($Ausser -and $f.FullName -ieq $Ausser) { continue }
                if ($treffer -contains $f.FullName) { continue }
                try { $l = $sh.CreateShortcut($f.FullName) } catch { continue }
                if ([string]$l.TargetPath -ieq $Ziel -and ([string]$l.Arguments).Trim() -eq ([string]$Argumente).Trim()) {
                    [void]$treffer.Add($f.FullName)
                }
            }
        }
    } finally {
        [void][Runtime.InteropServices.Marshal]::ReleaseComObject($sh)
    }
    @($treffer)
}

# ---------------------------------------------------------------- Prüfungen

# Verlangt die EXE laut Manifest Adminrechte? Sucht im Datenstrom nach den Manifest-Begriffen.
# Liefert Art (fester Begriff für Vergleiche) und Text (Anzeige).
function Hole-Rechtebedarf([string]$Exe) {
    try {
        $info = Get-Item -LiteralPath $Exe
        if ($info.Length -gt 200MB) { return [pscustomobject]@{ Art = 'unbekannt'; Text = (T 'unbekannt (Datei zu groß zum Prüfen)') } }
        $fs = [IO.File]::OpenRead($Exe)
        try {
            $puffer = New-Object byte[] (1MB)
            $rest = ''
            $gefunden = @{}
            while (($n = $fs.Read($puffer, 0, $puffer.Length)) -gt 0) {
                $text = $rest + [Text.Encoding]::ASCII.GetString($puffer, 0, $n)
                foreach ($w in @('requireAdministrator', 'highestAvailable', 'asInvoker')) {
                    if (-not $gefunden.ContainsKey($w) -and $text.Contains($w)) { $gefunden[$w] = $true }
                }
                if ($gefunden.ContainsKey('requireAdministrator')) { break }
                # Überlappung, damit ein Begriff an der Blockgrenze nicht verloren geht
                $rest = $text.Substring([Math]::Max(0, $text.Length - 64))
            }
            if     ($gefunden.ContainsKey('requireAdministrator')) { [pscustomobject]@{ Art = 'requireAdministrator'; Text = (T 'verlangt immer Adminrechte (requireAdministrator)') } }
            elseif ($gefunden.ContainsKey('highestAvailable'))     { [pscustomobject]@{ Art = 'highestAvailable'; Text = (T 'verlangt die höchsten verfügbaren Rechte (highestAvailable)') } }
            elseif ($gefunden.ContainsKey('asInvoker'))            { [pscustomobject]@{ Art = 'asInvoker'; Text = (T 'fordert beim Start keine Adminrechte (asInvoker)') } }
            else                                                   { [pscustomobject]@{ Art = 'keinManifest'; Text = (T 'kein Manifest gefunden') } }
        } finally { $fs.Dispose() }
    } catch {
        [pscustomobject]@{ Art = 'unbekannt'; Text = (T 'nicht prüfbar ({0})' $_.Exception.Message) }
    }
}

# Könnte ein Programm ohne Adminrechte die EXE austauschen? Dann wäre die Aufgabe ein Einfallstor.
function Test-SchreibbarOhneAdmin([string]$Pfad) {
    $unsicher = @()
    $harmlos = @(
        'S-1-5-18',          # System
        'S-1-5-19','S-1-5-20',
        'S-1-5-32-544',      # Administratoren
        'S-1-5-32-549','S-1-5-32-551',
        'S-1-5-80-956008885-3418522649-1831038044-1853292631-2271478464'  # TrustedInstaller
    )
    $schreibend = 'WriteData|CreateFiles|AppendData|CreateDirectories|Write$|WriteAttributes|Modify|FullControl|Delete|TakeOwnership|ChangePermissions'
    foreach ($ziel in @($Pfad, (Split-Path -Parent $Pfad))) {
        if (-not (Test-Path -LiteralPath $ziel)) { continue }
        try { $acl = Get-Acl -LiteralPath $ziel } catch { continue }
        foreach ($regel in $acl.Access) {
            if ($regel.AccessControlType -ne 'Allow') { continue }
            if ("$($regel.FileSystemRights)" -notmatch $schreibend) { continue }
            try {
                $sid = if ($regel.IdentityReference -is [Security.Principal.SecurityIdentifier]) {
                    $regel.IdentityReference.Value
                } else {
                    $regel.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
                }
            } catch { continue }
            if ($harmlos -contains $sid) { continue }
            if ($sid -match '^S-1-5-32-544$') { continue }
            # Ersteller-Besitzer vererbt nur auf neue Dateien – für vorhandene EXEs ohne Belang
            if ($sid -eq 'S-1-3-0' -or $sid -eq 'S-1-3-4') { continue }
            $name = $sid
            try { $name = $regel.IdentityReference.Value } catch { }
            $unsicher += $name
        }
    }
    @($unsicher | Select-Object -Unique)
}

# Der Name der Verknüpfung ist aussagekräftiger als der der EXE – bei einer Verknüpfung auf
# powershell.exe oder cmd.exe wäre der EXE-Name sonst völlig nichtssagend.
function Baue-Aufgabennamen([string]$LnkPfad, [string]$Exe, $VorhandeneNamen) {
    $basis = [IO.Path]::GetFileNameWithoutExtension($LnkPfad)
    if (-not $basis.Trim()) { $basis = [IO.Path]::GetFileNameWithoutExtension($Exe) }
    $basis = ($basis -replace '[\\/:*?"<>|]', '_').Trim()
    if (-not $basis) { $basis = 'Programm' }
    $name = $basis; $i = 2
    # auch gegen Aufgaben prüfen, die schon in Windows stehen (z. B. aus einer früheren Liste)
    while (($VorhandeneNamen -contains $name) -or (Hole-Aufgabe $name)) { $name = "$basis ($i)"; $i++ }
    $name
}

# ---------------------------------------------------------------- Aufgaben

function Hole-Aufgabe([string]$Name) {
    Get-ScheduledTask -TaskPath $script:AufgabenOrdner -TaskName $Name -ErrorAction SilentlyContinue
}

# Nur die Frage "gibt es die Aufgabe?" – direkt über die Aufgabenplanung statt über Get-ScheduledTask.
# Dessen erster Aufruf lädt ein ganzes Modul und kostet rund eine Sekunde; das bremste jeden Programmstart,
# weil die Liste den Zustand jedes Eintrags prüft. Klappt der direkte Weg nicht, gilt der alte.
$script:Aufgabenplanung = $null
function Test-AufgabeVorhanden([string]$Name) {
    try {
        if ($null -eq $script:Aufgabenplanung) {
            $dienst = New-Object -ComObject Schedule.Service
            $dienst.Connect()
            $script:Aufgabenplanung = $dienst
        }
    } catch {
        return [bool](Hole-Aufgabe $Name)
    }
    try {
        [void]$script:Aufgabenplanung.GetFolder($script:AufgabenOrdner.TrimEnd('\')).GetTask($Name)
        return $true
    } catch {
        # Ordner oder Aufgabe gibt es nicht
        return $false
    }
}

function Neue-Aufgabe {
    param(
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)][string]$Ziel,
        [string]$Argumente = '',
        [string]$Arbeitsordner = ''
    )
    if (-not (Test-Erhoeht)) { throw (T 'Zum Anlegen einer Aufgabe mit höchsten Privilegien sind Adminrechte nötig.') }

    $aktionArgs = @{ Execute = $Ziel }
    if ($Argumente)                                        { $aktionArgs.Argument         = $Argumente }
    if ($Arbeitsordner -and (Test-Path -LiteralPath $Arbeitsordner)) { $aktionArgs.WorkingDirectory = $Arbeitsordner }
    $aktion = New-ScheduledTaskAction @aktionArgs

    $konto = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $prinzipal = New-ScheduledTaskPrincipal -UserId $konto -LogonType Interactive -RunLevel Highest

    # Priority 4 = normal (Aufgaben laufen sonst mit niedriger Priorität)
    # MultipleInstances Parallel: das Programm lässt sich mehrfach starten
    # ExecutionTimeLimit 0: der Taskplaner beendet das Programm nicht nach drei Tagen
    $einst = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries `
        -MultipleInstances Parallel -ExecutionTimeLimit ([TimeSpan]::Zero) -Priority 4
    $einst.StartWhenAvailable = $false
    $einst.DisallowStartIfOnBatteries = $false

    Register-ScheduledTask -TaskPath $script:AufgabenOrdner -TaskName $Name -Action $aktion `
        -Principal $prinzipal -Settings $einst -Description (T 'UAC-Frei: startet {0} mit Adminrechten ohne Abfrage' $Ziel) `
        -Force | Out-Null
    "$($script:AufgabenOrdner)$Name".TrimStart('\')
}

function Entferne-Aufgabe([string]$Name) {
    if (Hole-Aufgabe $Name) {
        Unregister-ScheduledTask -TaskPath $script:AufgabenOrdner -TaskName $Name -Confirm:$false
        return $true
    }
    $false
}

function Starte-Aufgabe([string]$Name) {
    if (-not (Hole-Aufgabe $Name)) { throw (T 'Aufgabe ''{0}'' ist nicht (mehr) vorhanden.' $Name) }
    Start-ScheduledTask -TaskPath $script:AufgabenOrdner -TaskName $Name
}

# ---------------------------------------------------------------- Umbau

# Prüft eine Verknüpfung und liefert alles, was die Oberfläche vor dem Umbau anzeigen soll.
function Pruefe-Verknuepfung([string]$LnkPfad, [switch]$OhneSuche) {
    $v = Hole-Verknuepfung $LnkPfad
    $fehler = $null; $warnungen = @(); $ohneStartmenue = $false

    if (Test-IstUmgebaut $v) {
        $fehler = T 'Diese Verknüpfung startet schon eine geplante Aufgabe. Zum Ändern erst zurücknehmen.'
    } elseif (-not $v.Ziel) {
        $fehler = T 'Die Verknüpfung hat kein Programm als Ziel (vielleicht eine Store-App oder ein Ordner).'
    } elseif (-not (Test-Path -LiteralPath $v.Ziel -PathType Leaf)) {
        $fehler = T 'Das Ziel der Verknüpfung gibt es nicht: {0}' $v.Ziel
    } elseif ([IO.Path]::GetExtension($v.Ziel) -notin @('.exe', '.com')) {
        $fehler = T 'Das Ziel ist kein Programm: {0}' $v.Ziel
    } elseif ($v.Ziel -like "$env:ProgramFiles\WindowsApps\*") {
        $fehler = T 'Store-Apps lassen sich nicht über eine geplante Aufgabe starten.'
    }

    $eintraege = Lade-Eintraege
    if (-not $fehler -and ($eintraege | Where-Object { $_.Lnk -ieq $v.Pfad })) {
        $fehler = T 'Diese Verknüpfung steht schon in der Liste.'
    }

    $bedarf = $null
    $unsicher = @()
    if (-not $fehler) {
        $b = Hole-Rechtebedarf $v.Ziel
        $bedarf = $b.Text
        if ($b.Art -in @('asInvoker', 'keinManifest')) {
            $warnungen += T 'Das Programm fordert beim Start selbst keine Adminrechte an. Die Abfrage kommt dann erst aus dem Programm heraus (wie beim Task-Manager) oder von einem Updater. Über die Aufgabe läuft es von Anfang an mit Adminrechten, die Abfrage entfällt dadurch meist trotzdem – sicher ist das aber nicht.'
        }
        $unsicher = @(Test-SchreibbarOhneAdmin $v.Ziel)
        if ($unsicher.Count) {
            $warnungen += T 'Die Programmdatei oder ihr Ordner lässt sich ohne Adminrechte ändern (betrifft: {0}). Dann könnte jedes Programm die Datei austauschen und bekäme über die Aufgabe still Adminrechte. Besser nur für Programme unter ''Program Files'' verwenden.' ($unsicher -join ', ')
        }
    }

    $aufgabenname = $null
    $weitere = @()
    if (-not $fehler) {
        $aufgabenname = Baue-Aufgabennamen $v.Pfad $v.Ziel @($eintraege | ForEach-Object { $_.Aufgabe })
        if (-not $OhneSuche) {
            # weitere Verknüpfungen auf dasselbe Programm (Startmenü, Desktop, Taskleiste) gleich mitnehmen
            $bekannt = @($eintraege | ForEach-Object { $_.Lnk })
            $weitere = @(Finde-PassendeVerknuepfungen $v.Ziel $v.Argumente $v.Pfad |
                Where-Object { $bekannt -notcontains $_ })
            if (-not (Test-ImStartmenue $v.Pfad) -and -not @($weitere | Where-Object { Test-ImStartmenue $_ }).Count) {
                $ohneStartmenue = $true
                $warnungen += T 'Im Startmenü gibt es keine Verknüpfung auf dieses Programm (mit denselben Argumenten). Der Start über das Startmenü fragt deshalb weiter nach – ohne Abfrage startet es nur über die gewählte Verknüpfung.'
            }
        }
    }

    [pscustomobject]@{
        Verknuepfung = $v
        Fehler       = $fehler
        Warnungen    = $warnungen
        Rechtebedarf = $bedarf
        Unsicher     = $unsicher
        Aufgabenname = $aufgabenname
        Weitere      = $weitere
        OhneStartmenue = $ohneStartmenue
    }
}

# Legt die Aufgabe an und schreibt die Verknüpfung um. Erwartet das Ergebnis von Pruefe-Verknuepfung.
# Mit -VorhandeneAufgabe wird keine neue Aufgabe angelegt, sondern die Verknüpfung auf eine schon
# vorhandene umgeschrieben (weitere Verknüpfung derselben App).
function Baue-Um($Pruefung, [string]$VorhandeneAufgabe) {
    if ($Pruefung.Fehler) { throw $Pruefung.Fehler }
    Initialisiere-Daten
    $v = $Pruefung.Verknuepfung
    $name = if ($VorhandeneAufgabe) { $VorhandeneAufgabe } else { $Pruefung.Aufgabenname }

    # Original sichern: Kopie der .lnk und alle Felder in der Liste
    $sicherung = Join-Path $script:SicherungOrdner ("{0}_{1}_{2}.lnk" -f ($name -replace '[\\/:*?"<>|]', '_'),
        (Get-Date -Format 'yyyyMMdd-HHmmss'), ([IO.Path]::GetFileNameWithoutExtension($v.Pfad) -replace '[\\/:*?"<>|]', '_'))
    Copy-Item -LiteralPath $v.Pfad -Destination $sicherung -Force

    if ($VorhandeneAufgabe) {
        if (-not (Test-AufgabeVorhanden $name)) { throw (T 'Aufgabe ''{0}'' ist nicht vorhanden.' $name) }
        $aufgabe = "$($script:AufgabenOrdner)$name".TrimStart('\')
    } else {
        $aufgabe = Neue-Aufgabe -Name $name -Ziel $v.Ziel -Argumente $v.Argumente -Arbeitsordner $v.Arbeitsordner
    }

    try {
        # Symbol behalten: zeigte die Verknüpfung das Symbol des Ziels, wird es jetzt ausdrücklich gesetzt
        $symbol = if ($v.Symbol -and $v.Symbol -notmatch '^\s*,?\s*0?\s*$') { $v.Symbol } else { "$($v.Ziel),0" }
        Setze-Verknuepfung $v.Pfad @{
            Ziel          = $script:Schtasks
            Argumente     = "/run /tn `"$aufgabe`""
            Arbeitsordner = ''
            Symbol        = $symbol
            Fensterstil   = 7   # minimiert – das Fenster von schtasks bleibt unsichtbar
            Beschreibung  = T 'UAC-Frei: startet {0} über die Aufgabe {1} (ohne UAC-Abfrage)' $v.Ziel $aufgabe
        }
        # Entscheidend: War an der Verknüpfung „Als Administrator ausführen“ gesetzt, würde Windows
        # sonst weiter nachfragen – jetzt für schtasks.exe. Die Rücknahme setzt das Flag zurück.
        Setze-AdminFlag $v.Pfad $false
    } catch {
        # Verknüpfung ließ sich nicht ändern: eigene Aufgabe wieder entfernen, damit nichts Halbes bleibt
        if (-not $VorhandeneAufgabe) { try { Entferne-Aufgabe $name | Out-Null } catch {} }
        Remove-Item -LiteralPath $sicherung -Force -ErrorAction SilentlyContinue
        throw
    }

    $eintrag = [pscustomobject]@{
        Aufgabe       = $name
        Aufgabenpfad  = $aufgabe
        Lnk           = $v.Pfad
        Programm      = $v.Ziel
        Argumente     = $v.Argumente
        Arbeitsordner = $v.Arbeitsordner
        Symbol        = $v.Symbol
        Fensterstil   = $v.Fensterstil
        Beschreibung  = $v.Beschreibung
        Tastenkombi   = $v.Tastenkombi
        AlsAdmin      = $v.AlsAdmin
        Sicherung     = $sicherung
        Angelegt      = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
    }
    Speichere-Eintraege (@(Lade-Eintraege) + $eintrag)
    $eintrag
}

# Baut die gewählte Verknüpfung um und dazu alle weiteren Verknüpfungen derselben App, die
# Pruefe-Verknuepfung gefunden hat (Startmenü, Desktop, Taskleiste). Alle starten dieselbe Aufgabe.
function Baue-UmMitWeiteren($Pruefung) {
    $haupt = Baue-Um $Pruefung
    $eintraege = @($haupt)
    $fehler = @()
    foreach ($w in @($Pruefung.Weitere)) {
        try {
            $pw = Pruefe-Verknuepfung $w -OhneSuche
            if ($pw.Fehler) { $fehler += "${w}: $($pw.Fehler)"; continue }
            $eintraege += Baue-Um $pw $haupt.Aufgabe
        } catch {
            $fehler += "${w}: $($_.Exception.Message)"
        }
    }
    [pscustomobject]@{ Eintraege = $eintraege; Fehler = $fehler }
}

# Alle Einträge, die dieselbe Aufgabe starten (= dieselbe App)
function Hole-Geschwister($Eintrag) {
    @(Lade-Eintraege | Where-Object { $_.Aufgabe -ieq $Eintrag.Aufgabe })
}

# Macht den Umbau rückgängig: Verknüpfung auf das Programm zurück, Aufgabe löschen.
function Nimm-Zurueck($Eintrag) {
    $meldungen = @()
    $lnkDa = Test-Path -LiteralPath $Eintrag.Lnk -PathType Leaf
    if ($lnkDa) {
        $jetzt = Hole-Verknuepfung $Eintrag.Lnk
        if (Test-IstUmgebaut $jetzt) {
            Setze-Verknuepfung $Eintrag.Lnk @{
                Ziel          = $Eintrag.Programm
                Argumente     = [string]$Eintrag.Argumente
                Arbeitsordner = [string]$Eintrag.Arbeitsordner
                Symbol        = [string]$Eintrag.Symbol
                Fensterstil   = [int]$Eintrag.Fensterstil
                Beschreibung  = [string]$Eintrag.Beschreibung
            }
            # „Als Administrator ausführen“ so wiederherstellen, wie es vorher war
            # (ältere Einträge kennen das Feld noch nicht – dann bleibt es aus)
            $alsAdmin = $false
            if ($Eintrag.PSObject.Properties.Name -contains 'AlsAdmin') { $alsAdmin = [bool]$Eintrag.AlsAdmin }
            Setze-AdminFlag $Eintrag.Lnk $alsAdmin
            $meldungen += if ($alsAdmin) { T 'Verknüpfung zurückgesetzt: {0} (mit „Als Administrator ausführen“)' $Eintrag.Lnk } else { T 'Verknüpfung zurückgesetzt: {0}' $Eintrag.Lnk }
        } else {
            $meldungen += T 'Verknüpfung zeigt schon nicht mehr auf eine Aufgabe – unverändert gelassen: {0}' $Eintrag.Lnk
        }
    } else {
        $meldungen += T 'Verknüpfung nicht mehr vorhanden: {0}' $Eintrag.Lnk
    }

    # Die Aufgabe nur löschen, wenn keine andere Verknüpfung derselben App sie noch startet
    $andere = @(Hole-Geschwister $Eintrag | Where-Object { $_.Lnk -ine $Eintrag.Lnk })
    if ($andere.Count) { $meldungen += T 'Aufgabe bleibt, {0} weitere Verknüpfung(en) starten sie noch: {1}' $andere.Count $Eintrag.Aufgabenpfad }
    elseif (Entferne-Aufgabe $Eintrag.Aufgabe) { $meldungen += T 'Aufgabe gelöscht: {0}' $Eintrag.Aufgabenpfad }
    else { $meldungen += T 'Aufgabe war nicht mehr vorhanden: {0}' $Eintrag.Aufgabenpfad }

    Speichere-Eintraege @(Lade-Eintraege | Where-Object { $_.Lnk -ine $Eintrag.Lnk -or $_.Aufgabe -ine $Eintrag.Aufgabe })
    $meldungen
}

# Nimmt die ganze App zurück: alle Verknüpfungen, die dieselbe Aufgabe starten, und die Aufgabe.
function Nimm-ZurueckAlle($Eintrag) {
    $meldungen = @()
    foreach ($e in @(Hole-Geschwister $Eintrag)) { $meldungen += @(Nimm-Zurueck $e) }
    if (-not $meldungen.Count) { $meldungen = @(Nimm-Zurueck $Eintrag) }
    $meldungen
}

# Zustand eines Eintrags für die Liste in der Oberfläche: Ok (ja/nein) und Text (Anzeige)
function Hole-Zustand($Eintrag) {
    [array]$teile = @()
    if (-not (Test-AufgabeVorhanden $Eintrag.Aufgabe)) { $teile += T 'Aufgabe fehlt' }
    if (-not (Test-Path -LiteralPath $Eintrag.Lnk -PathType Leaf)) { $teile += T 'Verknüpfung fehlt' }
    else {
        $jetzt = Hole-Verknuepfung $Eintrag.Lnk
        if (-not (Test-IstUmgebaut $jetzt)) { $teile += T 'Verknüpfung wieder original' }
        # damit fragt Windows trotz Umbau weiter nach
        elseif ($jetzt.AlsAdmin) { $teile += T 'fragt noch nach (Admin-Haken gesetzt)' }
    }
    if (-not (Test-Path -LiteralPath $Eintrag.Programm -PathType Leaf)) { $teile += T 'Programm fehlt' }
    [pscustomobject]@{ Ok = ($teile.Count -eq 0); Text = $(if ($teile.Count) { $teile -join ', ' } else { T 'in Ordnung' }) }
}
