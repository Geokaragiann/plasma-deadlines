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

    PersistentStore {
        id: eventStore
        storageLocation: Core.StandardPaths.writableLocation(Core.StandardPaths.GenericDataLocation)
                         + "/org.yorikas.deadlines/events.ini"
        legacyEventsJson: Plasmoid.configuration.eventsJson
        submitReminders: function(batch) {
            for (var i = 0; i < batch.length; i++) {
                var alert = notificationFactory.createObject(root, {
                    "title": batch[i].title,
                    "text": batch[i].message
                })
                if (!alert) return false
                alert.sendEvent()
            }
            return true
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

    Component.onCompleted: eventStore.initialize()

    fullRepresentation: Dashboard {
        store: eventStore
        textSize: Math.min(24, Math.max(12, Plasmoid.configuration.textSize || 16))
        onSizeRequested: pixels => { Plasmoid.configuration.textSize = pixels }
    }
}
