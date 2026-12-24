#include <QDir>
#include <QGuiApplication>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickView>
#include <QScopedPointer>
#include <QStandardPaths>

#include <sailfishapp.h>

#include "network.h"

int main(int argc, char *argv[])
{
    QScopedPointer<QGuiApplication> app(SailfishApp::application(argc, argv));
    // Must match OrganizationName/ApplicationName in the desktop file:
    // Sailjail only lets the app write ~/.local/share/<org>/<app> and
    // ~/.cache/<org>/<app>.
    app->setOrganizationName(QStringLiteral("org.veetalat"));
    app->setApplicationName(QStringLiteral("ainews"));

    const QString pictures = QStandardPaths::writableLocation(QStandardPaths::CacheLocation)
            + QStringLiteral("/pictures");
    NetworkFactory network(pictures);
    PictureCache pictureCache(pictures);

    QScopedPointer<QQuickView> view(SailfishApp::createView());
    view->engine()->setNetworkAccessManagerFactory(&network);

    // Lists, saved posts and settings live in the app's own data directory.
    const QString storage = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
            + QStringLiteral("/QML/OfflineStorage");
    QDir().mkpath(storage);
    view->engine()->setOfflineStoragePath(storage);

    view->rootContext()->setContextProperty(QStringLiteral("pictureCache"), &pictureCache);
    // Test hooks, unused in normal runs: AINEWS_SERVER sends the forums'
    // requests to <server>/lw and <server>/af instead of the real sites, and
    // AINEWS_NO_WINDOW runs without a window (the SDK has no GPU).
    view->rootContext()->setContextProperty(QStringLiteral("serverOverride"),
                                            QString::fromLocal8Bit(qgetenv("AINEWS_SERVER")));

    view->setSource(SailfishApp::pathToMainQml());
    if (view->status() == QQuickView::Error) {
        return 1;   // the reasons are in the log
    }
    if (!qEnvironmentVariableIsSet("AINEWS_NO_WINDOW")) {
        view->show();
    }

    const int result = app->exec();
    // The view uses the network factory until it is gone.
    view.reset();
    return result;
}
