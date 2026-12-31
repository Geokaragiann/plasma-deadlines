# Plasma Deadlines

A KDE Plasma 6 widget for tracking countdowns and reminders for exams, projects, and other events.

## Features

- Countdowns for upcoming deadlines, sorted by due date
- Native KDE notifications for reminders at configurable offsets
- Add, edit, complete, and delete events from the widget
- Past and upcoming event views
- Optional per-event colors
- Adjustable text size
- Local storage in `~/.local/share/org.yorikas.deadlines/events.ini`
- No external services, scripts, or network access required

## Requirements

- KDE Plasma 6.0 or newer

## Installation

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
    EventEditor.qml
    Logic.js
```

## License

MIT
