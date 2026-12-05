#include "routes.h"

#include <QDateTime>
#include <QString>

#include <algorithm>
#include <map>
#include <string>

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
        const auto payments = body.value("payments", ::mb::json::object());
        const double totals = body.value("totals", 0.0);

        // Validate credit payment against an approved creditor before creating the sale.
        std::string creditCreditorId;
        std::string creditCreditorName;
        double creditAmount = 0.0;
        if (payments.contains("credit") && payments["credit"].is_object()) {
            const auto& creditPay = payments["credit"];
            creditAmount = creditPay.value("amount", 0.0);
            if (creditAmount > 0.0) {
                const auto data = creditPay.value("data", ::mb::json::object());
                creditCreditorId = data.value("creditor_id", "");
                creditCreditorName = data.value("creditor_name", "");
                if (creditCreditorId.empty()) {
                    res.sendJSON(400, {{"message", "Credit payment requires an approved creditor"}});
                    return;
                }

                const auto creditor = req.mbApp().entity("creditors").read(creditCreditorId);
                if (!creditor.has_value()) {
                    res.sendJSON(400, {{"message", "Selected creditor was not found"}});
                    return;
                }
                if (!creditor.value().value("approved", false)) {
                    res.sendJSON(400, {{"message", "Creditor is not approved for credit sales"}});
                    return;
                }
                if (creditCreditorName.empty()) {
                    creditCreditorName = creditor.value().value("name", "");
                }
            }
        }

        auto salesData = ::mb::json{
            {"totals", totals},
            {"payments", payments},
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

        // Record credit ledger entry and bump outstanding balance.
        if (creditAmount > 0.0 && !creditCreditorId.empty()) {
            const auto creditor = req.mbApp().entity("creditors").read(creditCreditorId);
            const double previousBalance = creditor.has_value()
                    ? creditor.value().value("balance", 0.0)
                    : 0.0;
            const double balanceAfter = previousBalance + creditAmount;

            auto ledger = ::mb::json{
                {"creditor_id", creditCreditorId},
                {"creditor_name", creditCreditorName},
                {"sales_id", salesRecord.value("id", "")},
                {"entry_type", "sale_credit"},
                {"amount", creditAmount},
                {"payment_method", "credit"},
                {"balance_after", balanceAfter},
                {"teller", tellerId},
                {"notes", "Sale on credit"}
            };
            if (!org.empty()) {
                ledger["organization"] = org;
            }
            req.mbApp().entity("credit_payments").create(ledger);
            req.mbApp().entity("creditors").update(creditCreditorId, {{"balance", balanceAfter}});
        }

        res.sendJSON(200, salesRecord);
    }, {::mb::requireEntityAuth("tellers")});

    // Open credit sales for a creditor (sale_credit rows with remaining > 0).
    router.Get("/fn/credit-open-sales", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string creditorId = req.queryParamValue("creditor_id");
        if (creditorId.empty()) {
            res.sendJSON(400, {{"message", "creditor_id is required"}});
            return;
        }

        auto rows = req.mbApp().entity("credit_payments").list();
        std::map<std::string, double> repaidBySale;
        ::mb::json saleCredits = ::mb::json::array();

        for (const auto& row : rows) {
            if (row.value("creditor_id", "") != creditorId) {
                continue;
            }
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }

            const std::string entryType = row.value("entry_type", "");
            const std::string salesId = row.value("sales_id", "");
            const double amount = row.value("amount", 0.0);

            if (entryType == "repayment" && !salesId.empty()) {
                repaidBySale[salesId] += amount;
            } else if (entryType == "sale_credit" && !salesId.empty()) {
                saleCredits.push_back(row);
            }
        }

        ::mb::json items = ::mb::json::array();
        for (auto sale : saleCredits) {
            const std::string salesId = sale.value("sales_id", "");
            const double original = sale.value("amount", 0.0);
            const double repaid = repaidBySale.count(salesId) ? repaidBySale[salesId] : 0.0;
            const double remaining = original - repaid;
            if (remaining <= 0.0001) {
                continue;
            }
            sale["original_amount"] = original;
            sale["repaid_amount"] = repaid;
            sale["remaining_amount"] = remaining;
            items.push_back(sale);
        }

        std::sort(items.begin(), items.end(), [](const ::mb::json& a, const ::mb::json& b) {
            return a.value("created", "") > b.value("created", "");
        });

        res.sendJSON(200, {{"items", items}});
    }, {::mb::requireEntityAuth("tellers")});

    // Record a repayment against a creditor's outstanding balance.
    router.Post("/fn/credit-repay", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto body = req.jsonBody();
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string tellerId = authUserId(auth);
        const std::string creditorId = body.value("creditor_id", "");
        const std::string salesId = body.value("sales_id", "");
        const double amount = body.value("amount", 0.0);
        const std::string paymentMethod = body.value("payment_method", "cash");
        const std::string notes = body.value("notes", "");

        if (creditorId.empty() || amount <= 0.0) {
            res.sendJSON(400, {{"message", "creditor_id and a positive amount are required"}});
            return;
        }

        const auto creditor = req.mbApp().entity("creditors").read(creditorId);
        if (!creditor.has_value()) {
            res.sendJSON(404, {{"message", "Creditor not found"}});
            return;
        }

        const double previousBalance = creditor.value().value("balance", 0.0);
        if (amount > previousBalance + 0.0001) {
            res.sendJSON(400, {{"message", "Repayment exceeds outstanding balance"}});
            return;
        }

        // When a sale is attached, repayment cannot exceed that sale's remaining credit.
        if (!salesId.empty()) {
            double original = 0.0;
            double repaid = 0.0;
            auto rows = req.mbApp().entity("credit_payments").list();
            bool foundSale = false;
            for (const auto& row : rows) {
                if (row.value("creditor_id", "") != creditorId) {
                    continue;
                }
                if (row.value("sales_id", "") != salesId) {
                    continue;
                }
                const std::string entryType = row.value("entry_type", "");
                if (entryType == "sale_credit") {
                    foundSale = true;
                    original += row.value("amount", 0.0);
                } else if (entryType == "repayment") {
                    repaid += row.value("amount", 0.0);
                }
            }
            if (!foundSale) {
                res.sendJSON(400, {{"message", "Selected sale is not a credit sale for this creditor"}});
                return;
            }
            const double remaining = original - repaid;
            if (amount > remaining + 0.0001) {
                res.sendJSON(400, {{"message", "Repayment exceeds remaining amount on the selected sale"}});
                return;
            }
        }

        const double balanceAfter = previousBalance - amount;
        auto ledger = ::mb::json{
            {"creditor_id", creditorId},
            {"creditor_name", creditor.value().value("name", "")},
            {"sales_id", salesId},
            {"entry_type", "repayment"},
            {"amount", amount},
            {"payment_method", paymentMethod},
            {"balance_after", balanceAfter},
            {"teller", tellerId},
            {"notes", notes.empty() ? "Credit repayment" : notes}
        };
        if (!org.empty()) {
            ledger["organization"] = org;
        }

        const auto paymentRecord = req.mbApp().entity("credit_payments").create(ledger);
        (void)req.mbApp().entity("creditors").update(creditorId, {{"balance", balanceAfter}});

        res.sendJSON(200, {
            {"message", "Repayment recorded"},
            {"data", paymentRecord},
            {"balance", balanceAfter}
        });
    }, {::mb::requireEntityAuth("tellers")});

    // Full payment flow / audit trail for one creditor (oldest first).
    router.Get("/fn/credit-audit", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string creditorId = req.queryParamValue("creditor_id");
        if (creditorId.empty()) {
            res.sendJSON(400, {{"message", "creditor_id is required"}});
            return;
        }

        const auto creditor = req.mbApp().entity("creditors").read(creditorId);
        if (!creditor.has_value()) {
            res.sendJSON(404, {{"message", "Creditor not found"}});
            return;
        }

        auto rows = req.mbApp().entity("credit_payments").list();
        ::mb::json items = ::mb::json::array();
        for (const auto& row : rows) {
            if (row.value("creditor_id", "") != creditorId) {
                continue;
            }
            if (!org.empty() && row.value("organization", "") != org) {
                continue;
            }
            items.push_back(row);
        }

        std::sort(items.begin(), items.end(), [](const ::mb::json& a, const ::mb::json& b) {
            return a.value("created", "") < b.value("created", "");
        });

        res.sendJSON(200, {
            {"creditor", creditor.value()},
            {"items", items},
            {"balance", creditor.value().value("balance", 0.0)}
        });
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
