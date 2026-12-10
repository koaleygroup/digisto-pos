#ifndef DIGISTO_MB_MANTISBASEHOST_H
#define DIGISTO_MB_MANTISBASEHOST_H

#include <QObject>
#include <QString>
#include <QThread>
#include <memory>

namespace mb {
class MantisBase;
}

namespace digisto::mb {

class MantisBaseHost : public QThread
{
    Q_OBJECT
public:
    Q_PROPERTY(bool isServerRunning READ isServerRunning NOTIFY isServerRunningChanged FINAL)

    explicit MantisBaseHost(const QString& baseDir, int port, bool devMode = false);
    ~MantisBaseHost() override;

    void run() override;
    /** Close the embedded server and wait for the host thread to finish. */
    void stop();
    bool isServerRunning() const;
    bool waitUntilReady(int timeoutMs = 8000, int intervalMs = 150) const;

    QString dataDir() const;
    QString baseUrl() const;

signals:
    void isServerRunningChanged();

private:
    static void applyCombinedModeEnv();

    std::shared_ptr<::mb::MantisBase> m_app;
    QString m_dataDir;
    std::string m_host;
    int m_port;
};

} // namespace digisto::mb

#endif // DIGISTO_MB_MANTISBASEHOST_H
