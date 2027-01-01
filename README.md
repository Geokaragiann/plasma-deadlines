# Plasma Deadlines

A KDE Plasma 6 widget for tracking countdowns and reminders for exams, projects, and other events.

## Tags

Enter tags separated by commas in the event editor. Click an existing tag to toggle it. Use the dropdown above the list to filter deadlines. Tags disappear when no events use them. Filters never mute reminders.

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

### Search, links, colours and repeating events

Search event titles and tags using the search field. Add an optional http or https link in the event editor and use Open link to open it. Tags have shared colours. Select a tag in the editor and select a colour to change it for every event with that tag. University, Internships, Exams and Projects are available by default. Singular Internship and Exam tags are displayed as Internships and Exams.

Events can repeat daily, weekly, monthly or yearly. After the deadline and a five-minute grace period, a repeating event advances to its next future occurrence. Reminders already past when advancing are skipped. Monthly dates that do not exist use the final day of the month, then return to the original day when possible. Completing a repeating event stops its repetition until it is reopened.
