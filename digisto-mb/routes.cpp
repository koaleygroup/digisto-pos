#include "routes.h"

#include <QDateTime>
#include <QString>

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/http.h>
#include <mantisbase/core/middlewares.h>

namespace digisto::mb {

namespace {

std::string authOrg(const ::mb::json& auth)
{
    if (auth.contains("organization") && auth["organization"].is_string()) {
        return auth["organization"].get<std::string>();
    }
    if (auth.contains("user") && auth["user"].is_object()) {
        const auto& user = auth["user"];
        if (user.contains("organization") && user["organization"].is_string()) {
            return user["organization"].get<std::string>();
        }
    }
    return "";
}

std::string authUserId(const ::mb::json& auth)
{
    if (auth.contains("id") && auth["id"].is_string()) {
        return auth["id"].get<std::string>();
    }
    if (auth.contains("user") && auth["user"].is_object()
        && auth["user"].contains("id") && auth["user"]["id"].is_string()) {
        return auth["user"]["id"].get<std::string>();
    }
    return "";
}

bool inWindow(const std::string& createdAt, const QString& fromInclusive, const QString& toExclusive)
{
    const auto dt = QDateTime::fromString(QString::fromStdString(createdAt), Qt::ISODate);
    if (!dt.isValid()) {
        return false;
    }

    const auto from = QDateTime::fromString(fromInclusive, Qt::ISODate);
    if (from.isValid() && dt < from) {
        return false;
    }

    const auto to = QDateTime::fromString(toExclusive, Qt::ISODate);
    if (to.isValid()) {
        if (dt >= to) {
            return false;
        }
    }

    return true;
}

} // namespace

void registerDigistoRoutes(::mb::MantisBase& app)
{
    auto& router = app.router();

    router.Post("/fn/checkout", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto body = req.jsonBody();
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string tellerId = authUserId(auth);
        const auto products = body.value("products", ::mb::json::array());
        const double totals = body.value("totals", 0.0);

        auto salesData = ::mb::json{
            {"totals", totals},
            {"payments", body.value("payments", ::mb::json::object())},
            {"teller", tellerId},
            {"discount", 0},
            {"profit", 0}
        };
        if (!org.empty()) {
            salesData["organization"] = org;
        }

        auto salesRecord = req.mbApp().entity("sales").create(salesData);

        auto salesItemsData = ::mb::json{
            {"sales_id", salesRecord["id"]},
            {"products", products}
        };
        if (!org.empty()) {
            salesItemsData["organization"] = org;
        }
        req.mbApp().entity("sale_items").create(salesItemsData);

        for (const auto& item : products) {
            const std::string productId = item.value("id", "");
            if (productId.empty()) {
                continue;
            }

            const auto product = req.mbApp().entity("product").read(productId);
            if (!product.has_value()) {
                continue;
            }

            const int qty = item.value("quantity", 0);
            const int stock = product.value().value("stock", 0);
            req.mbApp().entity("product").update(productId, {{"stock", stock - qty}});
        }

        res.sendJSON(200, salesRecord);
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/create-supply", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto body = req.jsonBody();
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string tellerId = authUserId(auth);
        const auto products = body.value("products", ::mb::json::array());

        auto supplyData = ::mb::json{
            {"amount", body.value("amount", 0.0)},
            {"products", products},
            {"supplier", body.value("supplier", "")},
            {"teller", tellerId}
        };
        if (!org.empty()) {
            supplyData["organization"] = org;
        }

        const auto supplyRecord = req.mbApp().entity("supply").create(supplyData);

        for (const auto& item : products) {
            const std::string productId = item.value("id", "");
            if (productId.empty()) {
                continue;
            }

            const auto product = req.mbApp().entity("product").read(productId);
            if (!product.has_value()) {
                continue;
            }

            const int qty = item.value("quantity", 0);
            const int stock = product.value().value("stock", 0);
            req.mbApp().entity("product").update(productId, {{"stock", stock + qty}});
        }

        res.sendJSON(200, {
            {"message", "Supply record created"},
            {"data", supplyRecord}
        });
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/dashboard/total-sales", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const QString oldStart = QString::fromStdString(req.queryParamValue("old_start")).trimmed();
        const QString newStart = QString::fromStdString(req.queryParamValue("new_start")).trimmed();

        auto rows = req.mbApp().entity("sales").list();
        double oldValue = 0;
        double newValue = 0;
        for (const auto& row : rows) {
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }

            const auto created = row.value("created", "");
            const double totals = row.value("totals", 0.0);
            if (inWindow(created, oldStart, newStart)) {
                oldValue += totals;
            }
            if (inWindow(created, newStart, "")) {
                newValue += totals;
            }
        }

        res.sendJSON(200, {{"value", newValue}, {"old_value", oldValue}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/dashboard/completed-sales", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const QString oldStart = QString::fromStdString(req.queryParamValue("old_start")).trimmed();
        const QString newStart = QString::fromStdString(req.queryParamValue("new_start")).trimmed();

        auto rows = req.mbApp().entity("sales").list();
        int oldCount = 0;
        int newCount = 0;
        for (const auto& row : rows) {
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }

            const auto created = row.value("created", "");
            if (inWindow(created, oldStart, newStart)) {
                oldCount++;
            }
            if (inWindow(created, newStart, "")) {
                newCount++;
            }
        }

        res.sendJSON(200, {{"value", newCount}, {"old_value", oldCount}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/dashboard/stock-status", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);

        auto rows = req.mbApp().entity("product").list();
        int totalCount = 0;
        int zeroCount = 0;
        for (const auto& row : rows) {
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }
            totalCount++;
            if (row.value("stock", 0) <= 0) {
                zeroCount++;
            }
        }

        res.sendJSON(200, {{"total_count", totalCount}, {"zero_count", zeroCount}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/dashboard/low-stock", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const int threshold = QString::fromStdString(req.queryParamValue("threshold")).toInt();

        auto rows = req.mbApp().entity("product").list();
        int count = 0;
        for (const auto& row : rows) {
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }
            if (row.value("stock", 0) <= threshold) {
                count++;
            }
        }

        res.sendJSON(200, {{"value", count}});
    }, {::mb::requireEntityAuth("tellers")});
}

} // namespace digisto::mb
