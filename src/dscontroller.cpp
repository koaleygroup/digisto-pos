#include "dscontroller.h"
#include "stockworkbook.h"
#include <QIcon>
#include <QHash>
#include <QJsonArray>
#include <QJsonObject>
#include <QLocale>
#include <QTimeZone>
#include <QStandardPaths>
#include <QUrl>
#include <QDebug>
#include "qaesencryption.h"
#include "globals.h"
#include "config.hpp"

DsController::DsController(QObject *parent)
    : QObject{parent},
    m_digistoBaseDir(""),
    m_baseUrl(""),
    m_isDarkTheme(false),
    m_startWindowMaximized(false),
    m_systemWindowBorder(false),
    m_platform(QSysInfo::productType()),
    m_isLoggedIn(false),
    mbWorker(nullptr)
{
    const QString baseDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);

    constexpr int localApiPort = 10453;
    const bool devMode = !qEnvironmentVariableIsSet("DIGISTO_MB_DEV")
            || Configurator::getEnvOr("DIGISTO_MB_DEV", "true") == "true";

    // Instantiate backend worker thread from shared digisto-mb library.
    mbWorker = new digisto::mb::MantisBaseHost(baseDir, localApiPort, devMode);
    qDebug() << "MantisBase data dir:" << mbWorker->dataDir();
    connect(mbWorker, &QThread::finished, &QObject::deleteLater);
    mbWorker->start();

    // Ensure worker thread is running and localhost API is ready.
    Q_ASSERT(mbWorker->isRunning());
    if (!mbWorker->waitUntilReady()) {
        qWarning() << "MantisBase API readiness probe failed, continuing startup.";
    }

    // Base endpoint for API calls
    setBaseUrl(mbWorker->baseUrl());

    qApp->setApplicationVersion(getVersionString());
    qApp->setApplicationDisplayName(QString("%1 v%2").arg("Digisto POS", getVersionString()));
    qApp->setOrganizationName("Codeart Studios");
    qApp->setWindowIcon(QIcon(":/assets/imgs/logo.png"));
    qApp->setOrganizationDomain("co.ke.codeart.digisto");

    m_encryptionKey="";
    m_encryptionSalt="";

    settings = std::make_shared<QSettings>(
        new QSettings(qApp->organizationName(),
                      qApp->applicationDisplayName()
                      )
        );

    // -----------------------------
    // Restore any saved settings  |
    // -----------------------------

    // Get/Restore last log off time
    QVariant logOffTimeStr=getValue("logOffAt","string");
    QDateTime logOffTime = logOffTimeStr.isNull() ?
                               QDateTime::currentDateTimeUtc() : QDateTime::fromString(logOffTimeStr.toString(), "yyyy-MM-ddThh:mm:ss.zzzZ");

    // Get/Restore application theme
    QVariant isDarkTheme=getValue("isDarkTheme","bool");
    m_isDarkTheme = isDarkTheme.isNull() ? false : isDarkTheme.toBool();

    // Get/Restore window start size
    QVariant startWindowMaximized=getValue("startWindowMaximized","bool");
    m_startWindowMaximized = startWindowMaximized.isNull() ? false : startWindowMaximized.toBool();

    // Get/Restore the desktop window border. Off uses the in-app frame.
    QVariant systemWindowBorder=getValue("systemWindowBorder","bool");
    m_systemWindowBorder = systemWindowBorder.isNull() ? false : systemWindowBorder.toBool();

    // Get/Restore login token
    QVariant token=getValue("token","string");
    m_token= token.isNull() ?
                  "" : validateToken(token.toString()) ?
                                   token.toString() : "";

    // Get/Restore loggedUser JSON
    auto user = getValue("loggedUser", "json");
    m_loggedUser = user.isNull() ? QVariantMap() : user.toMap();

    // Get/User Organization JSON
    auto org = getValue("organization", "json");
    m_organization = org.isNull() ? QVariantMap() : org.toMap();
    // qDebug() << m_organization;

    // Local business profile for receipts / exports
    auto business = getValue("businessProfile", "json");
    m_businessProfile = business.isNull() ? QVariantMap() : business.toMap();

    // -----------------------------
    // Late Connections            |
    // -----------------------------
    connect(this, &DsController::tokenChanged, this, &DsController::onTokenChanged);
    connect(this, &DsController::organizationChanged, this, &DsController::onOrganizationChanged);
    connect(this, &DsController::businessProfileChanged, this, [this]() {
        setValueJSON(QStringLiteral("businessProfile"), QStringLiteral("json"), m_businessProfile);
    });
}

DsController::~DsController()
{
    setValue("logOffAt", "string", QDateTime::currentDateTimeUtc());
}

void DsController::emitOpenCashDrawer() {
    emit openCashDrawer();
}

void DsController::setValue(QString key,QString category, QVariant value)
{
    settings->setValue(encrypt(key+"/"+category),encrypt(value.toString()));
}

void DsController::setValueJSON(QString key, QString category, QVariantMap value)
{
    QJsonDocument doc(QJsonObject::fromVariantMap(value));
    auto mp = toBase64(doc.toJson());
    settings->setValue(encrypt(key+"/"+category),encrypt(mp));
}

QVariant DsController::getValue(QString key,QString category)
{
    QVariant value=decrypt(settings->value(encrypt(key+"/"+category)).toString());

    auto convert=[&]()
    {
        if(value.isNull() || value.toString().isEmpty() || value.toString().isNull())
        {
            return QVariant();
        }
        else
        {
            if(category == "string")
            {
                return QVariant(value);
            }
            else if(category == "int")
            {
                return QVariant(value.toInt());
            }
            else if(category == "bool")
            {
                return QVariant(value.toBool());
            }
            else if(category == "double")
            {
                return QVariant(value.toDouble());
            }
            else if(category == "json")
            {
                QByteArray jsonb = value.toString().toUtf8();
                QByteArray jsonData = QByteArray::fromBase64(jsonb);
                QJsonDocument doc = QJsonDocument::fromJson(jsonData);
                return QVariant(doc.object().toVariantMap());
            }
            else
            {
                return QVariant(value);
            }
        }
    };

    return convert();
}

QString DsController::encrypt(QString data)
{
    QAESEncryption encryption(QAESEncryption::AES_256, QAESEncryption::ECB);
    QByteArray passwordHash = QCryptographicHash::hash(m_encryptionKey.toStdString().c_str(),QCryptographicHash::Sha512);
    QByteArray saltHash = QCryptographicHash::hash(m_encryptionSalt.toStdString().c_str(),QCryptographicHash::Md5);
    QString output(encryption.encode(data.toStdString().c_str(),passwordHash,saltHash).toBase64());
    return output;
}

QString DsController::decrypt(QString data)
{
    QAESEncryption decryption(QAESEncryption::AES_256, QAESEncryption::ECB);
    QByteArray passwordHash = QCryptographicHash::hash(m_encryptionKey.toStdString().c_str(),QCryptographicHash::Sha512);
    QByteArray saltHash = QCryptographicHash::hash(m_encryptionSalt.toStdString().c_str(),QCryptographicHash::Md5);
    QByteArray decodeText = decryption.decode(QByteArray::fromBase64(data.toStdString().c_str()), passwordHash, saltHash);
    QString output = QString(decryption.removePadding(decodeText));
    return output;
}

bool DsController::validateToken(const QString &token) const
{
    auto parts = token.split(".");

    if (parts.size() != 3) {
        return false;
    }

    QByteArray payload = base64UrlDecode(parts[1]);
    QJsonParseError parseError;
    QJsonDocument jsonDoc = QJsonDocument::fromJson(payload, &parseError);

    if (parseError.error != QJsonParseError::NoError) {
        qWarning() << "Failed to parse JSON payload:" << parseError.errorString();
        return false;
    }

    return jsonDoc["exp"].toInteger() > QDateTime::currentSecsSinceEpoch();
}

bool DsController::validateToken() const
{
    return validateToken(m_token);
}

void DsController::onTokenChanged()
{
    setValue("token", "string", m_token);
}

void DsController::onOrganizationChanged()
{
    // qDebug() << m_organization;
    setValueJSON("organization", "json", m_organization);

    // Update Workspace ID as well, emitting changed signal
    m_workspaceId = m_organization.isEmpty() ? "" : m_organization["id"].toString();
    emit workspaceIdChanged();
}

QByteArray DsController::base64UrlDecode(const QString &base64Url) const {
    QString base64 = base64Url;
    base64.replace('-', '+').replace('_', '/');

    while (base64.length() % 4 != 0) {
        base64.append('=');
    }

    return QByteArray::fromBase64(base64.toUtf8());
}

QString DsController::toBase64(const QString &data)
{
    return data.toUtf8().toBase64();
}

QString DsController::fromBase64(const QString &base64Data)
{
    QByteArray data = QByteArray::fromBase64(base64Data.toUtf8());
    return QString(data);
}

QStringList DsController::allowedPaymentModeIds() const
{
    // Prefer organization settings when present.
    const QVariantMap orgSettings = m_organization.value(QStringLiteral("settings")).toMap();
    if (orgSettings.contains(QStringLiteral("payment_modes"))) {
        const QVariant modesVar = orgSettings.value(QStringLiteral("payment_modes"));
        QStringList fromOrg;
        if (modesVar.metaType().id() == QMetaType::QStringList) {
            fromOrg = modesVar.toStringList();
        } else if (modesVar.canConvert<QVariantList>()) {
            for (const QVariant &v : modesVar.toList()) {
                const QString id = v.toString().trimmed();
                if (!id.isEmpty()) {
                    fromOrg << id;
                }
            }
        }
        if (!fromOrg.isEmpty()) {
            return fromOrg;
        }
    }

    const QVariant raw = const_cast<DsController*>(this)->getValue(
        QStringLiteral("paymentModes"), QStringLiteral("string"));
    if (!raw.isNull()) {
        const QJsonDocument doc = QJsonDocument::fromJson(raw.toString().toUtf8());
        if (doc.isArray()) {
            QStringList fromLocal;
            for (const QJsonValue &v : doc.array()) {
                const QString id = v.toString().trimmed();
                if (!id.isEmpty()) {
                    fromLocal << id;
                }
            }
            if (!fromLocal.isEmpty()) {
                return fromLocal;
            }
        }
    }

    // Defaults: Cash first, then common POS methods.
    return {
        QStringLiteral("cash"),
        QStringLiteral("mpesa"),
        QStringLiteral("card"),
        QStringLiteral("cheque"),
        QStringLiteral("credit")
    };
}

QVariantMap DsController::businessProfile() const
{
    return m_businessProfile;
}

void DsController::setBusinessProfile(const QVariantMap &profile)
{
    m_businessProfile = profile;
    emit businessProfileChanged();
}

QVariantMap DsController::resolvedBusinessProfile() const
{
    QVariantMap profile = m_businessProfile;
    const QString name = profile.value(QStringLiteral("name")).toString().trimmed();
    if (name.isEmpty()) {
        const QString orgName = m_organization.value(QStringLiteral("name")).toString().trimmed();
        profile.insert(QStringLiteral("name"),
                       orgName.isEmpty() ? QStringLiteral("Digisto POS") : orgName);
    }
    if (profile.value(QStringLiteral("receiptFooter")).toString().trimmed().isEmpty()) {
        profile.insert(QStringLiteral("receiptFooter"), QStringLiteral("Thank you!"));
    }
    return profile;
}

QString DsController::importBusinessLogo(const QString &sourcePath)
{
    QString path = sourcePath.trimmed();
    if (path.startsWith(QStringLiteral("file://"))) {
        path = QUrl(path).toLocalFile();
    }
    if (path.isEmpty() || !QFileInfo::exists(path)) {
        return {};
    }

    const QFileInfo info(path);
    const QString destDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)
            + QStringLiteral("/business");
    QDir().mkpath(destDir);

    const QString destPath = destDir + QStringLiteral("/logo.") + info.suffix().toLower();
    if (QFile::exists(destPath)) {
        QFile::remove(destPath);
    }
    if (!QFile::copy(path, destPath)) {
        qWarning() << "Failed to copy business logo from" << path << "to" << destPath;
        return {};
    }
    return destPath;
}

QVariantMap DsController::parseStockImport(const QString &filePath)
{
    return parseStockWorkbook(filePath);
}

QString DsController::saveStockImportSample()
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation)
            + QStringLiteral("/Digisto");
    QDir().mkpath(dir);
    const QString destPath = dir + QStringLiteral("/stock-import-sample.xlsx");
    if (QFile::exists(destPath)) {
        QFile::remove(destPath);
    }
    if (!extractFileFromQRC(QStringLiteral(":/assets/samples/stock-import.xlsx"), destPath)) {
        return {};
    }
    QFile::setPermissions(destPath, QFileDevice::ReadOwner | QFileDevice::WriteOwner
                          | QFileDevice::ReadGroup | QFileDevice::ReadOther);
    return destPath;
}

void DsController::setAllowedPaymentModeIds(const QStringList &ids)
{
    QStringList cleaned;
    cleaned.reserve(ids.size());
    for (const QString &id : ids) {
        const QString trimmed = id.trimmed();
        if (!trimmed.isEmpty() && !cleaned.contains(trimmed)) {
            cleaned << trimmed;
        }
    }
    if (cleaned.isEmpty()) {
        cleaned << QStringLiteral("cash");
    }

    const QByteArray json = QJsonDocument(QJsonArray::fromStringList(cleaned)).toJson(QJsonDocument::Compact);
    setValue(QStringLiteral("paymentModes"), QStringLiteral("string"), QString::fromUtf8(json));

    // Keep organization.settings in sync when an org is loaded.
    if (!m_organization.isEmpty()) {
        QVariantMap settings = m_organization.value(QStringLiteral("settings")).toMap();
        QVariantList modes;
        for (const QString &id : cleaned) {
            modes << id;
        }
        settings.insert(QStringLiteral("payment_modes"), modes);
        m_organization.insert(QStringLiteral("settings"), settings);
        emit organizationChanged();
    }
}

QVariantMap DsController::deviceSettings() const
{
    QVariantMap defaults;
    defaults.insert(QStringLiteral("printerEnabled"), true);
    defaults.insert(QStringLiteral("printerName"), QString());
    defaults.insert(QStringLiteral("scannerEnabled"), true);
    defaults.insert(QStringLiteral("scannerSuffix"), QStringLiteral("enter"));
    defaults.insert(QStringLiteral("pdqEnabled"), false);
    defaults.insert(QStringLiteral("pdqMode"), QStringLiteral("manual"));
    defaults.insert(QStringLiteral("pdqHost"), QString());
    defaults.insert(QStringLiteral("pdqPort"), QStringLiteral("8080"));

    const QVariant raw = const_cast<DsController *>(this)->getValue(
        QStringLiteral("devices"), QStringLiteral("string"));
    if (raw.isNull()) {
        return defaults;
    }

    const QJsonDocument doc = QJsonDocument::fromJson(raw.toString().toUtf8());
    if (!doc.isObject()) {
        return defaults;
    }

    QVariantMap stored = doc.object().toVariantMap();
    for (auto it = defaults.cbegin(); it != defaults.cend(); ++it) {
        if (!stored.contains(it.key())) {
            stored.insert(it.key(), it.value());
        }
    }
    return stored;
}

QString DsController::suggestedCurrencyCode() const
{
    static const QHash<QString, QString> byCountry = {
        {QStringLiteral("AE"), QStringLiteral("AED")}, {QStringLiteral("AR"), QStringLiteral("ARS")},
        {QStringLiteral("AT"), QStringLiteral("EUR")}, {QStringLiteral("AU"), QStringLiteral("AUD")},
        {QStringLiteral("BE"), QStringLiteral("EUR")}, {QStringLiteral("BG"), QStringLiteral("BGN")},
        {QStringLiteral("BR"), QStringLiteral("BRL")}, {QStringLiteral("CA"), QStringLiteral("CAD")},
        {QStringLiteral("CH"), QStringLiteral("CHF")}, {QStringLiteral("CL"), QStringLiteral("CLP")},
        {QStringLiteral("CN"), QStringLiteral("CNY")}, {QStringLiteral("CO"), QStringLiteral("COP")},
        {QStringLiteral("CY"), QStringLiteral("EUR")}, {QStringLiteral("CZ"), QStringLiteral("CZK")},
        {QStringLiteral("DE"), QStringLiteral("EUR")}, {QStringLiteral("DK"), QStringLiteral("DKK")},
        {QStringLiteral("EE"), QStringLiteral("EUR")}, {QStringLiteral("EG"), QStringLiteral("EGP")},
        {QStringLiteral("ES"), QStringLiteral("EUR")}, {QStringLiteral("ET"), QStringLiteral("ETB")},
        {QStringLiteral("FI"), QStringLiteral("EUR")}, {QStringLiteral("FR"), QStringLiteral("EUR")},
        {QStringLiteral("GB"), QStringLiteral("GBP")}, {QStringLiteral("GH"), QStringLiteral("GHS")},
        {QStringLiteral("GR"), QStringLiteral("EUR")}, {QStringLiteral("HK"), QStringLiteral("HKD")},
        {QStringLiteral("HR"), QStringLiteral("EUR")}, {QStringLiteral("HU"), QStringLiteral("HUF")},
        {QStringLiteral("ID"), QStringLiteral("IDR")}, {QStringLiteral("IE"), QStringLiteral("EUR")},
        {QStringLiteral("IL"), QStringLiteral("ILS")}, {QStringLiteral("IN"), QStringLiteral("INR")},
        {QStringLiteral("IT"), QStringLiteral("EUR")}, {QStringLiteral("JP"), QStringLiteral("JPY")},
        {QStringLiteral("KE"), QStringLiteral("KES")}, {QStringLiteral("KR"), QStringLiteral("KRW")},
        {QStringLiteral("LT"), QStringLiteral("EUR")}, {QStringLiteral("LU"), QStringLiteral("EUR")},
        {QStringLiteral("LV"), QStringLiteral("EUR")}, {QStringLiteral("MA"), QStringLiteral("MAD")},
        {QStringLiteral("MT"), QStringLiteral("EUR")}, {QStringLiteral("MX"), QStringLiteral("MXN")},
        {QStringLiteral("MY"), QStringLiteral("MYR")}, {QStringLiteral("NG"), QStringLiteral("NGN")},
        {QStringLiteral("NL"), QStringLiteral("EUR")}, {QStringLiteral("NO"), QStringLiteral("NOK")},
        {QStringLiteral("NZ"), QStringLiteral("NZD")}, {QStringLiteral("PH"), QStringLiteral("PHP")},
        {QStringLiteral("PK"), QStringLiteral("PKR")}, {QStringLiteral("PL"), QStringLiteral("PLN")},
        {QStringLiteral("PT"), QStringLiteral("EUR")}, {QStringLiteral("RO"), QStringLiteral("RON")},
        {QStringLiteral("RW"), QStringLiteral("RWF")}, {QStringLiteral("SA"), QStringLiteral("SAR")},
        {QStringLiteral("SE"), QStringLiteral("SEK")}, {QStringLiteral("SG"), QStringLiteral("SGD")},
        {QStringLiteral("SI"), QStringLiteral("EUR")}, {QStringLiteral("SK"), QStringLiteral("EUR")},
        {QStringLiteral("TH"), QStringLiteral("THB")}, {QStringLiteral("TR"), QStringLiteral("TRY")},
        {QStringLiteral("TZ"), QStringLiteral("TZS")}, {QStringLiteral("UG"), QStringLiteral("UGX")},
        {QStringLiteral("US"), QStringLiteral("USD")}, {QStringLiteral("VN"), QStringLiteral("VND")},
        {QStringLiteral("ZA"), QStringLiteral("ZAR")},
    };

    const auto fromCountry = [&byCountry](const QString &code) {
        return byCountry.value(code.trimmed().toUpper());
    };

    const QString zoneCountry = QLocale::territoryToCode(QTimeZone::systemTimeZone().territory());
    const QString fromZone = fromCountry(zoneCountry);
    if (!fromZone.isEmpty()) {
        return fromZone;
    }

    const QLocale locale = QLocale::system();
    const QString iso = locale.currencySymbol(QLocale::CurrencyIsoCode).trimmed().toUpper();
    if (iso.size() == 3) {
        return iso;
    }

    const QString fromLocale = fromCountry(QLocale::territoryToCode(locale.territory()));
    if (!fromLocale.isEmpty()) {
        return fromLocale;
    }
    return QStringLiteral("USD");
}

void DsController::setDeviceSettings(const QVariantMap &devices)
{
    const QVariantMap current = deviceSettings();
    QVariantMap next = current;
    for (auto it = devices.cbegin(); it != devices.cend(); ++it) {
        next.insert(it.key(), it.value());
    }
    const QByteArray json = QJsonDocument(QJsonObject::fromVariantMap(next)).toJson(QJsonDocument::Compact);
    setValue(QStringLiteral("devices"), QStringLiteral("string"), QString::fromUtf8(json));
}

QString DsController::baseUrl() const
{
    return m_baseUrl;
}

void DsController::setBaseUrl(const QString &newBaseUrl)
{
    if (m_baseUrl == newBaseUrl)
        return;
    m_baseUrl = newBaseUrl;
    emit baseUrlChanged();
}

QVariantMap DsController::organization() const
{
    return m_organization;
}

void DsController::setOrganization(const QVariantMap &newOrganization)
{
    m_organization = newOrganization;
    emit organizationChanged();
}

QVariantMap DsController::loggedUser() const
{
    return m_loggedUser;
}

void DsController::setLoggedUser(const QVariantMap &newLoggedUser)
{
    m_loggedUser = newLoggedUser;
    emit loggedUserChanged();
}

bool DsController::extractFileFromQRC(const QString &resourcePath, const QString &destination) {
    QFile file(resourcePath);
    if (!file.exists()) {
        qWarning() << "Resource not found:" << resourcePath;
        return false;
    }

    // Ensure the target directory exists
    QDir dir;
    dir.mkpath(QFileInfo(destination).absolutePath());

    if (file.copy(destination)) {
        qDebug() << "Extracted:" << destination;
        return true;
    } else {
        qWarning() << "Failed to extract" << resourcePath;
        return false;
    }
}

quint16 DsController::findFreePort(quint16 startPort, quint16 endPort) {
    QTcpServer server;
    for (quint16 port = startPort; port <= endPort; ++port) {
        if (server.listen(QHostAddress::Any, port)) {
            quint16 freePort = server.serverPort();
            server.close();  // Release the port
            return freePort;
        }
    }
    return 0; // No free port found
}
