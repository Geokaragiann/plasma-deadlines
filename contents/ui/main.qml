import QtQuick
import QtCore as Core
import QtQuick.Layouts
import org.kde.plasma.plasmoid 2.0
import org.kde.plasma.core as PlasmaCore
import org.kde.notification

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
        try {
            var colors = JSON.parse(disk.value("tagColorsJson", "{}"))
            if (colors && typeof colors === "object" && !Array.isArray(colors))
                eventStore.tagColors = Object.assign({}, eventStore.tagColors, colors)
        } catch (error) {}
        var saved = disk.value("eventsJson", "")
        var legacy = Plasmoid.configuration.eventsJson
        if (saved === "") {
            eventStore.load(legacy)
            if (eventStore.ready)
                eventStore.persist(JSON.stringify(eventStore.events))
        } else {
            eventStore.load(saved)
        }
    }

    DeadlineStore {
        id: eventStore
        readShared: function() {
            disk.sync()
            return disk.value("eventsJson", "")
        }
        onPersistTagColors: serialized => {
            disk.setValue("tagColorsJson", serialized)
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
