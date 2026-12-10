#include <QApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QMessageBox>
#include <QObject>

// User defined headers
#include "dscontroller.h"
#include "appupdater.h"
#include "requests.h"
#include "permissionmanager.h"
#include "singleinstanceguard.h"
#include "receiptprinter.h"
#include "globals.h"

int main(int argc, char *argv[])
{
    QApplication app(argc, argv);   // App init
    qApp->setApplicationName("co.ke.codeart.digisto-pos");

    // Register message handler
    // qInstallMessageHandler(Configurator::messageHandler);

    // Make sure there is no other instance running
    SingleInstanceGuard instance("Digisto POS");
    if (!instance.tryToRun()) {
        QMessageBox msgBox;
        msgBox.setIcon(QMessageBox::Icon::Critical);
        msgBox.setText(
            QString(QObject::tr("There is another %1 instance running!\n"))
                .arg("Digisto POS"));
        msgBox.exec();
        return 127;
    }

    // Create the dscontroller instance
    DsController dsController;
    AppUpdater appUpdater;
    PermissionManager pMan{&dsController, &dsController};
    ReceiptPrinter receiptPrinter;
    QQmlApplicationEngine engine;

    // Register dscontroller to QML
    engine.rootContext()->setContextProperty("dsController", &dsController);
    engine.rootContext()->setContextProperty("appUpdater", &appUpdater);
    engine.rootContext()->setContextProperty("dsPermissionManager", &pMan);
    engine.rootContext()->setContextProperty("receiptPrinter", &receiptPrinter);

    qmlRegisterType<Requests>("app.digisto.modules", 1, 0, "Requests");
    // qmlRegisterSingletonType(QUrl("qrc:/app/digisto/modules/Theme.qml"), "app.digisto.modules", 1, 0, "Theme");
    // qmlRegisterSingletonType(QUrl("qrc:/app/digisto/modules/IconType.qml"), "app.digisto.modules", 1, 0, "IconType");

    const QUrl url(QStringLiteral("qrc:/ui/Main.qml"));

    engine.addImportPath(":/");

    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreationFailed,
        &app,
        []() { QCoreApplication::exit(-1); },
        Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}
