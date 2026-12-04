#ifndef DIGISTO_MB_MANTISBASEHOST_H
#define DIGISTO_MB_MANTISBASEHOST_H

#include <QObject>
#include <QThread>
#include <memory>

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

signals:
    void isServerRunningChanged();

private:
    std::shared_ptr<mb::MantisBase> m_app;
};

} // namespace digisto::mb

#endif // DIGISTO_MB_MANTISBASEHOST_H
