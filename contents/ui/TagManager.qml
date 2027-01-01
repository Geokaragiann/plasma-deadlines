import QtQuick
import QtQuick.Controls.Fusion as Controls
import QtQuick.Layouts
import "Logic.js" as Logic

Controls.ApplicationWindow {
    id: manager
    required property var store
    width: 460
    height: 480
    minimumWidth: 350
    minimumHeight: 340
    visible: false
    title: "Manage tags and backups"
    flags: Qt.Dialog
    color: "#17191c"
    palette.window: "#17191c"
    palette.windowText: "#e7e9ed"
    palette.base: "#26292e"
    palette.text: "#e7e9ed"
    palette.button: "#30343a"
    palette.buttonText: "#e7e9ed"
    palette.highlight: "#789dd1"
    palette.highlightedText: "#111317"
    property string message: ""
    function openManager() {
        store.pullChanges()
        message = ""
        show()
        raise()
        requestActivate()
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 16
        spacing: 10
        Controls.Label { text: "Tags"; font.bold: true }
        RowLayout {
            Layout.fillWidth: true
            Controls.TextField {
                id: nameField
                objectName: "newTagField"
                Layout.fillWidth: true
                placeholderText: "New tag name"
                maximumLength: 80
                onAccepted: addButton.clicked()
            }
            Controls.Button {
                id: addButton
                text: "Add"
                enabled: manager.store.ready && nameField.text.trim() !== ""
                onClicked: {
                    if (manager.store.addTag(nameField.text)) {
                        nameField.clear()
                        manager.message = ""
                    } else manager.message = "Enter a unique tag name without commas."
                }
            }
        }
        Controls.Label {
            Layout.fillWidth: true
            text: "Choose a colour or delete a tag. Changes apply immediately to all deadlines."
            color: "#a5aab2"
            wrapMode: Text.WordWrap
        }
        Controls.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            ColumnLayout {
                width: parent.width
                Repeater {
                    model: manager.store.tags
                    delegate: RowLayout {
                        id: tagRow
                        required property string modelData
                        Layout.fillWidth: true
                        Rectangle {
                            width: 12; height: 12
                            color: manager.store.colorForTag(tagRow.modelData)
                        }
                        Controls.Label {
                            Layout.fillWidth: true
                            text: tagRow.modelData
                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                        }
                        Controls.Button {
                            text: "Colour"
                            onClicked: {
                                colours.tag = tagRow.modelData
                                colours.open()
                            }
                        }
                        Controls.Button {
                            text: "Delete"
                            onClicked: {
                                confirm.tag = tagRow.modelData
                                confirm.open()
                            }
                        }
                    }
                }
            }
        }
        Controls.Label {
            Layout.fillWidth: true
            visible: !!manager.message
            text: manager.message
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }
        RowLayout {
            Layout.fillWidth: true
            Controls.Button {
                text: "Export / import"
                onClicked: {
                    transferText.text = manager.store.exportData()
                    transfer.open()
                }
            }
            Item { Layout.fillWidth: true }
            Controls.Button { text: "Done"; onClicked: manager.close() }
        }
    }
    Controls.Dialog {
        id: colours
        property string tag: ""
        title: "Choose tag colour"
        modal: true
        anchors.centerIn: parent
        standardButtons: Controls.Dialog.Cancel
        Flow {
            width: 240
            spacing: 5
            Repeater {
                model: Logic.palette
                delegate: Controls.ToolButton {
                    required property string modelData
                    implicitWidth: 35; implicitHeight: 35
                    Accessible.name: "Set tag colour " + modelData
                    background: Rectangle {
                        color: modelData
                        border.width: manager.store.colorForTag(colours.tag) === modelData ? 3 : 1
                        border.color: "#777777"
                    }
                    onClicked: {
                        if (manager.store.setTagColor(colours.tag, modelData)) colours.close()
                    }
                }
            }
        }
    }
    Controls.Dialog {
        id: confirm
        property string tag: ""
        title: "Delete tag?"
        modal: true
        anchors.centerIn: parent
        standardButtons: Controls.Dialog.Yes | Controls.Dialog.No
        Controls.Label {
            width: 280
            text: 'Remove "' + confirm.tag + '" from all events? The events themselves will be kept.'
            textFormat: Text.PlainText
            wrapMode: Text.WordWrap
        }
        onAccepted: manager.store.deleteTag(tag)
    }
    Controls.Dialog {
        id: transfer
        title: "Export or import deadlines"
        width: Math.min(manager.width - 24, 420)
        height: Math.min(manager.height - 24, 400)
        anchors.centerIn: parent
        modal: true
        standardButtons: Controls.Dialog.Close
        ColumnLayout {
            anchors.fill: parent
            Controls.Label {
                Layout.fillWidth: true
                text: "Copy the JSON to save a backup. Paste a backup here to import missing events. Existing IDs and tag colours are kept."
                wrapMode: Text.WordWrap
            }
            Controls.ScrollView {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Controls.TextArea {
                    id: transferText
                    selectByMouse: true
                    wrapMode: TextEdit.WrapAnywhere
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Controls.Button {
                    text: "Previous backup"
                    enabled: !!manager.store.readBackup
                    onClicked: {
                        try {
                            var backup = manager.store.readBackup(false)
                            if (backup) transferText.text = backup
                        } catch (error) {}
                    }
                }
                Controls.Button {
                    text: "Before upgrade"
                    enabled: !!manager.store.readBackup
                    onClicked: {
                        try {
                            var backup = manager.store.readBackup(true)
                            if (backup) transferText.text = backup
                        } catch (error) {}
                    }
                }
            }
            RowLayout {
                Controls.Button { text: "Copy all"; onClicked: { transferText.selectAll(); transferText.copy() } }
                Controls.Button {
                    text: "Import"
                    onClicked: {
                        try {
                            var count = manager.store.importData(transferText.text)
                            manager.message = "Imported " + count + " new events."
                            transfer.close()
                        } catch (error) {
                            manager.message = "Invalid backup. No changes were saved."
                            transfer.close()
                        }
                    }
                }
            }
        }
    }
}
