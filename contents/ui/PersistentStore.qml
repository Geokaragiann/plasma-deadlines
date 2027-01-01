import QtQuick
import QtCore as Core
import "Logic.js" as Logic

DeadlineStore {
    id: store
    // Each platform chooses a user-owned settings file, independent of its window.
    required property url storageLocation
    property string legacyEventsJson: "[]"

    // One user-owned file, independent of Plasma's containment and applet IDs.
    Core.Settings {
        id: disk
        location: store.storageLocation
    }

    function initialize() {
        disk.sync()
        var colors = {}
        try { colors = JSON.parse(disk.value("tagColorsJson", "{}")) } catch (error) {}
        var saved = disk.value("eventsJson", "")
        var legacy = store.legacyEventsJson
        var rawCatalog = disk.value("tagsJson", "")
        if (disk.value("pre15EventsJson", "") === "") {
            disk.setValue("pre15EventsJson", saved === "" ? legacy : saved)
            disk.setValue("pre15TagColorsJson", disk.value("tagColorsJson", "{}"))
            disk.sync()
        }
        if (saved === "") {
            store.load(legacy)
            if (store.ready)
                store.persist(JSON.stringify(store.events))
        } else {
            store.load(saved)
        }
        if (store.ready && store.loadCatalog(rawCatalog, colors)) {
            if (rawCatalog === "") store.saveCatalog(store.catalog)
            store.refreshVisible(true)
        }
    }

    readShared: function() {
        disk.sync()
        return disk.value("eventsJson", "")
    }
    readCatalog: function() {
        disk.sync()
        return disk.value("tagsJson", "")
    }
    readBackup: function(beforeUpgrade) {
        disk.sync()
        var raw = disk.value(beforeUpgrade ? "pre15EventsJson" : "backupEventsJson", "")
        if (!raw) return ""
        var events = JSON.parse(raw)
        var tags = beforeUpgrade ?
            Logic.decodeCatalog("", events, JSON.parse(disk.value("pre15TagColorsJson", "{}"))) :
            JSON.parse(disk.value("backupTagsJson", "[]"))
        return JSON.stringify({events: events, tags: tags}, null, 2)
    }
    onBackupRequested: {
        disk.sync()
        disk.setValue("backupEventsJson", disk.value("eventsJson", "[]"))
        disk.setValue("backupTagsJson", disk.value("tagsJson", "[]"))
        disk.sync()
    }
    onPersistCatalog: serialized => {
        disk.setValue("tagsJson", serialized)
        disk.sync()
    }
    onPersist: serialized => {
        disk.setValue("eventsJson", serialized)
        disk.sync()
        snapshot = serialized
    }
}
