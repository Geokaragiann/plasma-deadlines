import QtQuick

// Exercise the real standalone window and persistent store in the installed
// Linux Qt runtime, without requiring the Windows-specific C++ host.
Rectangle {
    id: harness
    width: 800
    height: 600
    QtObject {
        id: fakeHost
        property url storageLocation: Qt.resolvedUrl("events-test.ini")
        property url preferencesLocation: Qt.resolvedUrl("preferences-test.ini")
        property bool trayAvailable: false
        property bool startupSupported: false
        property bool startupEnabled: false
        property bool quitting: false
        function notifyBatch(batch) { return true }
        function openDataFolder() {}
        function setStartupEnabled(checked) { return false }
        function quit() { quitting = true; testWindow.hide() }
    }
    DesktopSmoke {
        id: testWindow
        host: fakeHost
    }
    Timer {
        interval: 300
        running: true
        onTriggered: {
            testWindow.show()
            if (!testWindow.runSmokeTest()) console.error("HARNESS FAILED: Desktop smoke test")
            testWindow.hide()
        }
    }
}
