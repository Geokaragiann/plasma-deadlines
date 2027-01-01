import QtQuick
import "Logic.js" as Logic

Item {
    id: store

    property var events: []
    property var catalog: Logic.ensureTags([], Logic.defaultTags)
    property var pending: []
    property var readState: null
    property var writeState: null
    property var recoverState: null
    property var readBackup: null
    property var submitReminders: null
    property var stateSnapshot: null
    property string submittedBatch: ""
    property string editError: ""
    property string storageError: ""
    property var shownEvents: []
    property double nowMs: Date.now()
    readonly property var tags: catalog.map(function(t) { return t.name }).sort(function(a,b) { return a.localeCompare(b) })
    property string tagFilter: ""
    property string searchText: ""
    property bool showPast: false
    property bool ready: false
    property string loadError: ""

    onSearchTextChanged: refreshVisible(true)
    onTagFilterChanged: refreshVisible(true)
    onShowPastChanged: refreshVisible(true)

    function setState(data, raw) {
        events = data.events
        catalog = data.tags
        pending = data.pending
        stateSnapshot = raw
        loadError = ""
        storageError = ""
        ready = true
    }

    function loadState(raw) {
        stateSnapshot = raw
        try {
            setState(Logic.decodeState(raw), raw)
            refresh(Date.now(), true)
        } catch (error) {
            loadError = "Stored deadlines could not be read. They have been left unchanged. Use Tags / backups to recover."
            ready = false
        }
    }

    function pullChanges() {
        if (!readState || !ready) return ready
        try {
            var latest = readState()
            if (latest !== stateSnapshot) loadState(latest)
            return ready
        } catch (error) {
            storageError = "Could not read saved deadlines. Try again."
            editError = storageError
            return false
        }
    }

    function commit(nextEvents, nextCatalog, nextPending, backup) {
        if (!ready) return false
        var raw = Logic.encodeState(nextEvents, nextCatalog, nextPending)
        if (raw === stateSnapshot) return true
        try {
            if (!writeState) throw new Error("Storage unavailable")
            writeState(raw, stateSnapshot, backup ? Logic.encodeState(events, catalog, pending) : null)
        } catch (error) {
            storageError = "Could not save deadlines. Your changes were not confirmed. " + error.message
            editError = storageError
            return false
        }
        setState({events: nextEvents, tags: nextCatalog, pending: nextPending}, raw)
        refreshVisible(true)
        return true
    }

    function colorForTag(tag) {
        var i = Logic.tagIndex(catalog, tag)
        return i >= 0 ? catalog[i].color : "#e4e6ea"
    }

    function addTag(name) {
        editError = ""
        if (!pullChanges()) return false
        var names = Logic.tagsFrom(name)
        if (names.length !== 1 || name.indexOf(",") >= 0 || Logic.tagIndex(catalog, names[0]) >= 0)
            return false
        return commit(events, Logic.ensureTags(catalog, names), pending, true)
    }

    function setTagColor(tag, color) {
        editError = ""
        if (!pullChanges() || !/^#[0-9a-f]{6}$/i.test(color)) return false
        var i = Logic.tagIndex(catalog, tag)
        if (i < 0) return false
        var next = catalog.slice()
        if (next[i].color === color) return true
        next[i] = {name: next[i].name, color: color}
        return commit(events, next, pending, true)
    }

    function deleteTag(tag) {
        editError = ""
        if (!pullChanges()) return false
        var key = tag.toLowerCase()
        if (Logic.tagIndex(catalog, tag) < 0) return false
        var next = events.map(function(e) {
            return Object.assign({}, e, {tags: e.tags.filter(function(t) { return t.toLowerCase() !== key })})
        })
        return commit(next, catalog.filter(function(t) { return t.name.toLowerCase() !== key }), pending, true)
    }

    function exportData() {
        if (!pullChanges()) return ""
        return JSON.stringify({events: events, tags: catalog}, null, 2)
    }

    function parseImport(raw) {
        var data = JSON.parse(raw)
        var incoming = Logic.decode(JSON.stringify(Array.isArray(data) ? data : data.events))
        var importedTags = Array.isArray(data.tags) ? Logic.decodeCatalog(JSON.stringify(data.tags), incoming) :
                            Logic.ensureTags([], Logic.tagList(incoming))
        return {events: incoming, tags: importedTags}
    }

    function importData(raw, confirmedRecovery) {
        var imported = parseImport(raw)
        if (!ready) {
            if (!confirmedRecovery || !recoverState) throw new Error("Confirm recovery first.")
            var restored = Logic.encodeState(imported.events, imported.tags, [])
            recoverState(restored)
            loadState(restored)
            return imported.events.length
        }
        if (!pullChanges()) throw new Error("Stored data is unavailable.")
        var next = events.slice()
        var added = 0
        imported.events.forEach(function(e) {
            if (!next.some(function(existing) { return existing.id === e.id })) {
                next.push(e)
                added++
            }
        })
        var tagsNext = catalog.slice()
        imported.tags.forEach(function(t) {
            if (Logic.tagIndex(tagsNext, t.name) < 0) tagsNext.push(t)
        })
        // A no-op import must not replace the previous recovery point.
        if (!added && tagsNext.length === catalog.length) return 0
        if (!commit(next, tagsNext, pending, true)) throw new Error(editError)
        refresh(Date.now(), true)
        return added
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

    function dispatchPending() {
        if (!ready || !pending.length || !submitReminders) return
        var batch = JSON.stringify(pending)
        // If acknowledgement cannot be persisted, do not repeatedly submit
        // the same alerts in this session. A restart may retry them.
        if (submittedBatch !== batch) {
            try {
                if (!submitReminders(pending)) return
                submittedBatch = batch
            } catch (error) {
                console.warn("Reminder submission failed:", error.message)
                return
            }
        }
        if (commit(events, catalog, [], false)) submittedBatch = ""
    }

    function refresh(at, force) {
        if (!ready) return
        nowMs = at
        dispatchPending()
        var result = Logic.collectReminders(events, at)
        if (result.changed) {
            var queue = pending.concat(result.alerts.map(function(alert) {
                return {title: "Deadline · " + alert.title,
                    message: at >= alert.due ? "Due now." : Logic.countdown(alert.due, at) + " remaining."}
            }))
            // Persist the reminder outbox with the advanced cursors, before
            // submitting anything. Never lose pending alerts on a crash.
            if (commit(result.events, catalog, queue, false)) dispatchPending()
        }
        refreshVisible(force || result.changed)
    }

    function saveEvent(draft, original, action) {
        editError = ""
        if (!pullChanges()) return false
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
        var next = old ? events.map(function(e) { return e.id === old.id ? entry : e }) : events.concat([entry])
        if (!commit(next, nextCatalog, pending, true)) return false
        refresh(now, true)
        if (tagFilter && entry.tags.indexOf(tagFilter) < 0) tagFilter = ""
        searchText = ""
        var savedEntry = events.find(function(e) { return e.id === entry.id })
        if (savedEntry && Logic.active(savedEntry, now)) showPast = false
        else if (action !== "complete" && action !== "occurrence") showPast = true
        return true
    }

    function removeEvent(id, original) {
        editError = ""
        if (!pullChanges()) return false
        var old = events.find(function(e) { return e.id === id })
        if (!old || (original && Logic.editFingerprint(original) !== Logic.editFingerprint(old))) {
            editError = "This event changed elsewhere. Close and reopen it before deleting."
            return false
        }
        return commit(events.filter(function(e) { return e.id !== id }), catalog, pending, true)
    }

    Timer {
        interval: 1000
        repeat: true
        running: store.ready
        onTriggered: {
            if (!store.pullChanges()) return
            var now = Date.now()
            if (Math.floor(now / Logic.minute) !== Math.floor(store.nowMs / Logic.minute) || store.storageError)
                store.refresh(now, false)
            else store.dispatchPending()
        }
    }
}
