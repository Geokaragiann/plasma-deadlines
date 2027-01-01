#include <QApplication>
#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDesktopServices>
#include <QDebug>
#include <QDir>
#include <QGuiApplication>
#include <QIcon>
#include <QLocalServer>
#include <QLocalSocket>
#include <QLockFile>
#include <QMenu>
#include <QMessageBox>
#include <QMetaObject>
#include <QPointer>
#include <QQmlApplicationEngine>
#include <QQuickStyle>
#include <QScreen>
#include <QSettings>
#include <QStandardPaths>
#include <QStringList>
#include <QSystemTrayIcon>
#include <QTemporaryDir>
#include <QTimer>
#include <QUrl>
#include <QVariant>
#include <QWindow>

#include <algorithm>
#include <utility>

#ifdef Q_OS_WIN
#ifndef NOMINMAX
#define NOMINMAX
#endif
#include <shobjidl.h>
#endif

class DesktopHost final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QUrl storageLocation READ storageLocation CONSTANT)
    Q_PROPERTY(QUrl preferencesLocation READ preferencesLocation CONSTANT)
    Q_PROPERTY(bool trayAvailable READ trayAvailable NOTIFY trayAvailableChanged)
    Q_PROPERTY(bool startupSupported READ startupSupported CONSTANT)
    Q_PROPERTY(bool startupEnabled READ startupEnabled NOTIFY startupEnabledChanged)
    Q_PROPERTY(bool quitting READ quitting NOTIFY quittingChanged)

public:
    DesktopHost(QString dataDirectory, bool smokeTest)
        : m_directory(std::move(dataDirectory)), m_smokeTest(smokeTest),
          m_preferences(m_directory + "/window.ini", QSettings::IniFormat),
          m_tray(QIcon(":/deadlines/app.png")) {
        m_geometryTimer.setSingleShot(true);
        m_geometryTimer.setInterval(350);
        connect(&m_geometryTimer, &QTimer::timeout, this, &DesktopHost::saveGeometry);

        m_notificationTimer.setSingleShot(true);
        m_notificationTimer.setInterval(150);
        connect(&m_notificationTimer, &QTimer::timeout, this, [this] {
            if (m_pendingMessages.empty()) return;
            QString title = m_pendingMessages.size() == 1
                ? m_pendingTitles.first()
                : tr("Deadlines · %1 reminders").arg(m_pendingMessages.size());
            QString body = m_pendingMessages.size() == 1
                ? m_pendingMessages.first()
                : m_pendingTitles.mid(0, 3).join("\n");
            if (m_pendingTitles.size() > 3)
                body += tr("\nand %1 more. Open Deadlines for details.").arg(m_pendingTitles.size() - 3);
            m_pendingTitles.clear();
            m_pendingMessages.clear();
            if (m_trayAvailable && QSystemTrayIcon::supportsMessages()) {
                m_tray.showMessage(title, body, QSystemTrayIcon::Information, 10000);
            } else {
                raiseWindow();
            }
        });

        if (!m_smokeTest) {
            m_menu.addAction("Show Deadlines", this, &DesktopHost::raiseWindow);
            m_menu.addSeparator();
            m_menu.addAction("Exit Deadlines", this, &DesktopHost::quit);
            m_tray.setToolTip("Deadlines");
            m_tray.setContextMenu(&m_menu);
            connect(&m_tray, &QSystemTrayIcon::activated, this,
                    [this](QSystemTrayIcon::ActivationReason reason) {
                if (reason == QSystemTrayIcon::Trigger || reason == QSystemTrayIcon::DoubleClick)
                    raiseWindow();
            });
            connect(&m_tray, &QSystemTrayIcon::messageClicked, this, &DesktopHost::raiseWindow);
            m_tray.show(); // Qt will register it if Explorer becomes available later.
            m_trayAvailable = QSystemTrayIcon::isSystemTrayAvailable();
            m_trayTimer.setInterval(3000);
            connect(&m_trayTimer, &QTimer::timeout, this, [this] {
                const bool available = QSystemTrayIcon::isSystemTrayAvailable();
                if (available == m_trayAvailable) return;
                m_trayAvailable = available;
                emit trayAvailableChanged();
                if (!available && m_window && !m_window->isVisible()) raiseWindow();
            });
            m_trayTimer.start();
        }
    }

    QUrl storageLocation() const {
        return QUrl::fromLocalFile(m_directory + "/events.ini");
    }

    QUrl preferencesLocation() const {
        return QUrl::fromLocalFile(m_directory + "/preferences.ini");
    }

    bool trayAvailable() const { return m_trayAvailable; }
    bool quitting() const { return m_quitting; }

    bool startupSupported() const {
#ifdef Q_OS_WIN
        return !m_smokeTest;
#else
        return false;
#endif
    }

    bool startupEnabled() const {
#ifdef Q_OS_WIN
        if (!startupSupported()) return false;
        QSettings run(startupKey(), QSettings::NativeFormat);
        return run.value(startupName()).toString().compare(startupCommand(), Qt::CaseInsensitive) == 0;
#else
        return false;
#endif
    }

    Q_INVOKABLE bool setStartupEnabled(bool enabled) {
#ifdef Q_OS_WIN
        if (!startupSupported()) return false;
        QSettings run(startupKey(), QSettings::NativeFormat);
        if (enabled)
            run.setValue(startupName(), startupCommand());
        else
            run.remove(startupName());
        run.sync();
        emit startupEnabledChanged();
        return run.status() == QSettings::NoError && startupEnabled() == enabled;
#else
        Q_UNUSED(enabled)
        return false;
#endif
    }

    Q_INVOKABLE void notify(const QString &title, const QString &message) {
        if (m_smokeTest) return;
        m_pendingTitles.append(title);
        m_pendingMessages.append(message);
        // Group alerts triggered in the same refresh so Windows does not
        // replace individual notification-area messages with one another.
        m_notificationTimer.start();
    }

    Q_INVOKABLE void openDataFolder() {
        QDesktopServices::openUrl(QUrl::fromLocalFile(m_directory));
    }

    Q_INVOKABLE void quit() {
        if (m_quitting) return;
        saveGeometry();
        m_quitting = true;
        emit quittingChanged();
        m_tray.hide();
        QCoreApplication::quit();
    }

    void attach(QWindow *window, bool background) {
        m_window = window;
        restoreGeometry();
        auto scheduleSave = [this] {
            if (m_window && m_window->isVisible() && m_window->visibility() == QWindow::Windowed)
                m_geometryTimer.start();
        };
        connect(window, &QWindow::xChanged, this, scheduleSave);
        connect(window, &QWindow::yChanged, this, scheduleSave);
        connect(window, &QWindow::widthChanged, this, scheduleSave);
        connect(window, &QWindow::heightChanged, this, scheduleSave);
        if (!m_smokeTest && (!background || !m_trayAvailable)) raiseWindow();
    }

    void raiseWindow() {
        if (!m_window || m_smokeTest) return;
        if (m_window->visibility() == QWindow::Minimized)
            m_window->showNormal();
        else
            m_window->show();
        m_window->raise();
        m_window->requestActivate();
    }

    void saveGeometry() {
        if (!m_window || m_smokeTest || m_window->visibility() == QWindow::Minimized ||
                m_window->visibility() == QWindow::Maximized ||
                m_window->visibility() == QWindow::FullScreen)
            return;
        m_preferences.setValue("geometry", m_window->geometry());
        m_preferences.sync();
    }

signals:
    void startupEnabledChanged();
    void trayAvailableChanged();
    void quittingChanged();

private:
#ifdef Q_OS_WIN
    static QString startupKey() {
        return QStringLiteral("HKEY_CURRENT_USER\\Software\\Microsoft\\Windows\\CurrentVersion\\Run");
    }
    static QString startupName() {
        return QStringLiteral("org.yorikas.deadlines");
    }
    static QString startupCommand() {
        return QStringLiteral("\"") + QDir::toNativeSeparators(QCoreApplication::applicationFilePath())
               + QStringLiteral("\" --background");
    }
#endif

    void restoreGeometry() {
        QRect saved = m_preferences.value("geometry").toRect();
        QScreen *screen = QGuiApplication::primaryScreen();
        if (!screen) return;

        int bestOverlap = 0;
        if (saved.isValid()) {
            for (QScreen *candidate : QGuiApplication::screens()) {
                const QRect overlap = saved.intersected(candidate->availableGeometry());
                const int area = overlap.width() * overlap.height();
                if (area > bestOverlap) {
                    screen = candidate;
                    bestOverlap = area;
                }
            }
        }
        const QRect bounds = screen->availableGeometry();
        if (!saved.isValid())
            saved.setSize(m_window->size());
        const int width = std::clamp(saved.width(), std::min(m_window->minimumWidth(), bounds.width()), bounds.width());
        const int height = std::clamp(saved.height(), std::min(m_window->minimumHeight(), bounds.height()), bounds.height());
        saved.setSize(QSize(width, height));
        if (bestOverlap == 0) {
            saved.moveCenter(bounds.center());
        } else {
            saved.moveLeft(std::clamp(saved.x(), bounds.left(), bounds.right() - width + 1));
            saved.moveTop(std::clamp(saved.y(), bounds.top(), bounds.bottom() - height + 1));
        }
        m_window->setGeometry(saved);
    }

    QString m_directory;
    bool m_smokeTest = false;
    bool m_trayAvailable = false;
    bool m_quitting = false;
    QSettings m_preferences;
    QPointer<QWindow> m_window;
    QMenu m_menu;
    QSystemTrayIcon m_tray;
    QTimer m_geometryTimer;
    QTimer m_trayTimer;
    QTimer m_notificationTimer;
    QStringList m_pendingTitles;
    QStringList m_pendingMessages;
};

int main(int argc, char **argv) {
    QApplication app(argc, argv);
    QCoreApplication::setOrganizationName("Yorikas");
    QCoreApplication::setOrganizationDomain("org.yorikas.deadlines");
    QCoreApplication::setApplicationName("Deadlines");
    QCoreApplication::setApplicationVersion(DEADLINES_VERSION);
    app.setWindowIcon(QIcon(":/deadlines/app.png"));
    app.setQuitOnLastWindowClosed(false);
    QQuickStyle::setStyle("Fusion");

#ifdef Q_OS_WIN
    // Matches the Start menu shortcut's application ID.
    SetCurrentProcessExplicitAppUserModelID(L"org.yorikas.deadlines");
#endif

    const bool smoke = app.arguments().contains("--self-test");
    const bool background = app.arguments().contains("--background");
    QTemporaryDir testData;
    const QString dataDirectory = smoke
        ? testData.path()
        : QStandardPaths::writableLocation(QStandardPaths::AppLocalDataLocation);
    auto reportFailure = [smoke](const QString &message) {
        qCritical().noquote() << message;
        if (!smoke) QMessageBox::critical(nullptr, "Deadlines", message);
        return 1;
    };
    if (dataDirectory.isEmpty() || !QDir().mkpath(dataDirectory))
        return reportFailure("Deadlines could not create its data directory.");

    QLockFile lock(dataDirectory + "/app.lock");
    lock.setStaleLockTime(0);
    const QString instanceName = "org.yorikas.deadlines." + QString::fromLatin1(
        QCryptographicHash::hash(dataDirectory.toUtf8(), QCryptographicHash::Sha256).toHex().left(24));

    if (!lock.tryLock(0)) {
        // Launching a second copy brings the existing instance out of the tray.
        QLocalSocket client;
        client.connectToServer(instanceName);
        if (client.waitForConnected(1000)) return 0;
        return reportFailure("Deadlines is already running or its data directory is locked. Open it from the notification area.");
    }

    DesktopHost host(dataDirectory, smoke);
    QLocalServer server;
    server.setSocketOptions(QLocalServer::UserAccessOption);
    if (!smoke) {
        // The data-directory lock ensures that no other instance owns this endpoint.
        QLocalServer::removeServer(instanceName);
        if (!server.listen(instanceName)) qWarning() << "Could not create the instance endpoint:" << server.errorString();
        QObject::connect(&server, &QLocalServer::newConnection, &host, [&] {
            while (server.hasPendingConnections()) {
                auto *connection = server.nextPendingConnection();
                connection->disconnectFromServer();
                connection->deleteLater();
                host.raiseWindow();
            }
        });
    }

    QQmlApplicationEngine engine;
    engine.setInitialProperties({{"host", QVariant::fromValue(static_cast<QObject *>(&host))}});
    engine.load(QUrl(smoke ? "qrc:/deadlines/DesktopSmoke.qml" : "qrc:/deadlines/DesktopWindow.qml"));
    if (engine.rootObjects().isEmpty())
        return reportFailure("Deadlines could not load its interface. Try reinstalling the application.");

    auto *window = qobject_cast<QWindow *>(engine.rootObjects().constFirst());
    if (!window) return reportFailure("Deadlines could not create its window.");
    host.attach(window, background);

    if (smoke) {
        // The packaged executable exercises the actual QML engine and isolated settings file.
        QVariant result;
        const bool ran = QMetaObject::invokeMethod(window, "runSmokeTest", Q_RETURN_ARG(QVariant, result));
        return ran && result.toBool() ? 0 : 1;
    }

    QObject::connect(&app, &QCoreApplication::aboutToQuit, &host, &DesktopHost::saveGeometry);
    return app.exec();
}

#include "main.moc"
