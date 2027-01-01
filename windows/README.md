# Deadlines for Windows

A standalone desktop window with the same countdowns, tags, event editor,
search, reminders, recurring events and backup format as Plasma Deadlines.
It works on 64-bit Windows 10 (1809 or later) and Windows 11. It is an ordinary
resizable desktop window, independent of the Windows Widgets board.

## Install

1. Open the [Windows build workflow](https://github.com/Geokaragiann/plasma-deadlines/actions/workflows/windows.yml).
2. Select a successful build, and download the **Deadlines-Windows-x64** artifact.
3. Extract the artifact and run `Deadlines-<version>-Windows-x64-Setup.exe`.
   The installer is per-user and does not request administrator access.
   Alternatively, extract the portable ZIP and run `Deadlines.exe` from its folder.
4. Open Deadlines from the Start menu or the shortcut.

The first builds are unsigned. Windows may show its unknown-publisher warning;
the source and build history can be reviewed in the repository. SHA-256
checksums accompany each build.

## Usage

- Click **+** and add events, use the tag dropdown or search, and click an
  event to edit it. Use **Aa** to resize text.
- Use **Pin on top** to keep the window above other programs.
- Enable **Settings → Start with Windows** to start in the notification area
  when you sign in. Startup is opt-in. Closing the window hides it in the tray;
  select the tray icon or launch Deadlines again to restore it. Use
  **Settings → Exit Deadlines** or the tray menu to quit completely.
- Reminders use the Windows notification area and display the latest reminder
  in the window. Windows notification preferences and Do Not Disturb apply.
  Deadlines must be running to send reminders; it catches up on applicable
  reminders when opened or resumed.
- **Tags → Export / import** copies/pastes JSON backups compatible with the
  KDE edition. **Settings → Open data folder** opens the local storage
  directory (normally `%LOCALAPPDATA%\Yorikas\Deadlines`). From v1.5.1, events and rotating backups live in separate SQLite databases
  under `OfflineStorage`. The previous `events.ini` is migrated once and left
  unchanged. Updates and uninstalling leave saved events alone. The Windows edition uses its own data unless you
  choose to import a backup.

## Build from Linux via GitHub

Push the source to the repository's `main` branch. Changes to the shared
interface, Windows code, metadata or tests trigger the **Build Deadlines for
Windows** workflow. You can also start the workflow manually from the Actions
tab. The Windows runner will compile the app, bundle Qt, test the packaged
executable, build a setup EXE and portable ZIP, and test the installer. Both
files and checksums are uploaded as artifacts of the successful run.

The build uses Qt 6.8.3, the matching MinGW-w64 13.1.0 compiler, CMake, Ninja,
and Inno Setup 6. No Windows VM or local Windows installation is needed for
the GitHub build.

## Desktop testing before distribution

Check that the program opens and can be reopened from its tray icon on an
actual Windows 10/11 desktop. Test notifications with Do Not Disturb disabled,
pinning, the startup option, resizing, and restarting or upgrading while
retaining events. The automated test checks the UI and storage using a
temporary data directory and does not enable startup or send tray messages.
