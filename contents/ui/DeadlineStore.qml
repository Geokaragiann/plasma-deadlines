import QtQuick
import "Logic.js" as Logic

Item {
    id: store

    property var events: []
    property var tagColors: ({University: "#9dc5ff", Internships: "#9bd5ae", Exams: "#ff8e8e", Projects: "#cfb0fc"})
    signal persistTagColors(string serialized)
    function setTagColor(tag, color) {
        var next = Object.assign({}, tagColors)
        next[tag] = color
        tagColors = next
        persistTagColors(JSON.stringify(next))
    }
    function colorForTag(tag) { return tagColors[tag] || "#e4e6ea" }
    property var shownEvents: []
    property double nowMs: Date.now()
    readonly property var tags: Logic.tagList(events)
    property string tagFilter: ""
    property string searchText: ""
    onSearchTextChanged: refreshVisible(true)
    onTagFilterChanged: refreshVisible(true)
    property bool showPast: false
    property bool ready: false
    property string loadError: ""
    property var readShared: null
    property string snapshot: ""
    signal persist(string serialized)
    signal reminder(string title, string message)

    function load(serialized) {
        try {
            events = Logic.decode(serialized)
            snapshot = serialized
            loadError = ""
            ready = true
            refresh(Date.now(), true)
        } catch (error) {
            loadError = "Stored events could not be read. They have been left unchanged."
            ready = false
        }
    }

    function pullChanges() {
        if (!readShared || !ready)
            return
        var latest = readShared()
        if (latest !== snapshot)
            load(latest === "" ? null : latest)
    }

    function refreshVisible(force) {
        if (tagFilter && tags.indexOf(tagFilter) < 0) {
            tagFilter = ""
            return
        }
        var list = Logic.visibleEvents(events, nowMs, showPast, tagFilter, searchText)
        if (force || list.length !== shownEvents.length ||
                list.some(function(e, i) { return e !== shownEvents[i] }))
            shownEvents = list
    }

    function refresh(at, force) {
        if (!ready)
            return
        nowMs = at
        var result = Logic.collectReminders(events, at)
        if (result.changed) {
            events = result.events
            // Save before emitting to prevent duplicate alerts after a reload.
            persist(JSON.stringify(events))
        }
        refreshVisible(force || result.changed)
        for (var i = 0; i < result.alerts.length; i++) {
            var alert = result.alerts[i]
            var body = at >= alert.due ? "Due now." : Logic.countdown(alert.due, at) + " remaining."
            reminder("Deadline · " + alert.title, body)
        }
    }

    function saveEvents(next) {
        if (!ready)
            return
        events = next
        persist(JSON.stringify(events))
        refresh(Date.now(), true)
    }

    function saveEvent(draft) {
        pullChanges()
        if (!ready)
            return false
        var old = events.find(function(e) { return e.id === draft.id })
        if (draft.id && !old)
            return false
        var now = Date.now()
        var entry = Logic.prepareEvent(draft, old, now)
        saveEvents(old ? events.map(function(e) { return e.id === old.id ? entry : e })
                       : events.concat([entry]))
        // Adding from Past, rescheduling or reopening should reveal the saved event.
        if (tagFilter && entry.tags.indexOf(tagFilter) < 0)
            tagFilter = ""
        if (showPast && Logic.active(entry, now))
            showPast = false
        return true
    }

    function removeEvent(id) {
        pullChanges()
        saveEvents(events.filter(function(e) { return e.id !== id }))
    }

    onShowPastChanged: refreshVisible(true)

    Timer {
        interval: 1000
        repeat: true
        running: store.ready
        onTriggered: {
            store.pullChanges()
            var now = Date.now()
            if (Math.floor(now / Logic.minute) !== Math.floor(store.nowMs / Logic.minute))
                store.refresh(now, false)
        }
    }
}
