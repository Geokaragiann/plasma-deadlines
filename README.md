# Deadlines

A desktop app for tracking countdowns and reminders for exams, projects, and other events. The KDE Plasma 6 widget and standalone Windows edition share the same interface, event logic, and local data format.

## Downloads

Get the latest KDE plasmoid, Windows installer, portable ZIP and SHA-256 checksums from [GitHub Releases](https://github.com/Geokaragiann/plasma-deadlines/releases/latest). Releases are published automatically from successful builds on main when the version in `metadata.json` has not already been released. Published downloads are not replaced; increment the version for a new release. See [the changelog](CHANGELOG.md).

## Windows 10 and 11

See [Windows installation and build instructions](windows/README.md). The [Windows build workflow](https://github.com/Geokaragiann/plasma-deadlines/actions/workflows/windows.yml) creates an installer and portable ZIP on a Windows runner.

## Tags

Enter tags separated by commas in the event editor. Click an existing tag to toggle it. Use the dropdown above the list to filter deadlines. Tags are saved independently of events. Open **Tags** to create, colour or delete tags, including the initial defaults. Deleting a tag removes its assignments and preserves the events. Filters never mute reminders.

## Features

- Countdowns for upcoming deadlines, sorted by due date
- Native KDE notifications for reminders at configurable offsets
- Add, edit, complete, and delete events from the widget
- Past and upcoming event views
- Configurable shared tag colours
- Adjustable text size
- Transactional local SQLite storage with independent rotating backups (v1.5.1+)
- No external services, scripts, or network access required

## KDE requirements

- KDE Plasma 6.0 or newer
- Qt Quick LocalStorage and the Qt SQLite driver. On Debian/Ubuntu: `sudo apt install qml6-module-qtquick-localstorage libqt6sql6-sqlite`. Other distributions may bundle these with Qt Declarative.

## KDE installation

Copy the applet directory into your local Plasma plasmoids directory:

```bash
mkdir -p ~/.local/share/plasma/plasmoids
cp -r org.yorikas.deadlines ~/.local/share/plasma/plasmoids/
```

Or install it as a package:

```bash
kpackagetool6 --type Plasma/Applet --install .
```

Restart Plasma Shell or log out and back in, then add the **Deadlines** widget to your desktop or panel.

To update an existing installation:

```bash
kpackagetool6 --type Plasma/Applet --upgrade .
```

## Usage

- Click **+** to add a deadline.
- Use **Aa** to change the text size.
- Use **Past** and **Upcoming** to switch views.
- Click an event to edit, complete, or delete it.

## Project layout

```text
metadata.json
contents/
  config/main.xml
  ui/
    main.qml
    Dashboard.qml
    DeadlineStore.qml
    PersistentStore.qml
    SqlStorage.qml
    EventEditor.qml
    TagManager.qml
    Logic.js
```

## License

MIT

### Search, links, colours and repeating events

Search titles and tags using the search field. Saving an event clears the search so the saved item can be found. Add an optional http or https link in the event editor and use **Open link** to open it. Manage shared tag colours in **Tags**. Existing custom tags and colours are migrated on upgrade.

Events can repeat daily, weekly, monthly or yearly, with an optional inclusive end date. Repeating events advance as soon as the deadline arrives. Reminders track each occurrence, including lead times that overlap earlier occurrences. On waking or restarting, the widget catches up with the most recent crossed threshold for each reminder offset, discarding expired alerts except deadline alerts up to five minutes late. Notifications require the widget or standalone app to be running. Repetition uses the original local wall-clock time, with a temporary adjustment for nonexistent times during daylight-saving changes. Monthly and yearly dates use the last valid day when necessary and return to the original day when possible.

Choose **Complete this occurrence** to advance one occurrence or **Stop series** to complete the repeating event. If the event has changed in another widget instance, reopen it before editing or deleting.

### Backups

**Tags → Export / import** lets you copy all events and tags as JSON and paste a backup to import missing events. Imports keep existing event IDs and tag colours. The same panel can show the previous automatic backup or the backup created before upgrading to 1.5.0. Starting with 1.5.1, the previous two distinct pre-edit states are kept in a separate SQLite backup database. An unchanged import does not rotate them. The original `events.ini` (on KDE, `~/.local/share/org.yorikas.deadlines/events.ini`) is read once during migration and is left unchanged; the migration snapshot is also retained separately. The SQLite files live under Qt's application-specific QML OfflineStorage directory (on Windows, in the Deadlines data directory). Do not downgrade and edit the old INI as though it were current.

If event or tag JSON is unreadable, open **Backups → Export / import**, select a saved backup or paste valid JSON, and confirm **Recover**. The damaged payload is preserved before replacement. If the SQLite database file itself is physically damaged or inaccessible, recovery may still require restoring the file manually. Export JSON to another drive for protection against losing the entire data directory.

Event and tag changes commit together; failed writes are reported instead of being presented as saved. Reminders are recorded in a persistent outbox until submitted to KDE or Windows. On restart pending reminders are retried. The OS does not provide a delivery receipt, so a crash after submission but before acknowledgement may cause a duplicate. This deliberately favours a duplicate over a lost alert.
