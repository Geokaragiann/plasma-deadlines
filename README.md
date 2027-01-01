# Deadlines

A desktop app for tracking countdowns and reminders for exams, projects, and other events. The KDE Plasma 6 widget and standalone Windows edition share the same interface, event logic, and local data format.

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
- Local storage in `~/.local/share/org.yorikas.deadlines/events.ini`
- No external services, scripts, or network access required

## KDE requirements

- KDE Plasma 6.0 or newer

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

**Tags → Export / import** lets you copy all events and tags as JSON and paste a backup to import missing events. Imports keep existing event IDs and tag colours. The same panel can show the previous automatic backup or the backup created before upgrading to 1.5.0. Automatic backups are held in the local settings file. Copy exported JSON to a separate file for an independent backup.
