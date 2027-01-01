# Deadlines for Windows

Track deadlines, set recurring reminders and organise events by tag.

**Windows 10 (1809+) and Windows 11 · x64 · No admin rights required**

## Download

Open [GitHub Releases](https://github.com/Geokaragiann/plasma-deadlines/releases/latest) and download the installer or portable ZIP.

| Version | How to start |
| --- | --- |
| Installer | Run the file ending in `Setup.exe`. |
| Portable | Extract the portable ZIP and run `Deadlines.exe` from that folder. |

The builds are unsigned, so Windows may show an unknown publisher warning. SHA-256 checksums are included.

## Quick start

- Click **+** to add a deadline or select an event to edit it.
- Enable **Settings → Start with Windows** to get reminders after signing in.
- Use **Tags → Export / import** to transfer events between Windows and KDE.

> **Reminders need Deadlines to be running.** Closing the window keeps it in the system tray. Click the tray icon to reopen it or choose **Settings → Exit Deadlines** to quit.

<details>
<summary>Local data and backups</summary>

**Settings → Open data folder** opens `%LOCALAPPDATA%\Yorikas\Deadlines`. Events and rotating backups use separate SQLite databases under `OfflineStorage`.

Version 1.5.1 migrates `events.ini` once and keeps the original file. Updates and uninstalling preserve your data.

</details>

<details>
<summary>Building from source</summary>

Run the [Windows workflow](https://github.com/Geokaragiann/plasma-deadlines/actions/workflows/windows.yml) from GitHub Actions. It builds and tests the app and installer on Windows. New versions are published to GitHub Releases after both Windows and Linux tests pass. Increment the version in `metadata.json` and update `CHANGELOG.md` before pushing a new release.

The workflow uses Qt 6.8.3, MinGW-w64 13.1.0, CMake, Ninja and Inno Setup 6. Test tray notifications and startup on a Windows desktop before release.

</details>
