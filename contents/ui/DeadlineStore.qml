import QtQuick
import "Logic.js" as Logic

Item {
    id: store

    property var events: []
    property var catalog: Logic.ensureTags([], Logic.defaultTags)
    property var readCatalog: null
    property var readBackup: null
    property string catalogSnapshot: ""
    property string editError: ""
    signal persistCatalog(string serialized)
    signal backupRequested()
    function loadCatalog(raw, legacy) {
        try {
            catalog = Logic.decodeCatalog(raw, events, legacy)
            catalogSnapshot = raw
            return true
        } catch (error) {
            loadError = "Stored tags could not be read. They have been left unchanged."
            ready = false
            return false
        }
    }
    function saveCatalog(next) {
        catalog = next
        catalogSnapshot = JSON.stringify(next)
        persistCatalog(catalogSnapshot)
    }
    function colorForTag(tag) {
        var i = Logic.tagIndex(catalog, tag)
        return i >= 0 ? catalog[i].color : "#e4e6ea"
    }
    function addTag(name) {
        pullChanges()
        if (!ready) return false
        var names = Logic.tagsFrom(name)
        if (names.length !== 1 || name.indexOf(",") >= 0) return false
        if (Logic.tagIndex(catalog, names[0]) >= 0) return false
        backupRequested()
        saveCatalog(Logic.ensureTags(catalog, names))
        return true
    }
    function setTagColor(tag, color) {
        pullChanges()
        if (!ready || !/^#[0-9a-f]{6}$/i.test(color)) return false
        var i = Logic.tagIndex(catalog, tag)
        if (i < 0) return false
        var next = catalog.slice()
        next[i] = {name: next[i].name, color: color}
        backupRequested()
        saveCatalog(next)
        return true
    }
    function deleteTag(tag) {
        pullChanges()
        if (!ready) return false
        backupRequested()
        var key = tag.toLowerCase()
        // Remove assignments first so a removed tag is never recreated on reload.
        saveEvents(events.map(function(e) {
            return Object.assign({}, e, {tags: e.tags.filter(function(t) { return t.toLowerCase() !== key })})
        }))
        saveCatalog(catalog.filter(function(t) { return t.name.toLowerCase() !== key }))
        refreshVisible(true)
        return true
    }
    function exportData() {
        pullChanges()
        if (!ready) return ""
        return JSON.stringify({events: events, tags: catalog}, null, 2)
    }
    function importData(raw) {
        pullChanges()
        if (!ready) throw new Error("Stored data is unavailable.")
        var data = JSON.parse(raw)
        var incoming = Logic.decode(JSON.stringify(Array.isArray(data) ? data : data.events))
        var importedTags = Array.isArray(data.tags) ? Logic.decodeCatalog(JSON.stringify(data.tags), incoming) :
                            Logic.ensureTags([], Logic.tagList(incoming))
        var next = events.slice()
        var added = 0
        incoming.forEach(function(e) {
            if (!next.some(function(existing) { return existing.id === e.id })) {
                next.push(e)
                added++
            }
        })
        var tagsNext = catalog.slice()
        importedTags.forEach(function(t) {
            if (Logic.tagIndex(tagsNext, t.name) < 0) tagsNext.push(t)
        })
        backupRequested()
        saveCatalog(tagsNext)
        saveEvents(next)
        return added
    }
    property var shownEvents: []
    property double nowMs: Date.now()
    readonly property var tags: catalog.map(function(t) { return t.name }).sort(function(a,b) { return a.localeCompare(b) })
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
            catalog = Logic.ensureTags(catalog, Logic.tagList(events))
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
        if (readCatalog && ready) {
            var raw = readCatalog()
            if (raw !== catalogSnapshot && loadCatalog(raw)) refreshVisible(true)
        }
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

    function saveEvent(draft, original, action) {
        editError = ""
        pullChanges()
        if (!ready)
            return false
        var old = events.find(function(e) { return e.id === draft.id })
        if (draft.id && (!old || (original && Logic.editFingerprint(original) !== Logic.editFingerprint(old)))) {
            editError = "This event changed elsewhere. Close and reopen it before editing again."
            return false
        }
        var now = Date.now()
        var entry = Logic.prepareEvent(draft, old, now)
        if (action === "occurrence") entry = Logic.completeOccurrence(entry, now)
        var nextCatalog = Logic.ensureTags(catalog, entry.tags)
        entry.tags = Logic.tagsFrom(entry.tags.join(","), nextCatalog.map(function(t) { return t.name }))
        backupRequested()
        if (nextCatalog.length !== catalog.length) saveCatalog(nextCatalog)
        saveEvents(old ? events.map(function(e) { return e.id === old.id ? entry : e })
                       : events.concat([entry]))
        // Adding from Past, rescheduling or reopening should reveal the saved event.
        if (tagFilter && entry.tags.indexOf(tagFilter) < 0)
            tagFilter = ""
        searchText = ""
        var savedEntry = events.find(function(e) { return e.id === entry.id })
        if (savedEntry && Logic.active(savedEntry, now)) showPast = false
        else if (action !== "complete" && action !== "occurrence") showPast = true
        return true
    }

    function removeEvent(id, original) {
        pullChanges()
        if (!ready) return false
        var old = events.find(function(e) { return e.id === id })
        if (!old || (original && Logic.editFingerprint(original) !== Logic.editFingerprint(old))) {
            editError = "This event changed elsewhere. Close and reopen it before deleting."
            return false
        }
        backupRequested()
        saveEvents(events.filter(function(e) { return e.id !== id }))
        return true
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
