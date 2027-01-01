import QtQuick
import QtQuick.LocalStorage

QtObject {
    // Separate SQLite databases: deleting/corrupting the events database does
    // not delete the backups. Qt places these in the engine's OfflineStorage.
    required property string databaseName
    property var eventsDb: null
    property var backupsDb: null

    function database(backup) {
        var db = backup ? backupsDb : eventsDb
        if (!db) {
            db = LocalStorage.openDatabaseSync(databaseName + (backup ? ".backups" : ".events"),
                                               "1.0", "Deadlines local storage", 0)
            db.transaction(function(tx) {
                tx.executeSql("CREATE TABLE IF NOT EXISTS storage (key TEXT PRIMARY KEY, value TEXT NOT NULL)")
            })
            if (backup) backupsDb = db
            else eventsDb = db
        }
        return db
    }

    function get(backup, key) {
        var value = null
        database(backup).readTransaction(function(tx) {
            var rows = tx.executeSql("SELECT value FROM storage WHERE key = ?", [key]).rows
            if (rows.length) value = rows.item(0).value
        })
        return value
    }

    function put(backup, entries, expected) {
        database(backup).transaction(function(tx) {
            if (expected !== undefined) {
                var rows = tx.executeSql("SELECT value FROM storage WHERE key = 'state'").rows
                if ((rows.length ? rows.item(0).value : null) !== expected)
                    throw new Error("Data changed in another instance. Please try again.")
            }
            Object.keys(entries).forEach(function(key) {
                tx.executeSql("INSERT OR REPLACE INTO storage (key, value) VALUES (?, ?)", [key, entries[key]])
            })
        })
        // Verify the committed values too: do not rely on an in-memory cache
        // or on the success of individual statements before COMMIT.
        Object.keys(entries).forEach(function(key) {
            if (get(backup, key) !== entries[key])
                throw new Error("Storage commit could not be verified.")
        })
    }

    function write(state, expected, backupState) {
        if (backupState !== null) {
            var previous = get(true, "previous")
            if (previous !== backupState) {
                var entries = {previous: backupState}
                if (previous !== null) entries.older = previous
                put(true, entries)
            }
        }
        put(false, {state: state}, expected)
    }

    function preserveCorrupt(raw) {
        // Never overwrite an earlier recovery record.
        var entries = {}
        entries["corrupt-" + Date.now() + "-" + Math.random().toString(36).slice(2)] = raw
        put(true, entries)
    }
}
