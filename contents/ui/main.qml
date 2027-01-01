import QtQuick
import QtCore as Core
import QtQuick.Layouts
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core as PlasmaCore
import org.kde.notification
import "Logic.js" as Logic

PlasmoidItem {
    id: root
    width: 420
    height: 310
    Layout.minimumWidth: 250
    Layout.minimumHeight: 140
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation

    // One user-owned file, independent of Plasma's containment and applet IDs.
    Core.Settings {
        id: disk
        location: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericDataLocation)
                  + "/org.yorikas.deadlines/events.ini"
    }

    function startStore() {
        disk.sync()
        var colors = {}
        try { colors = JSON.parse(disk.value("tagColorsJson", "{}")) } catch (error) {}
        var saved = disk.value("eventsJson", "")
        var legacy = Plasmoid.configuration.eventsJson
        var rawCatalog = disk.value("tagsJson", "")
        if (disk.value("pre15EventsJson", "") === "") {
            disk.setValue("pre15EventsJson", saved === "" ? legacy : saved)
            disk.setValue("pre15TagColorsJson", disk.value("tagColorsJson", "{}"))
            disk.sync()
        }
        if (saved === "") {
            eventStore.load(legacy)
            if (eventStore.ready)
                eventStore.persist(JSON.stringify(eventStore.events))
        } else {
            eventStore.load(saved)
        }
        if (eventStore.ready && eventStore.loadCatalog(rawCatalog, colors)) {
            if (rawCatalog === "") eventStore.saveCatalog(eventStore.catalog)
            eventStore.refreshVisible(true)
        }
    }

    DeadlineStore {
        id: eventStore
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
        onReminder: (title, message) => {
            var alert = notificationFactory.createObject(root, {
                "title": title,
                "text": message
            })
            if (alert)
                alert.sendEvent()
        }
    }

    // Standard KDE notification event; provided by Plasma Workspace itself.
    // No executable, extra service or external notification config is needed.
    Component {
        id: notificationFactory
        Notification {
            componentName: "plasma_workspace"
            eventId: "notification"
            flags: Notification.DefaultEvent
            iconName: "view-calendar"
            autoDelete: true
        }
    }

    Component.onCompleted: root.startStore()

    fullRepresentation: Dashboard {
        store: eventStore
        textSize: Math.min(24, Math.max(12, Plasmoid.configuration.textSize || 16))
        onSizeRequested: pixels => { Plasmoid.configuration.textSize = pixels }
    }
}
