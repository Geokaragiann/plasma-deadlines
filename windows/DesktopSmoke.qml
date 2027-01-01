import QtQuick
import QtCore as Core
import "Logic.js" as Logic

// The same window as the normal executable, using an isolated temporary store.
DesktopWindow {
    id: root
    Component {
        id: migrationFactory
        PersistentStore {
            databaseName: "org.yorikas.deadlines.migration-test"
            submitReminders: function(batch) { return true }
        }
    }
    Core.Settings {
        id: legacyFixture
        location: root.host.storageLocation
    }
    function runSmokeTest() {
        var store = deadlineStore
        function check(ok, message) {
            if (!ok) throw new Error(message)
        }
        try {
            check(store.ready, "Persistent store failed to initialize")
            check(store.events.length === 0, "Smoke test data directory is not empty")
            check(store.addTag("Windows test"), "Couldn't create tag")
            var date = new Date(Date.now() + 2 * Logic.day * Logic.minute)
            date.setSeconds(0, 0)
            var due = date.getTime()
            check(store.saveEvent({id: "", title: "Cross-platform test", due: due,
                reminders: [60, 0], tags: ["Windows test"], link: "https://example.com",
                repeat: "daily"}), "Couldn't save event")
            var id = store.events[0].id
            check(store.setTagColor("WINDOWS TEST", "#ff8e8e"), "Couldn't set colour")
            store.initialize()
            check(store.ready && store.events.length === 1 && store.events[0].id === id,
                "Event not restored from file")
            check(store.colorForTag("windows test") === "#ff8e8e", "Colour not restored")
            check(store.events[0].link === "https://example.com", "Link not restored")
            store.searchText = "cross-platform"
            check(store.shownEvents.length === 1, "Event search failed")
            check(JSON.parse(store.exportData()).events.length === 1, "Export failed")
            check(store.readBackup(false) !== "", "Automatic backup missing")
            var backup = store.readBackup(false)
            var exported = store.exportData()
            check(store.importData(exported) === 0 && store.readBackup(false) === backup, "Identical import replaced backup")
            // Force an actual SQLite statement failure rather than relying
            // only on a fake write callback.
            store.backend.database(false).transaction(function(tx) {
                tx.executeSql("CREATE TRIGGER reject_save BEFORE INSERT ON storage BEGIN SELECT RAISE(ABORT, 'simulated disk failure'); END")
            })
            check(!store.addTag("Not saved") && store.tags.indexOf("Not saved") < 0, "Failed write falsely reported success")
            check(store.readState() === store.stateSnapshot, "Failed transaction changed stored data")
            store.backend.database(false).transaction(function(tx) {
                tx.executeSql("DROP TRIGGER reject_save")
            })
            var stale = store.readState()
            var rejected = false
            try { store.backend.write(stale, "stale snapshot", null) } catch (error) { rejected = true }
            check(rejected && store.readState() === stale, "Stale database write not rejected")

            dashboard.eventEditor.openEvent(store.events[0])
            check(dashboard.eventEditor.visible, "Event editor not available")
            dashboard.eventEditor.close()
            dashboard.tagManager.openManager()
            check(dashboard.tagManager.visible, "Tag manager not available")
            dashboard.tagManager.close()
            var submit = store.submitReminders
            store.submitReminders = function() { return false }
            store.refresh(due - 60 * Logic.minute, true)
            check(store.pending.length === 1, "Reminder not persisted before submission")
            store.initialize()
            check(store.pending.length === 1, "Pending reminder not restored")
            store.submitReminders = submit
            store.dispatchPending()
            check(store.pending.length === 0 && root.lastReminder.indexOf("Cross-platform test") !== -1, "Reminder not delivered to host")

            store.refresh(due, true)
            check(store.events[0].due > due, "Repeating event did not advance")
            var saved = store.readState()
            store.initialize()
            check(store.events[0].id === id && store.readState() === saved, "Reminder state not restored")
            check(store.deleteTag("Windows test"), "Tag deletion failed")
            check(store.events.length === 1 && store.events[0].tags.length === 0, "Tag deletion removed event")
            var restore = store.exportData()
            store.backend.put(false, {state: "corrupted JSON"}, store.readState())
            store.initialize()
            check(!store.ready, "Corrupted storage not detected")
            var refused = false
            try { store.importData(restore) } catch (error) { refused = true }
            check(refused && store.readState() === "corrupted JSON", "Recovery did not require confirmation")
            check(store.importData(restore, true) === 1 && store.ready && store.events[0].id === id,
                "Confirmed recovery failed")
            check(store.readBackup("pre151") !== "", "Migration backup missing")
            var preserved = false
            store.backend.database(true).readTransaction(function(tx) {
                var rows = tx.executeSql("SELECT value FROM storage WHERE key LIKE 'corrupt-%'").rows
                for (var i = 0; i < rows.length; i++)
                    if (rows.item(i).value === "corrupted JSON") preserved = true
            })
            check(preserved, "Corrupted payload was not preserved")
            // Upgrade from the actual v1.5.0 INI format without touching it.
            var oldEvent = Logic.prepareEvent({title: "Legacy exam", due: due + 10 * Logic.day * Logic.minute,
                reminders: [], tags: ["Custom"]}, null, Date.now())
            var oldEvents = JSON.stringify([oldEvent])
            var oldTags = JSON.stringify([{name: "Custom", color: "#123456"}])
            legacyFixture.setValue("eventsJson", oldEvents)
            legacyFixture.setValue("tagsJson", oldTags)
            legacyFixture.sync()
            var migrated = migrationFactory.createObject(root, {storageLocation: root.host.storageLocation})
            migrated.initialize()
            check(migrated.ready && migrated.events[0].id === oldEvent.id &&
                migrated.colorForTag("Custom") === "#123456" && migrated.tags.indexOf("University") < 0,
                "Legacy events or tags not migrated")
            check(migrated.removeEvent(oldEvent.id), "Delete after migration failed")
            migrated.initialize()
            check(migrated.events.length === 0 && legacyFixture.value("eventsJson", "") === oldEvents,
                "Migration resurrected deleted data or modified the legacy INI")
            migrated.destroy()

            console.log("WINDOWS DESKTOP SMOKE TEST PASSED")
            return true
        } catch (error) {
            console.error("WINDOWS DESKTOP SMOKE TEST FAILED:", error)
            return false
        }
    }
}
