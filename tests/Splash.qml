import QtQuick
import QtQuick.Window
import org.kde.notification
import "Logic.js" as Logic

Rectangle {
    id: harness
    width: 800
    height: 600
    color: "#222222"
    property int stage: 0
    property int persists: 0
    property int alerts: 0
    property string saved: Logic.encodeState([], Logic.ensureTags([], Logic.defaultTags), [])
    property bool failWrite: false
    property bool failSubmit: false
    property var backup: null
    property int phase: 0

    function check(condition, message) {
        if (!condition)
            throw new Error("FAIL: " + message)
        console.log("PASS:", message)
    }

    function named(item, name) {
        if (item.objectName === name)
            return item
        var children = item.children || []
        for (var i = 0; i < children.length; i++) {
            var result = named(children[i], name)
            if (result)
                return result
        }
        return null
    }

    DeadlineStore {
        id: eventStore
        readState: function() { return harness.saved }
        writeState: function(raw, expected, backupState) {
            if (harness.failWrite || expected !== harness.saved) throw new Error("Simulated storage failure")
            if (backupState !== null) harness.backup = backupState
            harness.persists++
            harness.saved = raw
        }
        submitReminders: function(batch) {
            if (harness.failSubmit) return false
            harness.alerts += batch.length
            return true
        }
    }

    Dashboard {
        id: dashboard
        x: 20; y: 20
        width: 420; height: 310
        store: eventStore
        onSizeRequested: pixels => { textSize = pixels }
    }

    readonly property var testEditor: dashboard.eventEditor

    Component {
        id: factory
        Notification {
            eventId: "notification"
            componentName: "plasma_workspace"
            flags: Notification.DefaultEvent
            autoDelete: true
        }
    }

    Component.onCompleted: {
        eventStore.loadState(saved)
        check(eventStore.ready && eventStore.events.length === 0, "empty store loads")
        check(factory.status === Component.Ready, "native notification QML component compiles")
    }

    Timer {
        interval: 450
        running: true
        repeat: true
        onTriggered: {
            try {
                var now = Date.now()
                if (phase === 0) {
                    named(dashboard, "addButton").clicked()
                    check(testEditor.visible, "dashboard plus button opens its editor")
                    var title = named(testEditor.contentItem, "titleField")
                    var date = named(testEditor.contentItem, "dateField")
                    var time = named(testEditor.contentItem, "timeField")
                    check(!!title && !!date && !!time, "editor fields created")
                    title.text = "Econometrics exam"
                    named(testEditor.contentItem,"tagField").text = "University, Applications, university"
                    date.text = "2027-02-31"
                    check(!!testEditor.problem, "invalid calendar date rejected")
                    date.text = Logic.dateText(now + 2 * Logic.day * Logic.minute)
                    time.text = "14:30"
                    check(!testEditor.problem, "valid editor form")
                    var extra = named(testEditor.contentItem, "customField")
                    extra.text = "2x"
                    check(!!testEditor.problem && !named(testEditor.contentItem,"saveButton").enabled,
                          "invalid reminders prevent saving")
                    extra.text = ""
                    var near = now + 20 * Logic.minute
                    date.text = Logic.dateText(near)
                    time.text = Logic.timeText(near)
                    check(!testEditor.problem && testEditor.notice.indexOf("already passed") >= 0,
                          "warn if every selected alert is in the past")
                    date.text = Logic.dateText(now + 2 * Logic.day * Logic.minute)
                    time.text = "14:30"
                } else if (phase === 1) {
                    check(testEditor.visible, "editor opens as a window")
                    named(testEditor.contentItem, "editorForm").grabToImage(function(result) {
                        console.log("Editor screenshot:", result.saveToFile(Qt.resolvedUrl("editor.png").toString().replace("file://","")))
                    })
                } else if (phase === 2) {
                    named(testEditor.contentItem, "saveButton").clicked()
                    check(eventStore.events.length === 1 && eventStore.shownEvents.length === 1 && persists > 0, "event saved and displayed")
                    check(eventStore.events[0].reminders.length === 2, "default reminders saved")
                    var id = eventStore.events[0].id
                    testEditor.openEvent(eventStore.events[0])
                    named(testEditor.contentItem, "titleField").text = "Financial Econometrics"
                    named(testEditor.contentItem, "customField").text = "30m, 2h"
                    named(testEditor.contentItem, "saveButton").clicked()
                    check(eventStore.events[0].id === id && eventStore.events[0].title === "Financial Econometrics", "edit preserves event identity")
                    check(eventStore.events[0].reminders.indexOf(30) !== -1, "custom reminders saved")
                    eventStore.saveEvent({id:"",title:"Research submission",due:now + 5*Logic.day*Logic.minute,color:"#edc584",reminders:[]})
                    eventStore.saveEvent({id:"",title:"Masters application",due:now + 23*Logic.day*Logic.minute,color:"",reminders:[]})
                    check(eventStore.shownEvents.length === 3, "multiple events displayed")
                    check(eventStore.tags.indexOf("Applications") >= 0 && eventStore.tags.indexOf("Projects") >= 0, "two distinct reusable tags")
                    named(dashboard,"tagFilter").activated(eventStore.tags.indexOf("Applications") + 1)
                    check(eventStore.shownEvents.length === 1 && eventStore.tagFilter === "Applications", "tag filter")
                    named(dashboard,"tagFilter").activated(0)
                    eventStore.loadState(saved)
                    check(eventStore.events[0].tags.length === 2 && eventStore.shownEvents.length === 3, "tags persist")
                } else if (phase === 3) {
                    dashboard.grabToImage(function(result) {
                        console.log("Desktop screenshot:", result.saveToFile(Qt.resolvedUrl("desktop.png").toString().replace("file://","")))
                    })
                } else if (phase === 4) {
                    named(dashboard,"sizeButton").clicked()
                    check(dashboard.sizing && dashboard.textSize === 16, "font size opens at 16 px")
                    named(dashboard,"smaller").clicked()
                    check(dashboard.textSize === 15, "smaller updates the text size")
                    for (var k = 0; k < 9; k++) named(dashboard,"larger").clicked()
                    check(!named(dashboard,"larger").enabled, "maximum size enforced")
                    dashboard.width = 250
                    dashboard.height = 180
                } else if (phase === 5) {
                    check(named(dashboard,"eventList").width > 0, "resized list has positive width")
                    var firstRow = named(dashboard,"eventList").itemAtIndex(0)
                    check(firstRow.stacked && named(firstRow,"countdown").font.pixelSize === 24, "large countdown stacks on a narrow widget")
                    named(dashboard,"sizeDone").clicked()
                    check(!dashboard.sizing, "done restores the header")
                    dashboard.textSize = 16
                    dashboard.width = 420
                    dashboard.height = 310
                    var id2 = eventStore.events[0].id
                    var row = named(dashboard, "eventList").itemAtIndex(0)
                    check(row && row.modelData.id === id2, "nearest event shown first")
                    row.clicked()
                    check(testEditor.original.id === id2, "clicking a row edits that event")
                    var pendingName = "Διαχείριση & Finance <exam>"
                    named(testEditor.contentItem,"titleField").text = pendingName
                    testEditor.openEvent(eventStore.events[1])
                    check(testEditor.original.id === id2 &&
                          named(testEditor.contentItem,"titleField").text === pendingName,
                          "a second click cannot discard an unsaved draft")
                    named(testEditor.contentItem, "completeButton").clicked()
                    check(eventStore.events[0].title === pendingName, "complete retains changes")
                    check(eventStore.shownEvents.length === 2, "completed event hidden")
                    named(dashboard, "pastButton").clicked()
                    check(eventStore.shownEvents.length === 1 && eventStore.shownEvents[0].completed, "past list exposes completed event")
                    testEditor.openEvent(eventStore.shownEvents[0])
                    named(testEditor.contentItem, "reopenButton").clicked()
                    check(!eventStore.showPast, "reopening returns to the upcoming list")
                    check(eventStore.shownEvents.length === 3, "reopened event restored")
                    testEditor.openEvent(eventStore.events[0])
                    named(testEditor.contentItem,"deleteButton").clicked()
                    check(testEditor.deletePrompt.visible, "delete opens a confirmation")
                    testEditor.deletePrompt.reject()
                    check(eventStore.events.length === 3 && testEditor.visible, "cancelling preserves the event")
                    named(testEditor.contentItem,"deleteButton").clicked()
                    testEditor.openEvent(eventStore.events[1])
                    testEditor.deletePrompt.accept()
                    check(eventStore.events.length === 2 && !eventStore.events.some(function(e){return e.id === id2}),
                          "confirmation deletes only the intended event")
                    eventStore.loadState(saved)
                    check(eventStore.events.length === 2, "serialized events reload")
                    eventStore.showPast = true
                    eventStore.saveEvent({id:"",title:"Short test",due:now + Logic.minute,color:"",reminders:[0]})
                    check(!eventStore.showPast && eventStore.shownEvents.length === 3, "new event from Past is immediately visible")
                    var shortEvent = eventStore.events[eventStore.events.length-1]
                    eventStore.refresh(shortEvent.due,true)
                    check(alerts === 1, "deadline reminder emitted")
                    check(eventStore.shownEvents.length === 2, "expired event hidden")
                    eventStore.refresh(shortEvent.due,true)
                    check(alerts === 1, "duplicate reminder suppressed")
                    eventStore.loadState(saved)
                    eventStore.refresh(shortEvent.due,true)
                    check(alerts === 1, "reminder deduplication survives reload")
                    var lastSaved = saved
                    eventStore.loadState("broken data")
                    check(!eventStore.ready && !!eventStore.loadError, "malformed data leaves the editor locked")
                    eventStore.removeEvent(id2)
                    check(saved === lastSaved, "unreadable event data cannot be overwritten")
                    eventStore.loadState(lastSaved)
                    check(eventStore.ready, "a valid reload recovers")
                    check(Logic.countdown(Logic.parseDue("2027-03-29","00:00"),
                                         Logic.parseDue("2027-03-28","00:00")) === "0d 23h 00m", "Athens DST in the actual Qt JavaScript engine")
                    check(isNaN(Logic.parseDue("2027-03-28","03:30")), "reject nonexistent local time")
                    eventStore.searchText = "does not exist"
                    check(eventStore.shownEvents.length === 0, "search filters")
                    eventStore.saveEvent({id:"",title:"New event",due:now + 5*Logic.day*Logic.minute,reminders:[],tags:["CaseTag","Projects"]})
                    check(eventStore.searchText === "" && eventStore.shownEvents.some(function(e){return e.title === "New event"}), "save clears search")
                    check(eventStore.colorForTag("casetag") === eventStore.colorForTag("CaseTag"), "case insensitive colours")

                    check(eventStore.addTag("Unused test"), "create unused tag")
                    check(eventStore.deleteTag("University"), "delete default tag")
                    eventStore.loadState(saved)
                    check(eventStore.tags.indexOf("University") < 0 && eventStore.tags.indexOf("Unused test") >= 0, "tag registry persists deletion and unused tag")
                    var old = eventStore.events.find(function(e){return e.title === "New event"})
                    var draft = Object.assign({}, old, {title:"First edit"})
                    check(eventStore.saveEvent(draft,old), "first edit saves")
                    check(!eventStore.saveEvent(Object.assign({},old,{title:"Stale edit"}),old), "stale edit rejected")
                    check(!eventStore.removeEvent(old.id,old), "stale deletion rejected")
                    var exported = eventStore.exportData(), count = eventStore.events.length
                    var originalBackup = backup, originalPersists = persists
                    check(eventStore.importData(exported) === 0 && eventStore.events.length === count, "import preserves existing events")
                    check(backup === originalBackup && persists === originalPersists, "identical import does not overwrite backup")
                    failWrite = true
                    check(!eventStore.saveEvent({id:"",title:"Failed write",due:now + 5*Logic.day*Logic.minute,reminders:[],tags:["Unsaved tag"]}), "failed writes reported")
                    check(eventStore.events.length === count && eventStore.tags.indexOf("Unsaved tag") < 0, "failed writes do not mutate events or tags")
                    failWrite = false
                    var reminderDue = now + 3*Logic.minute
                    check(eventStore.saveEvent({id:"",title:"Pending reminder",due:reminderDue,reminders:[0],tags:[]}), "create reminder test")
                    failSubmit = true
                    eventStore.refresh(reminderDue,true)
                    check(eventStore.pending.length === 1 && alerts === 1, "failed submission remains pending")
                    eventStore.loadState(saved)
                    check(eventStore.pending.length === 1, "pending reminder survives reload")
                    failSubmit = false
                    eventStore.dispatchPending()
                    check(eventStore.pending.length === 0 && alerts === 2, "pending reminder retried and acknowledged")
                    eventStore.loadState(saved)
                    check(alerts === 2, "acknowledged reminder not retried")

                    var bad = false
                    try { eventStore.importData("broken") } catch(error) { bad = true }
                    check(bad && eventStore.events.length === count + 1, "invalid import rejected")
                    named(dashboard,"manageTagsButton").clicked()
                    check(dashboard.tagManager.visible, "tag manager opens")
                    dashboard.tagManager.close()
                    console.log("ALL QML TESTS PASSED")
                    stop()
                }
                phase++
            } catch (error) {
                console.error("HARNESS FAILED:",error)
                stop()
            }
        }
    }
}
