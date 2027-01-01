import QtQuick
import QtCore as Core
import "Logic.js" as Logic

DeadlineStore {
    id: store
    // The old INI is read only; it is deliberately not rewritten or deleted.
    required property url storageLocation
    property string legacyEventsJson: "[]"
    property string databaseName: "org.yorikas.deadlines.v151"
    property var backend: null

    Core.Settings {
        id: disk
        location: store.storageLocation
    }

    function legacyState(eventsRaw, tagsRaw, colorsRaw) {
        var events = Logic.decode(eventsRaw)
        var colors = {}
        try { colors = JSON.parse(colorsRaw || "{}") } catch (error) {}
        var tags = Logic.decodeCatalog(tagsRaw, events, colors)
        return Logic.encodeState(events, tags, [])
    }

    function initialize() {
        ready = false
        editError = ""
        if (!backend) {
            var factory = Qt.createComponent("SqlStorage.qml")
            if (factory.status !== Component.Ready) {
                loadError = "Storage module unavailable. Install Qt Quick LocalStorage (qml6-module-qtquick-localstorage on Debian/Ubuntu) and restart. Existing deadlines have not been changed."
                console.warn(factory.errorString())
                return
            }
            backend = factory.createObject(store, {databaseName: databaseName})
        }
        try {
            var raw = backend.get(false, "state")
            stateSnapshot = raw
            if (raw === null) {
                // A missing database after a successful migration is not a new
                // installation. Let the user recover instead of importing stale INI.
                if (backend.get(true, "initialized") !== null)
                    throw new Error("Deadline database is missing. Restore a backup.")
                disk.sync()
                var saved = disk.value("eventsJson", "")
                var eventsRaw = saved === "" ? legacyEventsJson : saved
                var tagsRaw = disk.value("tagsJson", "")
                var colorsRaw = disk.value("tagColorsJson", "{}")
                // Preserve both old backup generations if they exist and are valid.
                var backups = {}
                try {
                    var previous = disk.value("backupEventsJson", "")
                    if (previous !== "")
                        backups.previous = legacyState(previous, disk.value("backupTagsJson", "[]"), "{}")
                } catch (error) {}
                try {
                    var before = disk.value("pre15EventsJson", "")
                    if (before !== "")
                        backups.pre15 = legacyState(before, "", disk.value("pre15TagColorsJson", "{}"))
                } catch (error) {}
                if (Object.keys(backups).length) backend.put(true, backups)
                raw = legacyState(eventsRaw, tagsRaw, colorsRaw)
                // Keep a full migration copy independent of the primary database.
                backend.put(true, {pre151: raw})
                backend.write(raw, null, null)
            }
            // Write the marker only after the primary state has been committed.
            if (backend.get(true, "initialized") === null)
                backend.put(true, {initialized: "yes"})
            loadState(raw)
        } catch (error) {
            loadError = "Stored deadlines could not be opened. Use Tags / backups to recover. " + error.message
            ready = false
        }
    }

    readState: function() { return backend.get(false, "state") }
    writeState: function(raw, expected, backupState) { backend.write(raw, expected, backupState) }
    recoverState: function(raw) {
        if (!backend) throw new Error("Storage module unavailable.")
        var previous = backend.get(false, "state")
        if (previous !== stateSnapshot) throw new Error("Stored data changed. Reopen Deadlines before recovering.")
        if (previous !== null) backend.preserveCorrupt(previous)
        // The original legacy INI is left unchanged, including malformed JSON.
        backend.put(true, {initialized: "yes"})
        backend.write(raw, previous, null)
    }
    readBackup: function(which) {
        if (!backend) return ""
        var key = which === true ? "pre15" : which === false ? "previous" : which
        var raw = backend.get(true, key)
        if (raw === null) return ""
        var data = Logic.decodeState(raw)
        return JSON.stringify({events: data.events, tags: data.tags}, null, 2)
    }
}
