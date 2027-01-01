import QtQuick
import QtQuick.Controls.Fusion as QQC2
import QtQuick.Layouts
import QtQuick.Window
import "Logic.js" as Logic

QQC2.ApplicationWindow {
    id: editor
    required property var store
    readonly property alias deletePrompt: confirmDelete
    property var original: null
    property string selectedColor: ""
    property string saveError: ""
    readonly property double due: {
        // Preserve the saved instant if the local wall clock repeats at the end of DST.
        if (original && dateField.text === Logic.dateText(original.due) &&
                timeField.text === Logic.timeText(original.due))
            return original.due
        return Logic.parseDue(dateField.text, timeField.text)
    }
    readonly property string problem: {
        if (!titleField.text.trim())
            return "Enter an event name."
        if (!isFinite(due))
            return "Enter a valid date (YYYY-MM-DD) and time (HH:MM)."
        if (due <= store.nowMs && (!original || original.due > store.nowMs))
            return "Choose a future deadline."
        if (linkField.text.trim() && !/^https?:\/\/[^\s]+$/i.test(linkField.text.trim()))
            return "Enter a valid link starting with https:// or http://."
        if (repeatField.currentIndex > 0 && endField.text.trim() &&
                (!isFinite(Logic.parseDue(endField.text.trim(), "12:00")) || endField.text.trim() < Logic.dateText(due)))
            return "Enter a valid repeat end date on or after the deadline."
        try {
            Logic.parseCustom(customField.text)
        } catch (error) {
            return error.message
        }
        return ""
    }
    readonly property string notice: {
        if (saveError) return saveError
        if (problem)
            return problem
        if (due <= store.nowMs)
            return "This deadline has passed. The event will stay in Past."
        var choices = offsets()
        var startOfMinute = Math.floor(store.nowMs / Logic.minute) * Logic.minute
        if (choices.length && due - choices[choices.length - 1] * Logic.minute < startOfMinute)
            return repeatField.currentIndex > 0 ? "Those reminders have already passed for this occurrence. Future reminders remain active." :
                   "Those reminders have already passed. Choose a shorter lead time or select “At the deadline”."
        return ""
    }

    width: 470
    height: 560
    minimumWidth: 390
    minimumHeight: 390
    visible: false
    title: original ? "Edit event" : "Add event"
    flags: Qt.Dialog
    modality: Qt.NonModal
    onClosing: confirmDelete.close()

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
    palette.mid: "#3d4249"
    color: "#17191c"

    function openEvent(event) {
        // The dashboard remains clickable while this non-modal window is open.
        // Keep the draft and any pending confirmation tied to one event.
        if (visible) {
            if (visibility === Window.Minimized)
                showNormal()
            raise()
            requestActivate()
            return
        }
        original = event
        saveError = ""
        tagField.text = event ? (event.tags || []).join(", ") : store.tagFilter
        titleField.text = event ? event.title : ""
        linkField.text = event ? (event.link || "") : ""
        repeatField.currentIndex = ["", "daily", "weekly", "monthly", "yearly"].indexOf(event ? (event.repeat || "") : "")
        endField.text = event ? (event.repeatUntil || "") : ""
        var tomorrow = new Date()
        tomorrow.setDate(tomorrow.getDate() + 1)
        dateField.text = event ? Logic.dateText(event.due) : Logic.dateText(tomorrow.getTime())
        timeField.text = event ? Logic.timeText(event.due) : ""
        selectedColor = event ? event.color : ""
        var offsets = event ? event.reminders : [1440, 60]
        weekCheck.checked = offsets.indexOf(10080) !== -1
        dayCheck.checked = offsets.indexOf(1440) !== -1
        hourCheck.checked = offsets.indexOf(60) !== -1
        quarterCheck.checked = offsets.indexOf(15) !== -1
        dueCheck.checked = offsets.indexOf(0) !== -1
        customField.text = offsets.filter(function(value) {
            return Logic.presets.indexOf(value) === -1
        }).map(Logic.offsetText).join(", ")
        scroll.contentItem.contentY = 0
        show()
        raise()
        requestActivate()
        titleField.forceActiveFocus()
    }

    function offsets() {
        var result = Logic.parseCustom(customField.text)
        if (weekCheck.checked) result.push(10080)
        if (dayCheck.checked) result.push(1440)
        if (hourCheck.checked) result.push(60)
        if (quarterCheck.checked) result.push(15)
        if (dueCheck.checked) result.push(0)
        return Logic.normalizeOffsets(result)
    }

    function save(action) {
        if (problem || (due <= Date.now() && (!original || action === "reopen")))
            return
        var existingId = original ? original.id : ""
        var complete = action === "complete" || (action !== "reopen" && !!original && original.completed)
        if (!store.saveEvent({id: existingId, title: titleField.text,
                         tags: Logic.tagsFrom(tagField.text, store.tags), repeat: ["", "daily", "weekly", "monthly", "yearly"][repeatField.currentIndex], link: linkField.text.trim(), repeatUntil: endField.text.trim(),
                         due: due, color: selectedColor, reminders: offsets(), completed: complete}, original, action)) {
            saveError = store.editError || "The event could not be saved."
            return
        }
        close()
    }

    ColumnLayout {
        objectName: "editorForm"
        anchors.fill: parent
        anchors.margins: 18
        spacing: 10

        QQC2.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            contentWidth: availableWidth
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

            ColumnLayout {
                width: scroll.availableWidth
                spacing: 9

                QQC2.Label { text: "Event name"; font.weight: Font.DemiBold }
                QQC2.TextField {
                    id: titleField
                    objectName: "titleField"
                    Layout.fillWidth: true
                    placeholderText: "e.g. Financial Econometrics exam"
                    maximumLength: 160
                    selectByMouse: true
                    Accessible.name: "Event name"
                }

                QQC2.Label { text: "Link (optional)"; font.weight: Font.DemiBold }
                QQC2.TextField { id: linkField; Layout.fillWidth: true; placeholderText: "https://example.com"; selectByMouse: true; Accessible.name: "Event link" }

                QQC2.Label { text: "Repeat"; font.weight: Font.DemiBold }
                QQC2.ComboBox { id: repeatField; Layout.fillWidth: true; model: ["Does not repeat", "Daily", "Weekly", "Monthly", "Yearly"] }

                QQC2.Label { text: "Repeat until (optional)"; visible: repeatField.currentIndex > 0 }
                QQC2.TextField {
                    id: endField
                    objectName: "repeatEndField"
                    visible: repeatField.currentIndex > 0
                    Layout.fillWidth: true
                    placeholderText: "YYYY-MM-DD"
                    maximumLength: 10
                }
                QQC2.Button {
                    objectName: "completeOccurrenceButton"
                    visible: !!editor.original && !editor.original.completed && repeatField.currentIndex > 0 && editor.original.due > editor.store.nowMs
                    enabled: !editor.problem
                    text: "Complete this occurrence"
                    onClicked: editor.save("occurrence")
                }

                QQC2.Label { text: "Tags"; font.weight: Font.DemiBold }
                QQC2.TextField {
                    id: tagField
                    objectName: "tagField"
                    Layout.fillWidth: true
                    placeholderText: "Separate with commas, e.g. University, Applications"
                    Accessible.name: "Tags separated by commas"
                    selectByMouse: true
                }
                Flow {
                    Layout.fillWidth: true
                    visible: editor.store.tags.length > 0
                    spacing: 5
                    Repeater {
                        model: editor.store.tags
                        delegate: QQC2.Button {
                            required property string modelData
                            property var selected: Logic.tagsFrom(tagField.text, editor.store.tags)
                            highlighted: selected.indexOf(modelData) >= 0
                            width: Math.min(implicitWidth, parent.width)
                            text: modelData
                            onClicked: {
                                var next = selected.slice()
                                var i = next.indexOf(modelData)
                                if (i < 0) next.push(modelData)
                                else next.splice(i, 1)
                                tagField.text = next.join(", ")
                            }
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        QQC2.Label { text: "Date"; font.weight: Font.DemiBold }
                        QQC2.TextField {
                            id: dateField
                            objectName: "dateField"
                            Layout.fillWidth: true
                            placeholderText: "YYYY-MM-DD"
                            maximumLength: 10
                            selectByMouse: true
                            Accessible.name: "Deadline date, year month day"
                        }
                    }
                    ColumnLayout {
                        Layout.preferredWidth: 115
                        QQC2.Label { text: "Time"; font.weight: Font.DemiBold }
                        QQC2.TextField {
                            id: timeField
                            objectName: "timeField"
                            Layout.fillWidth: true
                            placeholderText: "23:59"
                            maximumLength: 5
                            selectByMouse: true
                            Accessible.name: "Deadline time, optional"
                        }
                    }
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: "Local time · leave time blank for 23:59"
                    color: "#a5aab2"
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }

                Rectangle { Layout.fillWidth: true; height: 1; color: "#383c42" }
                QQC2.Label { text: "Remind me"; font.weight: Font.DemiBold }
                GridLayout {
                    columns: 2
                    columnSpacing: 12
                    rowSpacing: 0
                    Layout.fillWidth: true
                    QQC2.CheckBox { id: weekCheck; text: "7 days before" }
                    QQC2.CheckBox { id: dayCheck; text: "1 day before" }
                    QQC2.CheckBox { id: hourCheck; text: "1 hour before" }
                    QQC2.CheckBox { id: quarterCheck; text: "15 minutes before" }
                    QQC2.CheckBox { id: dueCheck; text: "At the deadline" }
                }
                QQC2.TextField {
                    id: customField
                    objectName: "customField"
                    Layout.fillWidth: true
                    placeholderText: "Custom: 30m, 2h, 3d"
                    selectByMouse: true
                    Accessible.name: "Additional reminders"
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    text: "Uncheck all options and leave custom blank to disable reminders."
                    color: "#a5aab2"
                    font.pixelSize: 11
                    wrapMode: Text.WordWrap
                }
            }
        }

        QQC2.Label {
            Layout.fillWidth: true
            text: editor.notice
            visible: !!text
            color: "#ff9b9b"
            font.pixelSize: 12
            wrapMode: Text.WordWrap
        }

        RowLayout {
            Layout.fillWidth: true
            QQC2.Button {
                objectName: "deleteButton"
                text: "Delete"
                visible: !!editor.original
                onClicked: {
                    confirmDelete.targetId = editor.original.id
                    confirmDelete.open()
                }
            }
            QQC2.Button {
                objectName: "completeButton"
                text: repeatField.currentIndex > 0 ? "Stop series" : "Complete"
                visible: !!editor.original && !editor.original.completed && editor.original.due > editor.store.nowMs
                enabled: !editor.problem
                onClicked: editor.save("complete")
            }
            QQC2.Button {
                objectName: "reopenButton"
                text: "Reopen"
                visible: !!editor.original && editor.original.completed
                enabled: !editor.problem && editor.due > editor.store.nowMs
                onClicked: editor.save("reopen")
            }
            Item { Layout.fillWidth: true }
            QQC2.Button { text: "Cancel"; onClicked: editor.close() }
            QQC2.Button {
                objectName: "saveButton"
                text: "Save"
                enabled: !editor.problem
                highlighted: true
                onClicked: editor.save("save")
            }
        }
    }

    QQC2.Dialog {
        id: confirmDelete
        property string targetId
        title: "Delete event?"
        parent: editor.contentItem
        anchors.centerIn: parent
        modal: true
        standardButtons: QQC2.Dialog.Yes | QQC2.Dialog.No
        QQC2.Label { text: "This removes the event and its reminders." }
        onAccepted: {
            if (!editor.original || targetId !== editor.original.id)
                return
            if (editor.store.removeEvent(targetId, editor.original))
                editor.close()
            else editor.saveError = editor.store.editError || "The event could not be deleted."
        }
    }
}
