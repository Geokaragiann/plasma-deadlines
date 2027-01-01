import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Controls.Fusion as Fusion
import QtQuick.Layouts
import QtQuick.Window
import "Logic.js" as Logic

Rectangle {
    id: dashboard
    required property var store
    property int textSize: 16
    property bool sizing: false
    signal sizeRequested(int pixels)
    readonly property alias eventEditor: editor
    readonly property alias tagManager: manager
    color: "#17191c"
    border.color: "#383c42"
    border.width: 1
    radius: 0

    Layout.minimumWidth: 250
    Layout.minimumHeight: 140
    Layout.preferredWidth: 420
    Layout.preferredHeight: 310

    function timerColor(event) {
        var left = event.due - dashboard.store.nowMs
        return left <= Logic.day * Logic.minute ? "#ff8e8e" :
               left <= 7 * Logic.day * Logic.minute ? "#edc584" : "#e4e6ea"
    }

    component HeaderButton: QQC2.ToolButton {
        id: control
        hoverEnabled: true
        padding: 6
        implicitHeight: 30
        background: Rectangle {
            color: control.down ? "#42474f" :
                   control.hovered || control.activeFocus ? "#30343a" : "transparent"
            border.color: control.activeFocus ? "#92b8ec" : "transparent"
        }
        contentItem: Text {
            text: control.text
            color: control.enabled ? "#e4e6ea" : "#777c84"
            font: control.font
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 8

        RowLayout {
            Layout.fillWidth: true
            spacing: 3
            Text {
                Layout.fillWidth: true
                visible: !dashboard.sizing && !dashboard.store.tags.length
                text: dashboard.store.showPast ? "Past events" : "Deadlines"
                color: "#f0f1f3"
                font.pixelSize: dashboard.textSize + 2
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Fusion.ComboBox {
                id: filter
                objectName: "tagFilter"
                visible: !dashboard.sizing && dashboard.store.tags.length > 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                implicitWidth: 100
                Accessible.name: "Filter by tag"
                model: [dashboard.store.showPast ? "All past events" : "All deadlines"].concat(dashboard.store.tags)
                currentIndex: dashboard.store.tags.indexOf(dashboard.store.tagFilter) + 1
                onActivated: index => { dashboard.store.tagFilter = index ? dashboard.store.tags[index-1] : "" }
                background: Rectangle { color: filter.hovered ? "#30343a" : "#22262b" }
                indicator: Text {
                    anchors.right: parent.right
                    anchors.rightMargin: 5
                    anchors.verticalCenter: parent.verticalCenter
                    text: "▾"
                    color: "#e4e6ea"
                }
                contentItem: Text {
                    text: filter.displayText
                    textFormat: Text.PlainText
                    color: "#f0f1f3"
                    font.pixelSize: dashboard.textSize
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
            }
            HeaderButton {
                objectName: "sizeButton"
                text: "Aa"
                font.pixelSize: 15
                Accessible.name: "Adjust font size"
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: "Adjust font size"
                onClicked: dashboard.sizing = true
                visible: !dashboard.sizing
            }
            HeaderButton {
                objectName: "pastButton"
                visible: !dashboard.sizing
                text: dashboard.store.showPast ? "Upcoming" : "Past"
                font.pixelSize: dashboard.textSize - 2
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: dashboard.store.showPast ? "Show upcoming events" : "Show expired and completed events"
                onClicked: dashboard.store.showPast = !dashboard.store.showPast
            }
            HeaderButton {
                objectName: "addButton"
                visible: !dashboard.sizing
                text: "+"
                font.pixelSize: 22
                implicitWidth: 32
                enabled: dashboard.store.ready
                Accessible.name: "Add event"
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: "Add event"
                onClicked: editor.openEvent(null)
            }
            RowLayout {
                visible: dashboard.sizing
                Layout.fillWidth: true
                spacing: 3
                HeaderButton {
                    objectName: "smaller"
                    text: "−"
                    font.pixelSize: 20
                    implicitWidth: 30
                    Accessible.name: "Decrease font size"
                    enabled: dashboard.textSize > 12
                    onClicked: dashboard.sizeRequested(dashboard.textSize - 1)
                }
                Text {
                    Layout.fillWidth: true
                    text: dashboard.textSize + " px"
                    color: "#e4e6ea"
                    horizontalAlignment: Text.AlignHCenter
                    font.pixelSize: 14
                }
                HeaderButton {
                    objectName: "larger"
                    text: "+"
                    font.pixelSize: 20
                    implicitWidth: 30
                    Accessible.name: "Increase font size"
                    enabled: dashboard.textSize < 24
                    onClicked: dashboard.sizeRequested(dashboard.textSize + 1)
                }
                HeaderButton {
                    text: "Reset"
                    font.pixelSize: 12
                    onClicked: dashboard.sizeRequested(16)
                }
                HeaderButton {
                    objectName: "sizeDone"
                    text: "Done"
                    font.pixelSize: 13
                    onClicked: dashboard.sizing = false
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Fusion.TextField {
                id: search
                objectName: "searchField"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                placeholderText: "Search events"
                Accessible.name: "Search events"
                text: dashboard.store.searchText
                onTextEdited: dashboard.store.searchText = text
            }
            HeaderButton {
                text: dashboard.store.ready ? "Tags" : "Backups"
                objectName: "manageTagsButton"
                onClicked: manager.openManager()
                QQC2.ToolTip.visible: hovered
                QQC2.ToolTip.text: "Manage tags and backups"
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 1
            color: "#383c42"
        }

        Text {
            Layout.fillWidth: true
            visible: !!dashboard.store.storageError && dashboard.store.ready
            text: dashboard.store.storageError
            color: "#edc584"
            wrapMode: Text.WordWrap
            textFormat: Text.PlainText
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Text {
                anchors.centerIn: parent
                width: Math.max(0, parent.width - 16)
                visible: dashboard.store.loadError || !dashboard.store.shownEvents.length
                text: dashboard.store.loadError || (dashboard.store.searchText ? "No matching events." : dashboard.store.showPast ? "No past events." : "No upcoming events.\nUse + to add one.")
                color: "#a5aab2"
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: dashboard.textSize - 1
                lineHeight: 1.35
                wrapMode: Text.WordWrap
                textFormat: Text.PlainText
            }

            ListView {
                id: eventList
                objectName: "eventList"
                anchors.fill: parent
                model: dashboard.store.shownEvents
                visible: !dashboard.store.loadError
                spacing: 0
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                QQC2.ScrollBar.vertical: QQC2.ScrollBar {
                    id: scrollBar
                    policy: QQC2.ScrollBar.AsNeeded
                }

                delegate: QQC2.AbstractButton {
                    id: eventRow
                    required property var modelData
                    width: Math.max(0, ListView.view.width - (scrollBar.visible ? 10 : 0))
                    readonly property bool stacked: width < dashboard.textSize * 16
                    height: Math.max(42, contentItem.implicitHeight + topPadding + bottomPadding + 8)
                    hoverEnabled: true
                    focusPolicy: Qt.StrongFocus
                    leftPadding: 5
                    rightPadding: 5
                    text: modelData.title
                    Accessible.name: modelData.title + ", " + timerLabel.text
                    onClicked: editor.openEvent(modelData)

                    background: Rectangle {
                        color: eventRow.down ? "#383d45" :
                               eventRow.hovered || eventRow.activeFocus ? "#24282d" : "transparent"
                        border.color: eventRow.activeFocus ? "#92b8ec" : "transparent"
                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: parent.width
                            height: 1
                            color: "#2b2e33"
                        }
                    }

                    contentItem: GridLayout {
                        columns: eventRow.stacked ? 1 : 2
                        columnSpacing: 8
                        rowSpacing: 2

                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                            spacing: 3
                            Text {
                                Layout.fillWidth: true
                                color: "#f0f1f3"
                                font.pixelSize: dashboard.textSize
                                font.weight: Font.Medium
                                text: eventRow.modelData.title
                                elide: Text.ElideRight
                                textFormat: Text.PlainText
                            }
                            Text {
                                Layout.fillWidth: true
                                color: "#a5aab2"
                                font.pixelSize: 11
                                text: Qt.formatDateTime(new Date(eventRow.modelData.due), "dd MMM yyyy · HH:mm") + (eventRow.modelData.repeat ? " · ↻ " + eventRow.modelData.repeat : "")
                                elide: Text.ElideRight
                            }
                            Flow {
                                id: tagFlow
                                Layout.fillWidth: true
                                Layout.minimumWidth: 0
                                Layout.preferredHeight: implicitHeight
                                visible: eventRow.modelData.tags.length > 0
                                spacing: 5
                                Repeater {
                                    model: eventRow.modelData.tags
                                    delegate: Text {
                                        required property string modelData
                                        text: modelData
                                        width: Math.min(implicitWidth, tagFlow.width)
                                        wrapMode: Text.Wrap
                                        color: dashboard.store.colorForTag(modelData)
                                        textFormat: Text.PlainText
                                        font.pixelSize: dashboard.textSize - 3
                                    }
                                }
                            }
                        }

                        ColumnLayout {
                        QQC2.ToolButton {
                            visible: !!eventRow.modelData.link
                            text: "Open link ↗"
                            Accessible.name: "Open event link"
                            onClicked: { if (/^https?:\/\/[^\s]+$/i.test(eventRow.modelData.link)) Qt.openUrlExternally(eventRow.modelData.link) }
                        }
                        Text {
                            id: timerLabel
                            objectName: "countdown"
                            Layout.alignment: eventRow.stacked ? Qt.AlignLeft : Qt.AlignRight
                            text: eventRow.modelData.completed ? "Completed" :
                                  Logic.countdown(eventRow.modelData.due, dashboard.store.nowMs)
                            color: dashboard.store.showPast ? "#a5aab2" : dashboard.timerColor(eventRow.modelData)
                            font.family: "monospace"
                            font.pixelSize: dashboard.textSize
                            font.weight: Font.DemiBold
                            horizontalAlignment: Text.AlignRight
                            textFormat: Text.PlainText
                        }
                        }
                    }

                    // A shared tooltip can interpret pasted event names as markup.
                    QQC2.ToolTip {
                        id: titleTip
                        visible: eventRow.hovered
                        delay: 750
                        text: "Edit event"
                        contentItem: Text {
                            text: eventRow.modelData.title
                            textFormat: Text.PlainText
                            font: titleTip.font
                            color: titleTip.palette.toolTipText
                            wrapMode: Text.Wrap
                        }
                        width: Math.min(360, implicitWidth)
                    }
                }
            }
        }
    }

    TagManager {
        id: manager
        objectName: "tagManager"
        store: dashboard.store
        transientParent: dashboard.Window.window
    }

    EventEditor {
        id: editor
        objectName: "eventEditor"
        store: dashboard.store
        transientParent: dashboard.Window.window
    }
}
