# Changelog

## v1.5.1

Reliability update for KDE Plasma and Windows.

- Introduced transactional SQLite storage with explicit save-failure reporting.
- Added separate rotating backups and confirmed recovery from malformed stored data.
- Persist pending reminders until they are submitted, so unexpected exits cannot silently discard queued reminders. A crash immediately after submission can cause a duplicate.
- Unchanged imports no longer overwrite automatic backups.
- Fixed the calendar anchor when changing recurring-event frequency.
- Existing events and tags are migrated automatically; the original INI is preserved.
- Expanded shared logic, Qt storage and installed Windows application tests.

### Installation

- **KDE Plasma 6:** Download the `.plasmoid`. Debian/Ubuntu users may need `sudo apt install qml6-module-qtquick-localstorage libqt6sql6-sqlite`.
- **Windows x64:** Download the Setup EXE or portable ZIP. The installer is unsigned and may trigger a publisher warning.
- SHA-256 checksums are provided for all three downloads. Export a JSON backup before upgrading.
