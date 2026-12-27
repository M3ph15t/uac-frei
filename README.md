# UAC-Frei

**English** | [Deutsch](README.de.md)

"UAC-free": starts selected programs with administrator rights without the UAC prompt appearing every time.
The interface is available in English and German.

**Start:** `UAC-Frei starten.cmd` in this folder; `Verknuepfung-auf-Desktop.cmd` creates a desktop shortcut for
it. Both ask for administrator rights once – this is needed to create tasks.

## How it works

1. "App from the Start menu": The file dialog opens in the Start menu (all users); your own Start menu and the
   desktop are available as shortcuts on the left. You choose the app's entry (`.lnk`). The tool then looks for
   all other shortcuts to the same program with the same arguments (both Start menus, both desktops, pinned
   icons under `User Pinned`) and converts them too – they all start the same task. That way the app starts
   directly as administrator from the Start menu, no matter which of its shortcuts you chose. If the Start menu
   has no matching shortcut, the confirmation dialog warns you.
2. The tool creates a task for the program in Task Scheduler under `UAC-Frei\`, with "Run with highest
   privileges" and without a schedule (it only runs when you start it).
3. If "Run as administrator" is checked on the shortcut, the check mark is cleared – otherwise Windows would
   keep prompting, just for `schtasks.exe`. Undoing brings it back. (The check mark is not one of the regular
   fields of a shortcut but a bit in the file header.)
4. The shortcut is rewritten to start this task: `schtasks.exe /run /tn "UAC-Frei\<name>"`. Icon and name stay
   the same; the `schtasks` window is set to "minimized" and therefore invisible.

These are all built-in Windows features. The UAC settings themselves are not changed.

## What it cannot do

- **Only through the converted shortcuts.** If you start the program another way (directly through the `.exe`,
  by double-clicking a file, by searching for the EXE in the Start menu, through a shortcut with other
  arguments), the prompt appears as before.
- **Pinned icons** in the taskbar are converted if they start the same program
  (`%AppData%\Microsoft\Internet Explorer\Quick Launch\User Pinned`). An icon you pin after the conversion is
  new – undo the app once and add it again.
- **Store apps** cannot be started through a scheduled task.
- **Arguments** are taken from the shortcut and fixed. Files you drag onto the shortcut do not reach the
  program.
- **After reinstalling** the program, its shortcut is often the original one again. It then shows up in the
  list as "shortcut back to original" and you convert it again.
- The program then runs as a child of Task Scheduler, not of Explorer. For normal programs with a window this
  makes no difference.

## Security

A task with highest privileges starts the program as administrator without asking. Before converting, the tool
therefore checks whether the program file or its folder can be written to without administrator rights, and
warns you if so. The reason: if any program could replace the file, the replaced content would silently get
administrator rights at the next start.

**So only use this for programs under `C:\Program Files` or `C:\Program Files (x86)`,** not for programs in
`Downloads`, `AppData` or on the desktop.

It also shows what the program requests according to its manifest:

| Shown | Meaning |
|---|---|
| `requireAdministrator` | always requires administrator rights – converting definitely helps |
| `highestAvailable` | takes the highest available rights – converting helps |
| `asInvoker` | does not request rights at startup; the prompt then comes from the program itself (as with Task Manager). Through the task it runs elevated from the beginning, so the prompt usually disappears anyway |

## Undo

Every converted shortcut has its own card (its tooltip says whether it is Start menu, desktop or taskbar).
Select a card and click "Undo" (or press Del): all shortcuts of the same app point to the program again, the task
is deleted, and Windows prompts again. (In the core, `Nimm-Zurueck` restores a single shortcut and only deletes
the task when no other shortcut uses it; `Nimm-ZurueckAlle` restores the whole app.) The badge on the right of
each card shows its state: green "no prompt", red with the reason if something was changed from outside (task
deleted, shortcut replaced, program gone, administrator check box set again).

## User interface

- **Light or dark** follows the Windows setting for apps (Settings → Personalization → Colors). Force it with
  `-Design hell` (light) or `-Design dunkel` (dark).
- **Language:** follows the Windows display language (German → German, anything else → English). Change it at
  the bottom right under "Sprache / Language" or at startup with `-Sprache en` or `-Sprache de`, e.g.
  `"UAC-Frei starten.cmd" -Sprache en`. Error messages and account names supplied by Windows itself stay in the
  Windows language.
- **Keys:** F5 refreshes the list, Del undoes the selected card, double-clicking a card starts the program
  through its task.
- **Log:** the button at the far right of the button row shows and hides it; the latest message is always in
  the bottom line.
- **Starting takes about two seconds** (measured without the UAC prompt), because Windows PowerShell only
  compiles the window technology (WPF) at startup. After that everything responds immediately.

## Files

| File | Purpose |
|---|---|
| `UAC-Frei starten.cmd` | launcher |
| `starter.ps1` | asks for administrator rights, shows startup errors as a message |
| `uac-frei.ps1` | user interface (WPF, part of Windows) |
| `kern.ps1` | logic (shortcuts, tasks, checks) |
| `sprache.ps1` | language selection and English texts |
| `Verknuepfung-auf-Desktop.cmd` | creates (or renews) the desktop shortcut |
| `desktop-verknuepfung.ps1` | the same as a script; `-Entfernen` removes the shortcut again |
| `selbsttest.ps1` | tests the core: creates a test task and removes it again; with `-OhneAufgaben` without a real task and without administrator rights |
| `uebersetzung-pruefen.ps1` | checks that every visible text is translated (changes nothing) |
| `daten\eintraege.json` | list of converted shortcuts with all original values |
| `daten\einstellungen.json` | selected language |
| `daten\sicherung\` | copy of every shortcut before the conversion |

## Portable

You can move or copy the whole folder anywhere, even to a USB stick: all paths in the tool are relative to its
own folder, nothing is installed and nothing is stored in the registry.

- **After moving it**, run `Verknuepfung-auf-Desktop.cmd` again – otherwise the old shortcut points to the old
  path.
- **Shortcuts that are already converted stay valid.** They depend on Windows Task Scheduler, not on this
  folder.
- **The tasks themselves do not move along.** On another PC the list is there, but the entries report "task
  missing".

The scripts are saved as **UTF-8 with BOM**. Without the BOM, Windows PowerShell 5.1 misreads the umlauts and
the files no longer run.

Self-test: `powershell -NoProfile -ExecutionPolicy Bypass -File selbsttest.ps1` (as administrator), or with
`-OhneAufgaben` (no administrator rights, creates no real task).

**Startup speed:** To find out whether an entry's task still exists, the list asks Task Scheduler directly
(`Test-AufgabeVorhanden` in `kern.ps1`) instead of using `Get-ScheduledTask`, whose first call loads a whole
module and cost about a second at every start.

## Troubleshooting

- **The prompt still appears:** First look at the badge on the card – if it says "still prompts (administrator
  check box set)", the check mark was set again later (shortcut properties, Advanced). Otherwise the program
  elevates itself while running, or an updater starts separately. Use "Start" to check whether starting through
  the task works without a prompt.
- **A black window flashes briefly:** `schtasks` runs minimized and should stay invisible. If something flashes
  anyway, it is due to Windows window management and cannot be reduced further.
- **Nothing happens:** Open Task Scheduler (button in the interface), find the task under `UAC-Frei` and choose
  "Run". The History tab shows the error.
- **"Administrator protection" in Windows 11:** If it is turned on, the behavior may differ. Only the classic
  UAC mode was tested (administrator protection off).

## License

MIT, see [LICENSE](LICENSE).
