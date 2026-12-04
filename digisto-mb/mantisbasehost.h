#ifndef DIGISTO_MB_MANTISBASEHOST_H
#define DIGISTO_MB_MANTISBASEHOST_H

#include <QObject>
#include <QThread>
#include <memory>
#include <QString>

#include <mantisbase/core/types.h>

namespace digisto::mb {

class MantisBaseHost : public QThread
{
    Q_OBJECT
public:
    Q_PROPERTY(bool isServerRunning READ isServerRunning NOTIFY isServerRunningChanged FINAL)

    explicit MantisBaseHost(mb::json config = {});
    ~MantisBaseHost() override;

    void run() override;
    bool isServerRunning() const;
    bool waitUntilReady(int timeoutMs = 8000, int intervalMs = 150) const;

    static mb::json buildCombinedModeConfig(const QString& baseDir, int port, bool devMode = false);

signals:
    void isServerRunningChanged();

private:
    std::shared_ptr<mb::MantisBase> m_app;
    std::string m_host;
    int m_port;
};

} // namespace digisto::mb

#endif // DIGISTO_MB_MANTISBASEHOST_H
