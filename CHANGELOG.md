# Changelog / Änderungen

## 27.12.2026

**English**

- The interface and messages are now available in English. The language follows Windows (German, otherwise English) and can be changed at the bottom right or with `-Sprache auto|de|en`.
- Fixed: the restart with administrator rights failed if the folder path contained spaces.
- Fixed: under PowerShell 7, the launcher and the desktop shortcut looked for `powershell.exe` in the wrong folder.
- The self-test has a new switch `-OhneAufgaben` that uses mocks instead of real tasks.
- The README is now in English; the German one is [README.de.md](README.de.md).

**Deutsch**

- Oberfläche und Meldungen gibt es jetzt auch auf Englisch. Die Sprache folgt Windows (Deutsch, sonst Englisch) und lässt sich unten rechts oder mit `-Sprache auto|de|en` festlegen.
- Behoben: Der Neustart mit Adminrechten scheiterte, wenn der Ordnerpfad Leerzeichen enthielt.
- Behoben: Unter PowerShell 7 suchten Starter und Desktop-Verknüpfung `powershell.exe` im falschen Ordner.
- Der Selbsttest hat den neuen Schalter `-OhneAufgaben`, der statt echter Aufgaben Attrappen benutzt.
- Die README ist jetzt englisch, die deutsche Fassung steht in [README.de.md](README.de.md).

## 18.12.2026

First version / Erste Veröffentlichung.
