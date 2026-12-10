#ifndef DSCONTROLLER_H
#define DSCONTROLLER_H

#include <QObject>
#include <QGuiApplication>
#include <QSettings>
#include <QVariantMap>
#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QFile>
#include <memory>
#include <QSysInfo>
#include <QCryptographicHash>
#include <QDir>
#include <QFileInfo>
#include <QTcpServer>
#include <QHostAddress>

#include "mantisbasehost.h"

class DsController : public QObject
{
    Q_OBJECT
public:
    explicit DsController(QObject *parent = nullptr);
    ~DsController();

    Q_PROPERTY(QString digistoBaseDir MEMBER m_digistoBaseDir NOTIFY digistoBaseDirChanged FINAL)

    // Bool if user has logged in
    Q_PROPERTY(bool isLoggedIn MEMBER m_isLoggedIn NOTIFY isLoggedInChanged FINAL)

    // Domains
    Q_PROPERTY(QString baseUrl READ baseUrl WRITE setBaseUrl NOTIFY baseUrlChanged FINAL)

    // Application Theme
    Q_PROPERTY(bool isDarkTheme MEMBER m_isDarkTheme NOTIFY isDarkThemeChanged FINAL)
    Q_PROPERTY(bool startWindowMaximized MEMBER m_startWindowMaximized NOTIFY startWindowMaximizedChanged FINAL)
    Q_PROPERTY(bool systemWindowBorder MEMBER m_systemWindowBorder NOTIFY systemWindowBorderChanged FINAL)
    Q_PROPERTY(bool checkUpdatesOnBoot MEMBER m_checkUpdatesOnBoot NOTIFY checkUpdatesOnBootChanged FINAL)
    Q_PROPERTY(bool includeBetaUpdates MEMBER m_includeBetaUpdates NOTIFY includeBetaUpdatesChanged FINAL)

    // Platform properties
    Q_PROPERTY(QString encryptionKey MEMBER m_encryptionKey NOTIFY encryptionKeyChanged FINAL)
    Q_PROPERTY(QString encryptionSalt MEMBER m_encryptionSalt NOTIFY encryptionSaltChanged FINAL)
    Q_PROPERTY(QString platform MEMBER m_platform NOTIFY platformChanged FINAL)

    // Application specific global apps
    Q_PROPERTY(QString workspaceId MEMBER m_workspaceId NOTIFY workspaceIdChanged FINAL)
    Q_PROPERTY(QVariantMap loggedUser READ loggedUser WRITE setLoggedUser NOTIFY loggedUserChanged FINAL)
    Q_PROPERTY(QString token MEMBER m_token NOTIFY tokenChanged FINAL)
    Q_PROPERTY(QVariantMap organization READ organization WRITE setOrganization NOTIFY organizationChanged FINAL)

    // Local business profile used on receipts / exports (independent of org onboarding).
    Q_PROPERTY(QVariantMap businessProfile READ businessProfile WRITE setBusinessProfile NOTIFY businessProfileChanged FINAL)

    // ------------------------------------------ //
    //          DsController Invokables           //
    // ------------------------------------------ //

    // Invoke this function to emit the open drawer
    // signal. This is intended to open the cash drawer
    // if any is connected/confirgured.
    Q_INVOKABLE void emitOpenCashDrawer();

    // Set new value to be stored
    Q_INVOKABLE void setValue(QString key, QString category, QVariant value);
    Q_INVOKABLE void setValueJSON(QString key, QString category, QVariantMap value);

    // Fetches a saved value
    Q_INVOKABLE QVariant getValue(QString key, QString category);

    // Encrypt/decrypt data
    Q_INVOKABLE QString encrypt(QString data);
    Q_INVOKABLE QString decrypt(QString data);

    // Validate the token, if structure is okay and within time limits
    // this does not validate online
    Q_INVOKABLE bool validateToken(const QString& token) const;
    Q_INVOKABLE bool validateToken() const;

    // Base64 Operations (to/fro)
    Q_INVOKABLE QString toBase64(const QString &data);
    Q_INVOKABLE QString fromBase64(const QString &base64Data);

    // Enabled payment method ids. Prefer paymentMethods() for names and setup.
    Q_INVOKABLE QStringList allowedPaymentModeIds() const;
    Q_INVOKABLE void setAllowedPaymentModeIds(const QStringList &ids);

    // Configured methods: id, kind, name, enabled, config. Kinds are cash, mobile,
    // card, online, cheque, credit, voucher, and other. Several methods may share a kind.
    Q_INVOKABLE QVariantList paymentMethods() const;
    Q_INVOKABLE void setPaymentMethods(const QVariantList &methods);

    // Local till hardware: printer, scanners, card terminals, and the cash drawer.
    Q_INVOKABLE QVariantMap deviceSettings() const;
    Q_INVOKABLE void setDeviceSettings(const QVariantMap &devices);

    // ISO currency from the system time zone, then the OS locale.
    Q_INVOKABLE QString suggestedCurrencyCode() const;

    // Copy a picked logo into app data and return the local file path (empty on failure).
    Q_INVOKABLE QString importBusinessLogo(const QString &sourcePath);

    // Read a stock workbook. Returns {ok, fileName, errors, rows}.
    Q_INVOKABLE QVariantMap parseStockImport(const QString &filePath);

    // Copy the sample workbook to Documents/Digisto and return that path.
    Q_INVOKABLE QString saveStockImportSample();

    // Open the folder that contains a saved export. Returns false if the folder cannot be shown.
    Q_INVOKABLE bool openContainingFolder(const QString &filePath);

    // Business profile with name fallbacks for receipts / exports.
    Q_INVOKABLE QVariantMap resolvedBusinessProfile() const;

    QString baseUrl() const;
    void setBaseUrl(const QString &newBaseUrl);

    QVariantMap organization() const;
    void setOrganization(const QVariantMap &newOrganization);

    QVariantMap businessProfile() const;
    void setBusinessProfile(const QVariantMap &profile);

    QVariantMap loggedUser() const;
    void setLoggedUser(const QVariantMap &newLoggedUser);

public:
    bool extractFileFromQRC(const QString &resourcePath, const QString &destination);

    quint16 findFreePort(quint16 startPort = 10500, quint16 endPort = 65535);

public slots:
    void onTokenChanged();
    void onOrganizationChanged();

signals:
    void encryptionKeyChanged();
    void encryptionSaltChanged();
    void platformChanged();

    void workspaceIdChanged();

    void openCashDrawer();

    void loggedUserChanged();

    void tokenChanged();

    void organizationChanged();

    void businessProfileChanged();

    void isDarkThemeChanged();

    void startWindowMaximizedChanged();

    void systemWindowBorderChanged();

    void checkUpdatesOnBootChanged();

    void includeBetaUpdatesChanged();

    void baseUrlChanged();

    void isLoggedInChanged();

    void digistoBaseDirChanged();

private:
    // -------------------------------- |
    //  METHODS
    // -------------------------------- |
    QByteArray base64UrlDecode(const QString& base64Url) const;
    QStringList legacyPaymentModeIds() const;
    QVariantList readStoredPaymentMethods() const;


    // -------------------------------- |
    //  Class Member Variables
    // -------------------------------- |
    bool m_isDarkTheme;
    bool m_startWindowMaximized;
    bool m_systemWindowBorder;
    bool m_checkUpdatesOnBoot;
    bool m_includeBetaUpdates;
    std::shared_ptr<QSettings> settings;
    QString m_encryptionKey;
    QString m_encryptionSalt;
    QString m_platform;
    QString m_workspaceId;
    QVariantMap m_loggedUser;
    QString m_token;
    QVariantMap m_organization;
    QVariantMap m_businessProfile;
    QString m_baseUrl;
    bool m_isLoggedIn;
    digisto::mb::MantisBaseHost* mbWorker;
    QString m_digistoBaseDir;
};

#endif // DSCONTROLLER_H
