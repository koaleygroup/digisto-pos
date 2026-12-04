#include "mantisbasehost.h"
#include "routes.h"

// wolfSSL ships legacy compat macros (Md5, Sha, ...) that collide with
// QCryptographicHash::Md5 / ::Sha512 etc. Disable them before any
// wolfSSL header gets pulled in via mantisbase.
#ifndef NO_OLD_WC_NAMES
#define NO_OLD_WC_NAMES
#endif
#ifndef NO_OLD_MD5_NAME
#define NO_OLD_MD5_NAME
#endif

#include <QDebug>
#include <QDir>
#include <QEventLoop>
#include <QElapsedTimer>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QTimer>
#include <filesystem>

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/router.h>

namespace digisto::mb {

MantisBaseHost::MantisBaseHost(mb::json config)
    : m_app(mb::MantisBase::create(config)),
      m_host(config.contains("serve") && config["serve"].contains("host") ? config["serve"]["host"].get<std::string>() : "127.0.0.1"),
      m_port(config.contains("serve") && config["serve"].contains("port") ? config["serve"]["port"].get<int>() : 7070)
{
    if (m_app) {
        registerDigistoRoutes(*m_app);
    }
}

MantisBaseHost::~MantisBaseHost()
{
    if (m_app) {
        m_app->close();
    }
}

void MantisBaseHost::run()
{
    try {
        if (const auto res = m_app->run(); res != 0) {
            qDebug() << "Failed to start HTTP server, error:" << res;
        }
    } catch (const std::exception& e) {
        qDebug() << "Server crashed:" << e.what();
    }
}

bool MantisBaseHost::isServerRunning() const
{
    return m_app && m_app->router().isRunning();
}

bool MantisBaseHost::waitUntilReady(int timeoutMs, int intervalMs) const
{
    QElapsedTimer elapsed;
    elapsed.start();

    QNetworkAccessManager netman;
    const QString baseUrl = QString("http://%1:%2").arg(QString::fromStdString(m_host)).arg(m_port);
    const QList<QUrl> probeUrls = {
        QUrl(baseUrl + "/api/v1/health"),
        QUrl(baseUrl + "/health")
    };

    while (elapsed.elapsed() <= timeoutMs) {
        for (const auto& url : probeUrls) {
            QNetworkRequest req(url);
            QEventLoop loop;
            auto* reply = netman.get(req);

            QTimer watchdog;
            watchdog.setSingleShot(true);
            QObject::connect(&watchdog, &QTimer::timeout, &loop, &QEventLoop::quit);
            QObject::connect(reply, &QNetworkReply::finished, &loop, &QEventLoop::quit);
            watchdog.start(intervalMs);
            loop.exec();

            if (reply->isFinished() && reply->error() == QNetworkReply::NoError) {
                const int code = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
                reply->deleteLater();
                if (code >= 200 && code < 500) {
                    return true;
                }
            } else {
                reply->deleteLater();
            }
        }

        QThread::msleep(static_cast<unsigned long>(intervalMs));
    }

    return false;
}

mb::json MantisBaseHost::buildCombinedModeConfig(const QString& baseDir, int port, bool devMode)
{
    namespace fs = std::filesystem;
    const auto base = fs::path(baseDir.toStdString());

    const auto dataDir = (base / "data").string();
    const auto publicDir = (base / "public").string();
    const auto migrationsDir = (base / "migrations").string();
    const auto scriptsDir = (base / "scripts").string();

    QDir().mkpath(QString::fromStdString(dataDir));
    QDir().mkpath(QString::fromStdString(publicDir));
    QDir().mkpath(QString::fromStdString(migrationsDir));
    QDir().mkpath(QString::fromStdString(scriptsDir));

    qputenv("MB_DISABLE_SCRIPTING", QByteArrayLiteral("true"));

    mb::json config;
    config["db"] = "sqlite3";
    config["serve"] = {
        {"port", port},
        {"host", "127.0.0.1"},
        {"pool-size", 6},
        {"skip-admin-setup", true}
    };
    config["data-dir"] = dataDir;
    config["public-dir"] = publicDir;
    config["migrations-dir"] = migrationsDir;
    config["scripts-dir"] = scriptsDir;
    config["dev"] = devMode;
    return config;
}

} // namespace digisto::mb
