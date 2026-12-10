#include <QtQuickTest>
#include <QQmlEngine>
#include <QQmlContext>
#include <QObject>

class DigistoQmlTestSetup : public QObject
{
    Q_OBJECT

public slots:
    void qmlEngineAvailable(QQmlEngine* engine)
    {
        // Theme.qml reads dsController.isDarkTheme; provide a minimal stub.
        auto* dsController = new QObject(engine);
        dsController->setProperty("isDarkTheme", false);
        engine->rootContext()->setContextProperty(QStringLiteral("dsController"), dsController);

        // Import path so `import app.digisto.modules` resolves (parent of module dir).
        engine->addImportPath(QStringLiteral(DIGISTO_QML_MODULE_DIR));
    }
};

QUICK_TEST_MAIN_WITH_SETUP(digisto_qml, DigistoQmlTestSetup)

#include "main.moc"
