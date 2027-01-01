import QtQuick
import QtQuick.Controls.Fusion as Controls
import QtQuick.Layouts
import QtQuick.Window
import QtCore as Core

Controls.ApplicationWindow {
    id: root
    required property var host
    readonly property alias deadlineStore: eventStore
    readonly property alias dashboard: dashboardView
    width: 450
    height: 380
    minimumWidth: 270
    minimumHeight: 210
    title: "Deadlines"
    visible: false
    color: "#17191c"
    flags: Qt.Window | (preferences.pinned ? Qt.WindowStaysOnTopHint : 0)

    palette.window: "#17191c"
    palette.windowText: "#e7e9ed"
    palette.base: "#26292e"
    palette.alternateBase: "#202328"
    palette.text: "#e7e9ed"
    palette.button: "#30343a"
    palette.buttonText: "#e7e9ed"
    palette.highlight: "#789dd1"
    palette.highlightedText: "#111317"
    palette.placeholderText: "#a2a7af"

    property string lastReminder: ""
    Timer {
        id: reminderBatch
        interval: 500
    }

    Core.Settings {
        id: preferences
        location: root.host.preferencesLocation
        category: "display"
        property int textSize: 16
        property bool pinned: false
    }

    PersistentStore {
        id: eventStore
        storageLocation: root.host.storageLocation
        submitReminders: function(batch) {
            if (!root.host.notifyBatch(batch)) return false
            var body = batch.map(function(alert) { return alert.title + "\n" + alert.message }).join("\n\n")
            root.lastReminder = (reminderBatch.running && root.lastReminder ? root.lastReminder + "\n\n" : "") + body
            reminderBatch.restart()
            return true
        }
    }

    Component.onCompleted: eventStore.initialize()

    onClosing: (event) => {
        if (root.host.trayAvailable && !root.host.quitting) {
            event.accepted = false
            root.hide()
        } else {
            root.host.quit()
        }
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Dashboard {
            id: dashboardView
            Layout.fillWidth: true
            Layout.fillHeight: true
            store: eventStore
            textSize: Math.min(24, Math.max(12, preferences.textSize))
            onSizeRequested: pixels => preferences.textSize = pixels
        }

        RowLayout {
            visible: root.lastReminder !== ""
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 4
            Controls.ScrollView {
                id: reminderScroll
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(96, reminderLabel.implicitHeight)
                clip: true
                contentWidth: availableWidth
                Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff
                Controls.Label {
                    id: reminderLabel
                    width: reminderScroll.availableWidth
                    text: root.lastReminder
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    color: "#edc584"
                }
            }
            Controls.ToolButton {
                text: "×"
                Accessible.name: "Dismiss last reminder"
                onClicked: root.lastReminder = ""
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.topMargin: 3
            Layout.bottomMargin: 3

            Controls.CheckBox {
                text: "Pin on top"
                checked: preferences.pinned
                onToggled: preferences.pinned = checked
                Accessible.name: "Keep Deadlines above other windows"
            }

            Item { Layout.fillWidth: true }

            Controls.ToolButton {
                id: options
                text: "Settings ▾"
                Accessible.name: "Windows settings"
                onClicked: appMenu.open()
                Controls.Menu {
                    id: appMenu
                    y: -implicitHeight
                    Controls.MenuItem {
                        text: "Start with Windows"
                        visible: root.host.startupSupported
                        height: visible ? implicitHeight : 0
                        checkable: true
                        checked: root.host.startupEnabled
                        onTriggered: {
                            if (!root.host.setStartupEnabled(checked)) {
                                root.lastReminder = "Could not change the Windows startup setting."
                                checked = Qt.binding(function() { return root.host.startupEnabled })
                            }
                        }
                    }
                    Controls.MenuItem {
                        text: "Hide to tray"
                        enabled: root.host.trayAvailable
                        onTriggered: root.hide()
                    }
                    Controls.MenuItem {
                        text: "Open data folder"
                        onTriggered: root.host.openDataFolder()
                    }
                    Controls.MenuSeparator {}
                    Controls.MenuItem {
                        text: "Exit Deadlines"
                        onTriggered: root.host.quit()
                    }
                }
            }
        }
    }
}
