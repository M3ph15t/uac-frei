# UAC-Frei

[English](README.md) | **Deutsch**

Startet ausgewählte Programme mit Adminrechten, ohne dass jedes Mal die UAC-Abfrage kommt.

**Start:** `UAC-Frei starten.cmd` in diesem Ordner; `Verknuepfung-auf-Desktop.cmd` legt dafür eine
Desktop-Verknüpfung an.
Beides fragt einmal nach Adminrechten – das ist nötig, um Aufgaben anzulegen.

## Wie es arbeitet

1. „App aus dem Startmenü“: Der Auswahldialog öffnet im Startmenü (alle Benutzer); das eigene
   Startmenü und der Desktop stehen links als Schnellzugriff. Du wählst den Eintrag der App (`.lnk`).
   Das Werkzeug sucht dabei alle weiteren Verknüpfungen auf dasselbe Programm mit
   denselben Argumenten (beide Startmenüs, beide Desktops, angeheftete Symbole unter `User Pinned`)
   und baut sie gleich mit um – alle starten dieselbe Aufgabe. So startet die App aus dem Startmenü
   direkt als Administrator, egal welche ihrer Verknüpfungen du gewählt hast. Gibt es im Startmenü
   keine passende Verknüpfung, warnt der Bestätigungsdialog.
2. Das Werkzeug legt in der Aufgabenplanung unter `UAC-Frei\` eine Aufgabe für das Programm an,
   mit „Mit höchsten Privilegien ausführen“ und ohne Zeitplan (sie läuft nur, wenn du sie startest).
3. Ist an der Verknüpfung „Als Administrator ausführen“ angehakt, wird das Häkchen entfernt –
   sonst würde Windows weiter nachfragen, nur eben für `schtasks.exe`. Beim Zurücknehmen kommt es
   wieder. (Das Häkchen steckt nicht in den normalen Feldern einer Verknüpfung, sondern als Bit im
   Dateikopf.)
4. Die Verknüpfung wird so umgeschrieben, dass sie diese Aufgabe startet:
   `schtasks.exe /run /tn "UAC-Frei\<Name>"`. Symbol und Name bleiben, das Fenster von `schtasks`
   ist auf „minimiert“ gestellt und damit unsichtbar.

Das sind reine Windows-Bordmittel. An den UAC-Einstellungen selbst ändert sich nichts.

## Was damit nicht geht

- **Nur über die umgebauten Verknüpfungen.** Startest du das Programm anders (direkt über die `.exe`,
  per Doppelklick auf eine Datei, über die Startmenü-Suche nach der EXE, über eine Verknüpfung mit
  anderen Argumenten), kommt die Abfrage wie bisher.
- **Angeheftete Symbole** in der Taskleiste werden mitgenommen, wenn sie dasselbe Programm starten
  (`%AppData%\Microsoft\Internet Explorer\Quick Launch\User Pinned`). Ein Symbol, das du erst
  nach dem Umbau anheftest, ist neu – dann die App einmal zurücknehmen und neu aufnehmen.
- **Store-Apps** lassen sich nicht über eine geplante Aufgabe starten.
- **Argumente** werden fest aus der Verknüpfung übernommen. Dateien, die du auf die Verknüpfung
  ziehst, kommen beim Programm nicht an.
- **Nach einer Neuinstallation** des Programms ist seine Verknüpfung oft wieder die ursprüngliche.
  Dann erscheint sie in der Liste als „Verknüpfung wieder original“ und du baust sie neu um.
- Das Programm läuft danach als Kind der Aufgabenplanung, nicht als Kind des Explorers. Für normale
  Programme mit Fenster ist das ohne Belang.

## Sicherheit

Eine Aufgabe mit höchsten Privilegien startet das Programm ohne Rückfrage als Administrator. Deshalb
prüft das Werkzeug vor dem Umbau, ob die Programmdatei oder ihr Ordner auch ohne Adminrechte
beschreibbar ist, und warnt dann. Der Grund: Könnte ein beliebiges Programm die Datei austauschen,
bekäme der ausgetauschte Inhalt beim nächsten Start still Adminrechte.

**Nimm das also nur für Programme unter `C:\Program Files` oder `C:\Program Files (x86)`,** nicht für
Programme in `Downloads`, `AppData` oder auf dem Desktop.

Außerdem wird angezeigt, was das Programm laut seinem Manifest verlangt:

| Anzeige | Bedeutung |
|---|---|
| `requireAdministrator` | verlangt immer Adminrechte – der Umbau hilft sicher |
| `highestAvailable` | nimmt die höchsten verfügbaren Rechte – der Umbau hilft |
| `asInvoker` | fordert beim Start keine Rechte an; die Abfrage kommt dann aus dem Programm selbst (wie beim Task-Manager). Über die Aufgabe läuft es von Anfang an erhöht, meistens entfällt die Abfrage trotzdem |

## Zurücknehmen

Jede umgebaute Verknüpfung ist eine eigene Karte (unten steht, ob Startmenü, Desktop oder
Taskleiste). Karte auswählen, „Zurücknehmen“ (oder Taste Entf): Alle Verknüpfungen derselben App
zeigen wieder auf das Programm, die Aufgabe wird gelöscht, Windows fragt dann wieder nach. (Im Kern
nimmt `Nimm-Zurueck` eine einzelne Verknüpfung zurück und löscht die Aufgabe erst, wenn keine andere
sie mehr startet; `Nimm-ZurueckAlle` nimmt die ganze App zurück.) Das Schildchen rechts an jeder
Karte zeigt den Zustand: grün „ohne Abfrage“, rot mit Grund, wenn etwas von außen verändert wurde
(Aufgabe gelöscht, Verknüpfung ersetzt, Programm weg, Admin-Haken wieder gesetzt).

## Oberfläche

- **Hell oder dunkel** richtet sich nach der Windows-Einstellung für Apps (Einstellungen →
  Personalisierung → Farben). Erzwingen lässt es sich mit `uac-frei.ps1 -Design hell` bzw.
  `-Design dunkel`.
- **Sprache:** folgt der Anzeigesprache von Windows (Deutsch → Deutsch, sonst Englisch). Umstellen unten
  rechts unter „Sprache / Language“ oder beim Start mit `-Sprache de` bzw. `-Sprache en`, z. B.
  `"UAC-Frei starten.cmd" -Sprache en`. Fehlertexte und Kontonamen, die Windows selbst liefert, bleiben in
  der Sprache von Windows.
- **Tasten:** F5 aktualisiert die Liste, Entf nimmt die gewählte Karte zurück, ein Doppelklick auf
  eine Karte startet das Programm über die Aufgabe.
- **Protokoll:** der Knopf ganz rechts unten blendet es ein und aus; die letzte Meldung steht immer in
  der Zeile ganz unten.
- **Start dauert rund zwei Sekunden** (gemessen ohne die UAC-Abfrage), weil Windows PowerShell die Fenstertechnik (WPF) erst beim Start übersetzt. Danach
  reagiert alles sofort.

## Dateien

| Datei | Zweck |
|---|---|
| `UAC-Frei starten.cmd` | Starter |
| `starter.ps1` | fordert Adminrechte an, zeigt Startfehler als Meldung |
| `uac-frei.ps1` | Oberfläche (WPF, gehört zu Windows) |
| `kern.ps1` | Logik (Verknüpfungen, Aufgaben, Prüfungen) |
| `sprache.ps1` | Sprachwahl und englische Texte |
| `Verknuepfung-auf-Desktop.cmd` | legt die Desktop-Verknüpfung an (bzw. erneuert sie) |
| `desktop-verknuepfung.ps1` | dasselbe als Skript; `-Entfernen` löscht die Verknüpfung wieder |
| `selbsttest.ps1` | prüft den Kern durch: legt eine Testaufgabe an und nimmt sie wieder zurück; mit `-OhneAufgaben` ohne echte Aufgabe und ohne Adminrechte |
| `uebersetzung-pruefen.ps1` | prüft, ob jeder sichtbare Text übersetzt ist (ändert nichts) |
| `daten\eintraege.json` | Liste der umgebauten Verknüpfungen mit allen Originalwerten |
| `daten\einstellungen.json` | gewählte Sprache |
| `daten\sicherung\` | Kopie jeder Verknüpfung vor dem Umbau |

## Portabel

Der ganze Ordner lässt sich beliebig verschieben oder kopieren, auch auf einen Stick: Alle Pfade im
Werkzeug sind relativ zum eigenen Ordner, es wird nichts installiert und nichts in der Registry
abgelegt.

- **Nach dem Verschieben** `Verknuepfung-auf-Desktop.cmd` erneut aufrufen – die alte Verknüpfung
  zeigt sonst auf den alten Pfad.
- **Bereits umgebaute Verknüpfungen bleiben gültig.** Sie hängen an der Aufgabenplanung von Windows,
  nicht an diesem Ordner.
- **Die Aufgaben selbst wandern nicht mit.** Auf einem anderen Rechner ist die Liste zwar da, die
  Einträge melden dann aber „Aufgabe fehlt“.

Die Skripte sind **UTF-8 mit BOM** gespeichert. Ohne BOM liest Windows PowerShell 5.1 die Umlaute
falsch, und die Datei lässt sich nicht mehr ausführen.

Selbsttest: `powershell -NoProfile -ExecutionPolicy Bypass -File selbsttest.ps1` (als Administrator)
oder mit `-OhneAufgaben` (ohne Adminrechte, legt keine echte Aufgabe an).

**Tempo beim Start:** Ob die Aufgabe eines Eintrags noch da ist, fragt die Liste direkt bei
der Aufgabenplanung ab (`Test-AufgabeVorhanden` in `kern.ps1`), nicht über `Get-ScheduledTask`. Dessen
erster Aufruf lädt ein ganzes Modul und kostete bei jedem Start rund eine Sekunde.

## Wenn es nicht funktioniert

- **Es kommt weiter eine Abfrage:** Sieh zuerst auf das Schildchen an der Karte – steht dort
  „fragt noch nach (Admin-Haken gesetzt)“, wurde das Häkchen nachträglich wieder gesetzt
  (Eigenschaften der Verknüpfung, Erweitert). Sonst erhöht sich das Programm erst im Betrieb selbst,
  oder ein Updater startet getrennt. Prüfe mit „Starten“, ob der Start über die Aufgabe abfragefrei
  ist.
- **Kurzes schwarzes Fenster:** `schtasks` läuft minimiert, sollte also unsichtbar bleiben. Falls doch
  etwas aufblitzt, liegt es an der Fensterverwaltung von Windows und lässt sich nicht weiter drücken.
- **Nichts passiert:** Aufgabenplanung öffnen (Knopf in der Oberfläche), unter `UAC-Frei` die Aufgabe
  suchen und dort „Ausführen“ wählen. Das Verlaufsregister zeigt den Fehler.
- **„Administratorschutz“ von Windows 11:** Ist er eingeschaltet, kann sich das Verhalten ändern.
  Getestet wurde nur im klassischen UAC-Modus (Administratorschutz aus).


## Lizenz

MIT, siehe [LICENSE](LICENSE).
