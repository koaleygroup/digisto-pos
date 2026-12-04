#include "mantisbasehost.h"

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

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/router.h>

namespace digisto::mb {

MantisBaseHost::MantisBaseHost(mb::json config)
    : m_app(mb::MantisBase::create(config))
{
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

} // namespace digisto::mb
