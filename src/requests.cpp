#include "requests.h"
#include <QRegularExpression>

namespace {

QString toMantisFilterJson(const QString& rawFilter)
{
    const QString filter = rawFilter.trimmed();
    if (filter.isEmpty()) {
        return {};
    }

    // Already JSON.
    if (filter.startsWith('{')) {
        return filter;
    }

    // MantisBase list filters are equality-only JSON objects.
    // Drop PocketBase expression operators that cannot be represented.
    static const QRegularExpression unsupported(R"([~<>]|!=|>=|<=)");
    if (unsupported.match(filter).hasMatch()) {
        return {};
    }

    QJsonObject equality;
    static const QRegularExpression eqRe(R"((\w+)\s*=\s*'([^']*)')");
    auto it = eqRe.globalMatch(filter);
    while (it.hasNext()) {
        const auto m = it.next();
        equality.insert(m.captured(1), m.captured(2));
    }

    if (equality.isEmpty()) {
        return {};
    }

    return QString::fromUtf8(QJsonDocument(equality).toJson(QJsonDocument::Compact));
}

} // namespace

Requests::Requests(QObject *parent)
    : QObject{parent},
    netman(std::make_unique<QNetworkAccessManager>(this)),
    m_baseUrl(""),
    m_path(""),
    m_method("GET"),
    m_token(""),
    m_headers(QVariantMap()),
    m_body(QVariantMap()),
    m_query(QVariantMap()),
    m_running(false)  {}

QUrl Requests::buildUrl(const QString &_path) {
    QString path = _path;
    {
        // PocketBase-era compatibility rewrite into MantisBase-native endpoints.
        QRegularExpression entityRecordsPattern("^/api/collections/([^/]+)/records(?:/(.+))?$");
        QRegularExpressionMatch m = entityRecordsPattern.match(path);
        if (m.hasMatch()) {
            const QString entity = m.captured(1);
            const QString recordId = m.captured(2);
            path = QString("/api/v1/entities/%1").arg(entity);
            if (!recordId.isEmpty()) {
                path += QString("/%1").arg(recordId);
            }
        } else {
            QRegularExpression resetPattern("^/api/collections/([^/]+)/request-password-reset$");
            QRegularExpression verifyPattern("^/api/collections/([^/]+)/request-verification$");
            QRegularExpressionMatch resetMatch = resetPattern.match(path);
            QRegularExpressionMatch verifyMatch = verifyPattern.match(path);
            if (resetMatch.hasMatch()) {
                path = QString("/api/v1/auth/%1/password-reset/request").arg(resetMatch.captured(1));
            } else if (verifyMatch.hasMatch()) {
                path = QString("/api/v1/auth/%1/verify-email/request").arg(verifyMatch.captured(1));
            }
        }
    }

    QUrl url(m_baseUrl);

    if (!url.path().endsWith("/")) {
        url.setPath(url.path() + "/");
    }

    if(path.startsWith("/"))
        url.setPath(url.path() + path.mid(1));
    else
        url.setPath(url.path() + path);

    return url;
}

QVariantMap Requests::send()
{
    if(m_method.isEmpty())
    {
        QVariantMap e, d;
        e["status"] = 0;
        e["message"] = QString("Request method is not defined");
        d["data"] = e;
        d["status"] = 0;
        d["message"] = QString("Request method is not defined");
        emit error(d);

        logRequest("?", m_path, 0, d["message"].toString());

        return d;
    }

    m_running=true;
    emit runningChanged();

    // Build path URL from the base URL and the route
    QUrl url = buildUrl(m_path);

    // If there are query parameters, pass them into the URL
    if( !m_query.isEmpty() ) {
        QUrlQuery q1;

        foreach( const auto& key, m_query.keys() ) {
            QString value = m_query.value(key).toString();

            // Convert PocketBase-era query params into MantisBase-native ones.
            if (key == QLatin1String("filter")) {
                value = toMantisFilterJson(value);
                if (value.isEmpty()) {
                    continue;
                }
            } else if (key == QLatin1String("perPage") || key == QLatin1String("per_page")) {
                q1.addQueryItem(QStringLiteral("limit"), value);
                continue;
            } else if (key == QLatin1String("page") || key == QLatin1String("skipTotal")
                       || key == QLatin1String("sort") || key == QLatin1String("expand")
                       || key == QLatin1String("fields")) {
                // Not supported by MantisBase list API; ignore for now.
                continue;
            }

            q1.addQueryItem(key, value);
        }

        url.setQuery(q1);
    }

    // Create request object
    QNetworkRequest request;
    request.setUrl(url);

    // Add user headers to the request
    if(!m_headers.isEmpty()) {
        foreach(const auto &key, m_headers.keys()) {
            request.setRawHeader(key.toUtf8(), m_headers.value(key).toByteArray());
        }
    }

    // Add authorization header only when a token is present.
    if (!m_token.trimmed().isEmpty()) {
        request.setRawHeader("Authorization", QString("Bearer %1").arg(m_token).toUtf8());
    }

    QNetworkReply* reply;
    QJsonDocument doc = QJsonDocument::fromVariant(m_body);

    // If we have files to upload, lets handle it in the multipart
    if ( !m_files.isEmpty() &&
        (m_method == "POST" ||
         m_method == "PUT" ||
         m_method == "PATCH" )
        ) {
        QHttpMultiPart* multiPart = new QHttpMultiPart(QHttpMultiPart::FormDataType);

        for(const auto& key : m_body.keys()) {
            QHttpPart jsonPart;
            jsonPart.setHeader(QNetworkRequest::ContentDispositionHeader,
                               QVariant(QString("form-data; name=\"%1\"").arg(key)));

            // auto ba = convertJsonValueToByteArray(bodyJson.value(key));
            jsonPart.setBody(m_body.value(key).toByteArray());
            multiPart->append(jsonPart);
        }

        // Add files to multipart
        foreach ( const auto& key, m_files.keys() ) {
            // TODO check on multiple file issue

            QFile* file = new QFile(m_files.value(key).toString());
            QString fileName = QFileInfo(file->fileName()).fileName();

            if(!file->exists()) {
                QVariantMap e, d;
                e["status"] = 0;
                e["message"] = QString("File '%1' does not exist").arg(fileName);
                d["data"] = e;
                d["status"] = 0;
                d["message"] = QString("File '%1' does not exist").arg(fileName);

                m_running=false;
                emit runningChanged();
                emit error(d);
                logRequest(m_method, request.url().toString(), 0, d["message"].toString());
                return d;
            }

            if (!file->open(QIODevice::ReadOnly)) {
                QVariantMap d, e;
                e["status"] = 0;
                e["message"] = QString("Could not open '%1' for reading").arg(fileName);
                d["data"] = e;
                d["status"] = 0;
                d["message"] = QString("Could not open '%1' for reading").arg(fileName);

                m_running=false;
                emit runningChanged();
                emit error(d);
                logRequest(m_method, request.url().toString(), 0, d["message"].toString());
                return d;
            }

            QMimeDatabase mimeDatabase;
            QMimeType mimeType = mimeDatabase.mimeTypeForFile(file->fileName());
            QString mimeTypeName = mimeType.name(); // This holds the MIME type (e.g., "image/jpeg")

            QHttpPart filePart;
            filePart.setHeader(QNetworkRequest::ContentTypeHeader, QVariant(mimeTypeName));
            filePart.setHeader(QNetworkRequest::ContentDispositionHeader,
                               QVariant(QString("form-data; name=\"%1\"; filename=\"%2\"").arg(key, fileName)));
            filePart.setBodyDevice(file);
            file->setParent(multiPart); // We set the parent to ensure file is deleted with multiPart
            multiPart->append(filePart);
        }

        if (m_method == "POST") {
            reply = netman->post(request, multiPart);
        }

        else if (m_method == "PUT") {
            reply = netman->put(request, multiPart);
        }

        else {
            reply = netman->sendCustomRequest(request, "PATCH", multiPart);
        }

        multiPart->setParent(reply); // Ensure multiPart is deleted with reply
    }

    else {
        request.setRawHeader("Content-Type", "application/json");

        if(m_method == "GET") {
            reply = netman->get(request);
        }

        else if(m_method == "POST") {
            reply = netman->post(request, doc.toJson());
        }

        else if(m_method == "PATCH" ) {
            reply = netman->sendCustomRequest(request, "PATCH", doc.toJson());
        }

        else if(m_method == "PUT") {
            reply = netman->put(request, doc.toJson());
        }

        else if(m_method == "DELETE") {
            reply = netman->deleteResource(request);
        }

        else {
            QVariantMap d, e;
            e["status"] = 0;
            e["message"] = QString("Unhandled method '%1'").arg(m_method);
            d["data"] = e;
            d["status"] = 0;
            d["message"] = QString("Unhandled method '%1'").arg(m_method);

            m_running=false;
            emit runningChanged();
            emit error(d);
            logRequest(m_method, request.url().toString(), 0, d["message"].toString());
            return d;
        }
    }

    QEventLoop wait_loop;
    connect(reply, &QNetworkReply::finished, &wait_loop, &QEventLoop::quit);
    wait_loop.exec();

    int statusCode = reply->attribute(QNetworkRequest::HttpStatusCodeAttribute).toInt();
    const QJsonObject body = QJsonDocument::fromJson(reply->readAll()).object();

    QJsonObject responseObject;
    // Unwrap MantisBase envelope `{status,data,error}` so QML can use `res.data.*`.
    if (body.contains(QLatin1String("data")) && body.contains(QLatin1String("status"))) {
        statusCode = body.value(QLatin1String("status")).toInt(statusCode);
        responseObject.insert(QLatin1String("status"), statusCode);
        responseObject.insert(QLatin1String("data"), body.value(QLatin1String("data")));
        if (body.contains(QLatin1String("error"))) {
            responseObject.insert(QLatin1String("error"), body.value(QLatin1String("error")));
        }
    } else {
        responseObject.insert(QLatin1String("status"), statusCode);
        responseObject.insert(QLatin1String("data"), body);
    }

    if (reply->error() != QNetworkReply::NoError && !responseObject.contains(QLatin1String("error"))) {
        responseObject.insert(QLatin1String("error"), reply->errorString());
    }

    // Compatibility aliases for PocketBase-era list metadata expected by QML.
    if (responseObject.value(QLatin1String("data")).isObject()) {
        QJsonObject dataObj = responseObject.value(QLatin1String("data")).toObject();
        if (dataObj.contains(QLatin1String("items")) && !dataObj.contains(QLatin1String("page"))) {
            const int itemsCount = dataObj.value(QLatin1String("items_count")).toInt(
                dataObj.value(QLatin1String("items")).toArray().size());
            dataObj.insert(QLatin1String("page"), 1);
            dataObj.insert(QLatin1String("totalItems"), itemsCount);
            dataObj.insert(QLatin1String("totalPages"), 1);
            responseObject.insert(QLatin1String("data"), dataObj);
        }
    }

    if( statusCode >= 400 || statusCode < 200 ) {
        auto err = responseObject.toVariantMap();
        emit error(err);
        qDebug() << responseObject;
        QString msg = err["message"].toString() != "" ? err["message"].toString() :
                          err["error"].toString() != "" ? err["error"].toString() :
                          "Something went wrong!";
        logRequest(m_method, request.url().toString(), statusCode, msg);
    } else {
        emit success(responseObject.toVariantMap());
        logRequest(m_method, request.url().toString(), statusCode);
    }

    m_running=false;
    emit runningChanged();
    return responseObject.toVariantMap();
}

bool Requests::abort()
{
    // TODO implement request abort
    return true;
}

void Requests::clear()
{
    // m_path.clear();
    // m_method="GET";
    m_headers.clear();
    m_body.clear();
    m_files.clear();
    m_query.clear();
    abort();

    // emit pathChanged();
    // emit methodChanged();
    emit headersChanged();
    emit bodyChanged();
    emit filesChanged();
    emit queryChanged();
}

void Requests::logRequest(const QString &method, const QString &endpoint, const int &statusCode, const QString& msg)
{
    auto pad = [&](QString val, int width=-1) -> QString {
        if(width == -1 || val.size() >= width) return val;

        for(int i=0; i<(width - val.size()); i++) {
            val += " ";
        }

        return val;
    };

    qDebug() << QString("/%1 %2 %3")
                    .arg(pad(method, 6),
                         pad(QString::number(statusCode), 4),
                         endpoint);

    if(msg!="")
        qDebug() << "            > " << msg;
}

QByteArray Requests::convertJsonValueToByteArray(const QJsonValue &value) {
    QByteArray byteArray;

    switch (value.type()) {
    case QJsonValue::Bool:
        byteArray = value.toBool() ? "true" : "false";
        break;
    case QJsonValue::Double:
        byteArray = QByteArray::number(value.toDouble());
        break;
    case QJsonValue::String:
        byteArray = value.toString().toUtf8();
        break;
    case QJsonValue::Array: {
        QJsonDocument doc(value.toArray());
        byteArray = doc.toJson(QJsonDocument::Compact);
        break;
    }
    case QJsonValue::Object: {
        QJsonDocument doc(value.toObject());
        byteArray = doc.toJson(QJsonDocument::Compact);
        break;
    }
    case QJsonValue::Null:
    case QJsonValue::Undefined:
        byteArray = "null";
        break;
    }

    return byteArray;
}

QJsonValue Requests::variantToJson(const QVariant &variant) {
    if (variant.typeId() == QMetaType::QVariantMap) {
        QJsonObject obj;
        auto map = variant.toMap();

        foreach (const auto& key, map.keys()) {
            obj.insert(key, variantToJson(map.value(key)));
        }

        return obj;
    }

    else if (variant.typeId() == QMetaType::QVariantList) {
        QJsonArray array;
        for (const QVariant &value : variant.toList()) {
            array.append(variantToJson(value));
        }
        return array;
    }

    else {
        // For simple types, directly convert
        return QJsonValue::fromVariant(variant);
    }
}
