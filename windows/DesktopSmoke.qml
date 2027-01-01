import QtQuick
import "Logic.js" as Logic

// The same window as the normal executable, using an isolated temporary store.
DesktopWindow {
    id: root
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
            dashboard.eventEditor.openEvent(store.events[0])
            check(dashboard.eventEditor.visible, "Event editor not available")
            dashboard.eventEditor.close()
            dashboard.tagManager.openManager()
            check(dashboard.tagManager.visible, "Tag manager not available")
            dashboard.tagManager.close()
            store.refresh(due - 60 * Logic.minute, true)
            check(root.lastReminder.indexOf("Cross-platform test") !== -1, "Reminder not delivered to host")
            store.refresh(due, true)
            check(store.events[0].due > due, "Repeating event did not advance")
            var saved = store.readShared()
            store.initialize()
            check(store.events[0].id === id && store.readShared() === saved, "Reminder state not restored")
            check(store.deleteTag("Windows test"), "Tag deletion failed")
            check(store.events.length === 1 && store.events[0].tags.length === 0, "Tag deletion removed event")
            console.log("WINDOWS DESKTOP SMOKE TEST PASSED")
            return true
        } catch (error) {
            console.error("WINDOWS DESKTOP SMOKE TEST FAILED:", error)
            return false
        }
    }
}
