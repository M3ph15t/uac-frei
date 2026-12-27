# UAC-Frei – Prüfung der Übersetzung
# Prüft die Übersetzung, ohne das Programm zu starten (keine Adminrechte nötig, ändert nichts):
#   powershell -NoProfile -ExecutionPolicy Bypass -File uebersetzung-pruefen.ps1
# Gemeldet werden: verwendete Texte ohne englischen Eintrag, Einträge ohne Verwendung, verschiedene
# Platzhalter, T mit einem Text, der sich nicht prüfen lässt, und sichtbare Texte, die an T vorbeigehen.

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

. (Join-Path $PSScriptRoot 'sprache.ps1')

# Texte, die in jeder Sprache gleich bleiben
$EIGENNAMEN = @('UAC-Frei', 'Sprache / Language')

$maengel = New-Object System.Collections.ArrayList
$benutzt = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
$dateien = @(Get-ChildItem -LiteralPath $PSScriptRoot -Filter *.ps1 -File | Where-Object { $_.Name -notin @('sprache.ps1', 'uebersetzung-pruefen.ps1') })

foreach ($d in $dateien) {
    $fehler = $null; $marken = $null
    $baum = [Management.Automation.Language.Parser]::ParseFile($d.FullName, [ref]$marken, [ref]$fehler)
    foreach ($f in $fehler) { [void]$maengel.Add("$($d.Name):$($f.Extent.StartLineNumber) Syntax: $($f.Message)") }

    $inT = New-Object System.Collections.ArrayList
    foreach ($b in $baum.FindAll({ param($k) $k -is [Management.Automation.Language.CommandAst] -and $k.GetCommandName() -ceq 'T' }, $true)) {
        $erstes = $b.CommandElements[1]
        if ($erstes -is [Management.Automation.Language.StringConstantExpressionAst]) {
            [void]$benutzt.Add($erstes.Value); [void]$inT.Add($erstes.Extent.StartOffset)
        } else { [void]$maengel.Add("$($d.Name):$($b.Extent.StartLineNumber) T ohne festen Text: $($b.Extent.Text)") }
    }
    $texte = $baum.FindAll({ param($k) $k -is [Management.Automation.Language.StringConstantExpressionAst] -or $k -is [Management.Automation.Language.ExpandableStringExpressionAst] }, $true)
    foreach ($t in $texte) {
        $wo = "$($d.Name):$($t.Extent.StartLineNumber)"
        foreach ($m in [regex]::Matches($t.Value, '\{\{T:(.+?)\}\}')) { [void]$benutzt.Add($m.Groups[1].Value) }
        # sichtbare XAML-Eigenschaften mit festem Text
        foreach ($m in [regex]::Matches($t.Value, '\b(?:Text|Content|Title|ToolTip)="([^"{&]*[A-Za-zÄÖÜäöü]{2}[^"]*)"')) {
            if ($m.Groups[1].Value -notin $EIGENNAMEN) { [void]$maengel.Add("$wo XAML ohne {{T:}}: $($m.Value)") }
        }
        # Umlaute oder ein Satz in einem Text, der nicht über T läuft (C#-Quelltext und XAML ausgenommen)
        if ($inT -notcontains $t.Extent.StartOffset -and $t.Value -notmatch '<\w+|DllImport' -and $t.Value -match '[ÄÖÜäöüß]' -and $t.Value -notin $EIGENNAMEN) {
            [void]$maengel.Add("$wo Text ohne T: $($t.Value)")
        }
    }
    # Ausgaben in die Konsole nur über T oder ohne Buchstaben
    foreach ($b in $baum.FindAll({ param($k) $k -is [Management.Automation.Language.CommandAst] -and $k.GetCommandName() -in @('Write-Host', 'Write-Warning', 'Write-Error') }, $true)) {
        $e = $b.CommandElements | Select-Object -Skip 1 -First 1
        if (($e -is [Management.Automation.Language.StringConstantExpressionAst] -or $e -is [Management.Automation.Language.ExpandableStringExpressionAst]) -and
            ($e.Extent.Text -replace '\$\(.*\)|\$[\w:]+', '') -match '[A-Za-z]{2}') {
            [void]$maengel.Add("$($d.Name):$($b.Extent.StartLineNumber) Ausgabe ohne T: $($e.Extent.Text)")
        }
    }
}

foreach ($k in $benutzt) { if (-not $script:Englisch.ContainsKey($k)) { [void]$maengel.Add("ohne Übersetzung: $k") } }
foreach ($k in $script:Englisch.Keys) {
    if (-not $benutzt.Contains($k)) { [void]$maengel.Add("nicht verwendet: $k") }
    $a = (@([regex]::Matches($k, '\{\d') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ' ')
    $b = (@([regex]::Matches($script:Englisch[$k], '\{\d') | ForEach-Object { $_.Value } | Sort-Object -Unique) -join ' ')
    if ($a -ne $b) { [void]$maengel.Add("Platzhalter verschieden: $k") }
    if ($script:Englisch[$k] -match '[ÄÖÜäöüß]') { [void]$maengel.Add("Umlaut im Englischen: $($script:Englisch[$k])") }
}

if ($maengel.Count) { $maengel | ForEach-Object { Write-Host $_ -ForegroundColor Red }; exit 1 }
Write-Host "Übersetzung vollständig: $($benutzt.Count) Texte in $($dateien.Count) Dateien." -ForegroundColor Green
exit 0
