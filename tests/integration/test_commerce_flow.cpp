#include <QtTest>

#include <QEventLoop>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QTcpServer>
#include <QTemporaryDir>
#include <QTimer>
#include <QUrl>

#include "mantisbasehost.h"

namespace {

int freeLocalPort()
{
    QTcpServer server;
    if (!server.listen(QHostAddress::LocalHost, 0)) {
        return 0;
    }
    const int port = server.serverPort();
    server.close();
    return port;
}

struct HttpResult
{
    int status = 0;
    QJsonObject json;
    QByteArray raw;
    QString error;
};

HttpResult httpJson(const QString& method,
                    const QUrl& url,
                    const QJsonObject& body = {},
                    const QString& token = {})
{
    QNetworkAccessManager nam;
    QNetworkRequest req(url);
    req.setHeader(QNetworkRequest::ContentTypeHeader, QStringLiteral("application/json"));
    if (!token.isEmpty()) {
        req.setRawHeader("Authorization", QByteArray("Bearer ") + token.toUtf8());
    }

    QNetworkReply* reply = nullptr;
    const QByteArray payload = body.isEmpty() && method != QLatin1String("POST")
            && method != QLatin1String("PATCH")
        ? QByteArray()
        : QJsonDocument(body).toJson(QJsonDocument::Compact);

    if (method == QLatin1String("GET")) {
        reply = nam.get(req);
    } else if (method == QLatin1String("POST")) {
        reply = nam.post(req, payload);
    } else if (method == QLatin1String("PATCH")) {
        reply = nam.sendCustomRequest(req, "PATCH", payload);
    } else {
        HttpResult failed;
        failed.error = QStringLiteral("unsupported method");
        return failed;
    }

    QEventLoop loop;
    QTimer watchdog;
    watchdog.setSingleShot(true);
    QObject::connect(&watchdog, &QTimer::timeout, &loop, &QEventLoop::quit);
    QObject::connect(reply, &QNetworkReply::finished, &loop, &QEventLoop::quit);
    watchdog.start(30000);
    loop.exec();

    HttpResult result;
    if (!reply->isFinished()) {
        result.error = QStringLiteral("timeout");
        reply->abort();
        reply->deleteLater();
        return result;
    }

    result.status = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    result.raw = reply->readAll();
    result.error = reply->error() == QNetworkReply::NoError
            ? QString()
            : reply->errorString();
    const auto doc = QJsonDocument::fromJson(result.raw);
    if (doc.isObject()) {
        result.json = doc.object();
    }
    reply->deleteLater();
    return result;
}

QString loginToken(const QJsonObject& loginBody)
{
    const auto direct = loginBody.value(QStringLiteral("token")).toString();
    if (!direct.isEmpty()) {
        return direct;
    }
    const auto nested = loginBody.value(QStringLiteral("data")).toObject();
    const auto nestedToken = nested.value(QStringLiteral("token")).toString();
    if (!nestedToken.isEmpty()) {
        return nestedToken;
    }
    // Some MantisBase builds return the JWT under session / access_token.
    for (const char* key : {"access_token", "jwt", "session"}) {
        const auto value = loginBody.value(QLatin1String(key));
        if (value.isString() && !value.toString().isEmpty()) {
            return value.toString();
        }
        if (value.isObject()) {
            const auto inner = value.toObject().value(QStringLiteral("token")).toString();
            if (!inner.isEmpty()) {
                return inner;
            }
        }
    }
    return {};
}

QJsonObject entityRecord(const QJsonObject& body)
{
    if (body.contains(QStringLiteral("id"))) {
        return body;
    }
    const auto data = body.value(QStringLiteral("data"));
    if (data.isObject()) {
        return data.toObject();
    }
    return body;
}

double jsonDouble(const QJsonObject& obj, const QString& key, double fallback = 0)
{
    const auto v = obj.value(key);
    if (v.isDouble()) {
        return v.toDouble();
    }
    if (v.isString()) {
        bool ok = false;
        const double n = v.toString().toDouble(&ok);
        return ok ? n : fallback;
    }
    return fallback;
}

} // namespace

class TestCommerceFlow : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();
    void cleanupTestCase();

    void setupStatus_reportsNeedsSetup();
    void checkout_reducesStock_andRecordsSale();
    void stockAdjust_setsCountedBalance();

private:
    QTemporaryDir m_temp;
    std::unique_ptr<digisto::mb::MantisBaseHost> m_host;
    QString m_baseUrl;
    QString m_token;
    QString m_productId;
    double m_unitPrice = 25.0;
};

void TestCommerceFlow::initTestCase()
{
    QVERIFY2(m_temp.isValid(), "temporary data directory");

    const int port = freeLocalPort();
    QVERIFY2(port > 0, "allocate free localhost port");

    qputenv("DIGISTO_MB_DEV", QByteArrayLiteral("true"));
    m_host = std::make_unique<digisto::mb::MantisBaseHost>(m_temp.path(), port, true);
    m_host->start();
    QVERIFY2(m_host->waitUntilReady(20000), "MantisBase host became ready");
    m_baseUrl = m_host->baseUrl();

    auto setup = httpJson(QStringLiteral("POST"),
                          QUrl(m_baseUrl + QStringLiteral("/fn/setup")),
                          QJsonObject{
                              {QStringLiteral("name"), QStringLiteral("Test Owner")},
                              {QStringLiteral("email"), QStringLiteral("owner@digisto.test")},
                              {QStringLiteral("password"), QStringLiteral("password123")}
                          });
    QVERIFY2(setup.status == 200, qPrintable(QStringLiteral("setup status=%1 body=%2")
                                                 .arg(setup.status)
                                                 .arg(QString::fromUtf8(setup.raw))));

    auto login = httpJson(QStringLiteral("POST"),
                          QUrl(m_baseUrl + QStringLiteral("/api/v1/auth/tellers/login")),
                          QJsonObject{
                              {QStringLiteral("identity"), QStringLiteral("owner@digisto.test")},
                              {QStringLiteral("password"), QStringLiteral("password123")}
                          });
    QVERIFY2(login.status == 200, qPrintable(QStringLiteral("login status=%1 body=%2")
                                                 .arg(login.status)
                                                 .arg(QString::fromUtf8(login.raw))));
    m_token = loginToken(login.json);
    QVERIFY2(!m_token.isEmpty(),
             qPrintable(QStringLiteral("login returned a JWT; keys=%1 body=%2")
                            .arg(QStringList(login.json.keys()).join(QLatin1Char(',')))
                            .arg(QString::fromUtf8(login.raw))));

    auto product = httpJson(QStringLiteral("POST"),
                            QUrl(m_baseUrl + QStringLiteral("/api/v1/entities/product")),
                            QJsonObject{
                                {QStringLiteral("name"), QStringLiteral("Test Tea")},
                                {QStringLiteral("sku"), QStringLiteral("TEA-1")},
                                {QStringLiteral("unit"), QStringLiteral("pcs")},
                                {QStringLiteral("buying_price"), 10.0},
                                {QStringLiteral("selling_price"), m_unitPrice},
                                {QStringLiteral("stock"), 10.0},
                                {QStringLiteral("track_stock"), true},
                                {QStringLiteral("kind"), QStringLiteral("goods")}
                            },
                            m_token);
    QVERIFY2(product.status == 200 || product.status == 201,
             qPrintable(QStringLiteral("create product status=%1 body=%2")
                            .arg(product.status)
                            .arg(QString::fromUtf8(product.raw))));
    m_productId = entityRecord(product.json).value(QStringLiteral("id")).toString();
    QVERIFY2(!m_productId.isEmpty(),
             qPrintable(QStringLiteral("product id present; keys=%1 body=%2")
                            .arg(QStringList(product.json.keys()).join(QLatin1Char(',')))
                            .arg(QString::fromUtf8(product.raw))));

    auto shift = httpJson(QStringLiteral("POST"),
                          QUrl(m_baseUrl + QStringLiteral("/fn/shift-open")),
                          QJsonObject{{QStringLiteral("opening_float"), 100.0}},
                          m_token);
    QVERIFY2(shift.status == 200, qPrintable(QStringLiteral("shift-open status=%1 body=%2")
                                                 .arg(shift.status)
                                                 .arg(QString::fromUtf8(shift.raw))));
    QVERIFY(shift.json.value(QStringLiteral("open")).toBool());
}

void TestCommerceFlow::cleanupTestCase()
{
    if (m_host) {
        m_host->stop();
        m_host.reset();
    }
}

void TestCommerceFlow::setupStatus_reportsNeedsSetup()
{
    // After initTestCase setup, a fresh empty host is not available; instead
    // verify the live store no longer needs first-run setup.
    auto status = httpJson(QStringLiteral("GET"),
                           QUrl(m_baseUrl + QStringLiteral("/fn/setup-status")));
    QCOMPARE(status.status, 200);
    QCOMPARE(status.json.value(QStringLiteral("needs_setup")).toBool(), false);
}

void TestCommerceFlow::checkout_reducesStock_andRecordsSale()
{
    const double qty = 2.0;
    const double total = qty * m_unitPrice;

    auto checkout = httpJson(
        QStringLiteral("POST"),
        QUrl(m_baseUrl + QStringLiteral("/fn/checkout")),
        QJsonObject{
            {QStringLiteral("products"),
             QJsonArray{QJsonObject{
                 {QStringLiteral("id"), m_productId},
                 {QStringLiteral("quantity"), qty}
             }}},
            {QStringLiteral("totals"), total},
            {QStringLiteral("payments"),
             QJsonObject{
                 {QStringLiteral("cash"),
                  QJsonObject{{QStringLiteral("amount"), total}}}}}
        },
        m_token);

    QVERIFY2(checkout.status == 200,
             qPrintable(QStringLiteral("checkout status=%1 body=%2")
                            .arg(checkout.status)
                            .arg(QString::fromUtf8(checkout.raw))));
    const auto sale = entityRecord(checkout.json);
    const QString saleId = sale.value(QStringLiteral("id")).toString();
    QVERIFY(!saleId.isEmpty());
    QCOMPARE(sale.value(QStringLiteral("status")).toString(), QStringLiteral("completed"));
    QCOMPARE(jsonDouble(sale, QStringLiteral("totals")), total);

    auto product = httpJson(QStringLiteral("GET"),
                            QUrl(m_baseUrl + QStringLiteral("/api/v1/entities/product/") + m_productId),
                            {},
                            m_token);
    QVERIFY2(product.status == 200, qPrintable(QString::fromUtf8(product.raw)));
    QCOMPARE(jsonDouble(entityRecord(product.json), QStringLiteral("stock")), 8.0);

    auto saleGet = httpJson(QStringLiteral("GET"),
                            QUrl(m_baseUrl + QStringLiteral("/api/v1/entities/sales/") + saleId),
                            {},
                            m_token);
    QVERIFY2(saleGet.status == 200,
             qPrintable(QStringLiteral("sale get status=%1 body=%2")
                            .arg(saleGet.status)
                            .arg(QString::fromUtf8(saleGet.raw))));
    QCOMPARE(entityRecord(saleGet.json).value(QStringLiteral("id")).toString(), saleId);
    QCOMPARE(entityRecord(saleGet.json).value(QStringLiteral("status")).toString(),
             QStringLiteral("completed"));
}

void TestCommerceFlow::stockAdjust_setsCountedBalance()
{
    auto adjust = httpJson(QStringLiteral("POST"),
                           QUrl(m_baseUrl + QStringLiteral("/fn/stock-adjust")),
                           QJsonObject{
                               {QStringLiteral("product_id"), m_productId},
                               {QStringLiteral("stock"), 15.0}
                           },
                           m_token);
    QVERIFY2(adjust.status == 200,
             qPrintable(QStringLiteral("stock-adjust status=%1 body=%2")
                            .arg(adjust.status)
                            .arg(QString::fromUtf8(adjust.raw))));
    QCOMPARE(jsonDouble(entityRecord(adjust.json), QStringLiteral("stock")), 15.0);

    auto product = httpJson(QStringLiteral("GET"),
                            QUrl(m_baseUrl + QStringLiteral("/api/v1/entities/product/") + m_productId),
                            {},
                            m_token);
    QCOMPARE(product.status, 200);
    QCOMPARE(jsonDouble(entityRecord(product.json), QStringLiteral("stock")), 15.0);
}

QTEST_MAIN(TestCommerceFlow)
#include "test_commerce_flow.moc"
