#include "appupdater.h"
#include "config.hpp"

#include <QDesktopServices>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkRequest>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QUrl>
#include <QVersionNumber>
#include <QtGlobal>

namespace {

constexpr auto kReleasesUrl =
    "https://api.github.com/repos/codeartstudios/digisto-app/releases?per_page=30";
constexpr auto kUserAgent = "Digisto-POS-Updater";

QString stripVersionPrefix(QString value)
{
    value = value.trimmed();
    if (value.startsWith(QLatin1Char('v'), Qt::CaseInsensitive))
        value = value.mid(1);
    return value.trimmed();
}

bool looksLikePrerelease(const QString &versionOrTag)
{
    static const QRegularExpression re(
        QStringLiteral("(?:^|[._-])(alpha|beta|rc|pre|preview|dev)\\d*(?:[._-]|$)"),
        QRegularExpression::CaseInsensitiveOption);
    return re.match(stripVersionPrefix(versionOrTag)).hasMatch();
}

struct VersionParts {
    QVersionNumber numeric;
    QStringList prerelease;
    bool valid = false;
};

VersionParts parseVersion(const QString &raw)
{
    VersionParts parts;
    const QString version = stripVersionPrefix(raw);
    if (version.isEmpty())
        return parts;

    const int dash = version.indexOf(QLatin1Char('-'));
    const QString core = dash >= 0 ? version.left(dash) : version;
    const QString pre = dash >= 0 ? version.mid(dash + 1) : QString();

    qsizetype suffixIndex = -1;
    parts.numeric = QVersionNumber::fromString(core, &suffixIndex);
    if (parts.numeric.isNull())
        return parts;

    parts.valid = true;
    if (!pre.isEmpty()) {
        const auto chunks = pre.split(QRegularExpression(QStringLiteral("[._-]")),
                                      Qt::SkipEmptyParts);
        for (const QString &chunk : chunks)
            parts.prerelease.append(chunk.toLower());
    }
    return parts;
}

int comparePrereleaseIds(const QString &left, const QString &right)
{
    bool leftNum = false;
    bool rightNum = false;
    const int l = left.toInt(&leftNum);
    const int r = right.toInt(&rightNum);
    if (leftNum && rightNum) {
        if (l < r)
            return -1;
        if (l > r)
            return 1;
        return 0;
    }
    if (leftNum)
        return -1;
    if (rightNum)
        return 1;
    if (left < right)
        return -1;
    if (left > right)
        return 1;
    return 0;
}

} // namespace

AppUpdater::AppUpdater(QObject *parent)
    : QObject(parent)
    , m_currentVersion(QString::fromUtf8(getVersionString()))
{
}

int AppUpdater::compareVersions(const QString &left, const QString &right)
{
    const VersionParts a = parseVersion(left);
    const VersionParts b = parseVersion(right);
    if (!a.valid && !b.valid)
        return 0;
    if (!a.valid)
        return -1;
    if (!b.valid)
        return 1;

    const int core = QVersionNumber::compare(a.numeric, b.numeric);
    if (core != 0)
        return core;

    // A release without a prerelease label is newer than one with the same core.
    if (a.prerelease.isEmpty() && b.prerelease.isEmpty())
        return 0;
    if (a.prerelease.isEmpty())
        return 1;
    if (b.prerelease.isEmpty())
        return -1;

    const int n = qMin(a.prerelease.size(), b.prerelease.size());
    for (int i = 0; i < n; ++i) {
        const int cmp = comparePrereleaseIds(a.prerelease.at(i), b.prerelease.at(i));
        if (cmp != 0)
            return cmp;
    }
    if (a.prerelease.size() < b.prerelease.size())
        return -1;
    if (a.prerelease.size() > b.prerelease.size())
        return 1;
    return 0;
}

void AppUpdater::checkForUpdates(bool includeBeta, bool silent)
{
    if (m_checking || m_downloading)
        return;

    m_includeBeta = includeBeta;
    if (m_lastCheckSilent != silent) {
        m_lastCheckSilent = silent;
        emit lastCheckSilentChanged();
    }

    abortActiveReply();
    resetLatest();
    setChecking(true);
    setStatusMessage(silent ? QString() : tr("Checking for updates…"));

    QNetworkRequest request{QUrl(QString::fromLatin1(kReleasesUrl))};
    request.setHeader(QNetworkRequest::UserAgentHeader, QString::fromLatin1(kUserAgent));
    request.setRawHeader("Accept", "application/vnd.github+json");
    request.setTransferTimeout(20000);

    m_activeReply = m_nam.get(request);
    connect(m_activeReply, &QNetworkReply::finished, this, &AppUpdater::onReleasesFinished);
}

void AppUpdater::openReleasePage() const
{
    const QString url = m_releaseUrl.isEmpty()
                            ? QStringLiteral("https://github.com/codeartstudios/digisto-app/releases")
                            : m_releaseUrl;
    QDesktopServices::openUrl(QUrl(url));
}

void AppUpdater::downloadUpdate()
{
    if (m_downloadUrl.isEmpty() || m_checking || m_downloading)
        return;

    const QString downloads = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    if (downloads.isEmpty()) {
        setStatusMessage(tr("Could not find a Downloads folder."));
        emit downloadFinished(false, m_statusMessage);
        return;
    }

    const QString fileName = m_downloadFileName.isEmpty()
                                 ? QStringLiteral("Digisto-POS-update.AppImage")
                                 : m_downloadFileName;
    m_pendingDownloadPath = downloads + QLatin1Char('/') + fileName;

    abortActiveReply();
    setDownloading(true);
    m_downloadProgress = 0.0;
    emit downloadProgressChanged();
    setStatusMessage(tr("Downloading %1…").arg(fileName));

    QNetworkRequest request{QUrl(m_downloadUrl)};
    request.setHeader(QNetworkRequest::UserAgentHeader, QString::fromLatin1(kUserAgent));
    request.setAttribute(QNetworkRequest::RedirectPolicyAttribute,
                         QNetworkRequest::NoLessSafeRedirectPolicy);
    request.setTransferTimeout(0);

    m_activeReply = m_nam.get(request);
    connect(m_activeReply, &QNetworkReply::downloadProgress,
            this, &AppUpdater::onDownloadProgress);
    connect(m_activeReply, &QNetworkReply::finished,
            this, &AppUpdater::onDownloadFinished);
}

void AppUpdater::clearStatus()
{
    setStatusMessage(QString());
}

void AppUpdater::onReleasesFinished()
{
    QNetworkReply *reply = qobject_cast<QNetworkReply *>(sender());
    if (!reply)
        return;

    reply->deleteLater();
    if (m_activeReply == reply)
        m_activeReply.clear();

    setChecking(false);

    if (reply->error() != QNetworkReply::NoError) {
        setStatusMessage(tr("Could not check for updates: %1").arg(reply->errorString()));
        emit checkFinished(false, m_lastCheckSilent);
        return;
    }

    const QJsonDocument doc = QJsonDocument::fromJson(reply->readAll());
    if (!doc.isArray()) {
        setStatusMessage(tr("Unexpected response from the update server."));
        emit checkFinished(false, m_lastCheckSilent);
        return;
    }

    const QVariantMap best = pickBestRelease(doc.array(), m_includeBeta);
    if (best.isEmpty()) {
        setStatusMessage(tr("No published releases were found."));
        emit checkFinished(false, m_lastCheckSilent);
        return;
    }

    applyLatest(best);
    const bool newer = compareVersions(m_latestVersion, m_currentVersion) > 0;
    if (m_updateAvailable != newer) {
        m_updateAvailable = newer;
        emit updateAvailableChanged();
    }

    if (newer) {
        setStatusMessage(tr("Version %1 is available.").arg(m_latestVersion));
    } else {
        setStatusMessage(tr("You are on the latest version (%1).").arg(m_currentVersion));
    }

    emit checkFinished(newer, m_lastCheckSilent);
}

void AppUpdater::onDownloadProgress(qint64 received, qint64 total)
{
    if (total > 0)
        m_downloadProgress = static_cast<qreal>(received) / static_cast<qreal>(total);
    else
        m_downloadProgress = 0.0;
    emit downloadProgressChanged();
}

void AppUpdater::onDownloadFinished()
{
    QNetworkReply *reply = qobject_cast<QNetworkReply *>(sender());
    if (!reply)
        return;

    reply->deleteLater();
    if (m_activeReply == reply)
        m_activeReply.clear();

    setDownloading(false);

    if (reply->error() != QNetworkReply::NoError) {
        const QString error = reply->errorString();
        setStatusMessage(tr("Download failed: %1").arg(error));
        emit downloadFinished(false, error);
        return;
    }

    QFile out(m_pendingDownloadPath);
    if (!out.open(QIODevice::WriteOnly | QIODevice::Truncate)) {
        const QString error = out.errorString();
        setStatusMessage(tr("Could not save the download: %1").arg(error));
        emit downloadFinished(false, error);
        return;
    }

    out.write(reply->readAll());
    out.close();

#ifdef Q_OS_UNIX
    out.setPermissions(out.permissions()
                       | QFileDevice::ExeOwner
                       | QFileDevice::ExeUser
                       | QFileDevice::ExeGroup
                       | QFileDevice::ExeOther);
#endif

    m_downloadProgress = 1.0;
    emit downloadProgressChanged();
    setStatusMessage(tr("Downloaded to %1").arg(m_pendingDownloadPath));
    emit downloadFinished(true, m_pendingDownloadPath);
}

void AppUpdater::setChecking(bool value)
{
    if (m_checking == value)
        return;
    m_checking = value;
    emit checkingChanged();
}

void AppUpdater::setDownloading(bool value)
{
    if (m_downloading == value)
        return;
    m_downloading = value;
    emit downloadingChanged();
}

void AppUpdater::setStatusMessage(const QString &message)
{
    if (m_statusMessage == message)
        return;
    m_statusMessage = message;
    emit statusMessageChanged();
}

void AppUpdater::resetLatest()
{
    const bool hadUpdate = m_updateAvailable;
    m_latestVersion.clear();
    m_latestTag.clear();
    m_releaseUrl.clear();
    m_downloadUrl.clear();
    m_downloadFileName.clear();
    m_releaseName.clear();
    m_latestIsPrerelease = false;
    m_updateAvailable = false;
    emit latestChanged();
    if (hadUpdate)
        emit updateAvailableChanged();
}

void AppUpdater::applyLatest(const QVariantMap &release)
{
    m_latestTag = release.value(QStringLiteral("tag")).toString();
    m_latestVersion = release.value(QStringLiteral("version")).toString();
    m_releaseUrl = release.value(QStringLiteral("htmlUrl")).toString();
    m_releaseName = release.value(QStringLiteral("name")).toString();
    m_latestIsPrerelease = release.value(QStringLiteral("prerelease")).toBool();
    m_downloadUrl = release.value(QStringLiteral("downloadUrl")).toString();
    m_downloadFileName = release.value(QStringLiteral("downloadFileName")).toString();
    emit latestChanged();
}

QVariantMap AppUpdater::pickBestRelease(const QJsonArray &releases, bool includeBeta) const
{
    QVariantMap best;
    QString bestVersion;

    for (const QJsonValue &value : releases) {
        if (!value.isObject())
            continue;
        const QJsonObject obj = value.toObject();
        if (obj.value(QStringLiteral("draft")).toBool())
            continue;

        const bool prerelease = obj.value(QStringLiteral("prerelease")).toBool()
                                || looksLikePrerelease(obj.value(QStringLiteral("tag_name")).toString());
        if (prerelease && !includeBeta)
            continue;

        const QString tag = obj.value(QStringLiteral("tag_name")).toString();
        const QString version = stripVersionPrefix(tag);
        if (version.isEmpty())
            continue;

        if (!bestVersion.isEmpty() && compareVersions(version, bestVersion) <= 0)
            continue;

        QVariantMap asset = pickAppImageAsset(obj.value(QStringLiteral("assets")).toArray());
        best = {
            {QStringLiteral("tag"), tag},
            {QStringLiteral("version"), version},
            {QStringLiteral("htmlUrl"), obj.value(QStringLiteral("html_url")).toString()},
            {QStringLiteral("name"), obj.value(QStringLiteral("name")).toString()},
            {QStringLiteral("prerelease"), prerelease},
            {QStringLiteral("downloadUrl"), asset.value(QStringLiteral("url")).toString()},
            {QStringLiteral("downloadFileName"), asset.value(QStringLiteral("name")).toString()},
        };
        bestVersion = version;
    }

    return best;
}

QVariantMap AppUpdater::pickAppImageAsset(const QJsonArray &assets) const
{
    QVariantMap chosen;
#if defined(Q_OS_LINUX) && !defined(Q_OS_ANDROID)
    for (const QJsonValue &value : assets) {
        if (!value.isObject())
            continue;
        const QJsonObject obj = value.toObject();
        const QString name = obj.value(QStringLiteral("name")).toString();
        if (!name.endsWith(QStringLiteral(".AppImage"), Qt::CaseInsensitive))
            continue;
        // Prefer the x86_64 package name used by packaging/make-appimage.sh.
        const bool preferred = name.contains(QStringLiteral("x86_64"), Qt::CaseInsensitive)
                               || name.contains(QStringLiteral("Digisto-POS"), Qt::CaseInsensitive);
        if (chosen.isEmpty() || preferred) {
            chosen = {
                {QStringLiteral("name"), name},
                {QStringLiteral("url"), obj.value(QStringLiteral("browser_download_url")).toString()},
            };
            if (preferred)
                break;
        }
    }
#else
    Q_UNUSED(assets);
#endif
    return chosen;
}

void AppUpdater::abortActiveReply()
{
    if (!m_activeReply)
        return;
    m_activeReply->disconnect(this);
    m_activeReply->abort();
    m_activeReply->deleteLater();
    m_activeReply.clear();
}
