#ifndef APPUPDATER_H
#define APPUPDATER_H

#include <QObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QPointer>
#include <QString>
#include <QVariantMap>

class AppUpdater : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool checking READ checking NOTIFY checkingChanged FINAL)
    Q_PROPERTY(bool downloading READ downloading NOTIFY downloadingChanged FINAL)
    Q_PROPERTY(qreal downloadProgress READ downloadProgress NOTIFY downloadProgressChanged FINAL)
    Q_PROPERTY(bool updateAvailable READ updateAvailable NOTIFY updateAvailableChanged FINAL)
    Q_PROPERTY(QString currentVersion READ currentVersion CONSTANT FINAL)
    Q_PROPERTY(QString latestVersion READ latestVersion NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString latestTag READ latestTag NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString releaseUrl READ releaseUrl NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString downloadUrl READ downloadUrl NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString downloadFileName READ downloadFileName NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString releaseName READ releaseName NOTIFY latestChanged FINAL)
    Q_PROPERTY(bool latestIsPrerelease READ latestIsPrerelease NOTIFY latestChanged FINAL)
    Q_PROPERTY(bool canDownload READ canDownload NOTIFY latestChanged FINAL)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged FINAL)
    Q_PROPERTY(bool lastCheckSilent READ lastCheckSilent NOTIFY lastCheckSilentChanged FINAL)

public:
    explicit AppUpdater(QObject *parent = nullptr);

    bool checking() const { return m_checking; }
    bool downloading() const { return m_downloading; }
    qreal downloadProgress() const { return m_downloadProgress; }
    bool updateAvailable() const { return m_updateAvailable; }
    QString currentVersion() const { return m_currentVersion; }
    QString latestVersion() const { return m_latestVersion; }
    QString latestTag() const { return m_latestTag; }
    QString releaseUrl() const { return m_releaseUrl; }
    QString downloadUrl() const { return m_downloadUrl; }
    QString downloadFileName() const { return m_downloadFileName; }
    QString releaseName() const { return m_releaseName; }
    bool latestIsPrerelease() const { return m_latestIsPrerelease; }
    bool canDownload() const { return !m_downloadUrl.isEmpty(); }
    QString statusMessage() const { return m_statusMessage; }
    bool lastCheckSilent() const { return m_lastCheckSilent; }

    // Compare Digisto / GitHub tag style versions (e.g. 0.26.0 vs 0.26.0-rc.1).
    static int compareVersions(const QString &left, const QString &right);

    Q_INVOKABLE void checkForUpdates(bool includeBeta, bool silent = false);
    Q_INVOKABLE void openReleasePage() const;
    Q_INVOKABLE void downloadUpdate();
    Q_INVOKABLE void clearStatus();

signals:
    void checkingChanged();
    void downloadingChanged();
    void downloadProgressChanged();
    void updateAvailableChanged();
    void latestChanged();
    void statusMessageChanged();
    void lastCheckSilentChanged();
    void checkFinished(bool updateAvailable, bool silent);
    void downloadFinished(bool ok, const QString &pathOrError);

private slots:
    void onReleasesFinished();
    void onDownloadProgress(qint64 received, qint64 total);
    void onDownloadFinished();

private:
    void setChecking(bool value);
    void setDownloading(bool value);
    void setStatusMessage(const QString &message);
    void resetLatest();
    void applyLatest(const QVariantMap &release);
    QVariantMap pickBestRelease(const QJsonArray &releases, bool includeBeta) const;
    QVariantMap pickAppImageAsset(const QJsonArray &assets) const;
    void abortActiveReply();

    QNetworkAccessManager m_nam;
    QPointer<QNetworkReply> m_activeReply;
    QString m_currentVersion;
    QString m_latestVersion;
    QString m_latestTag;
    QString m_releaseUrl;
    QString m_downloadUrl;
    QString m_downloadFileName;
    QString m_releaseName;
    QString m_statusMessage;
    QString m_pendingDownloadPath;
    bool m_checking = false;
    bool m_downloading = false;
    bool m_updateAvailable = false;
    bool m_latestIsPrerelease = false;
    bool m_lastCheckSilent = false;
    bool m_includeBeta = false;
    qreal m_downloadProgress = 0.0;
};

#endif // APPUPDATER_H
