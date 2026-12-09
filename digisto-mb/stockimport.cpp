#include "stockimport.h"

#include "access.h"

#include <QDateTime>
#include <QDebug>
#include <QSet>
#include <QString>
#include <QStringList>

#include <algorithm>
#include <cmath>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

#include <mantisbase/core/database.h>
#include <mantisbase/core/http.h>
#include <mantisbase/utils/utils.h>
#include <soci/soci.h>

namespace digisto::mb {

namespace {

const std::vector<std::string> kImportRoles{"admin", "manager", "stock_manager"};

const std::vector<std::string> kFields{
    "name", "unit", "barcode", "sku", "buying_price", "selling_price",
    "stock", "reorder_level", "tags", "row"
};

struct ParsedRow {
    int row = 0;
    std::string name;
    std::string unit;
    std::string barcode;
    std::string sku;
    double buying = 0;
    double selling = 0;
    double stock = 0;
    double reorder = 0;
    ::mb::json tags = ::mb::json::array();
};

struct PlannedUpdate {
    std::string id;
    std::string name;
    std::string unit;
    std::string tagsJson;
    double buying = 0;
    double selling = 0;
    double stock = 0;
    double reorder = 0;
    double previousStock = 0;
    bool stockChanged = false;
};

bool sameNumber(double left, double right)
{
    return std::abs(left - right) < 0.0000001;
}

std::string trimText(const std::string& value)
{
    return QString::fromStdString(value).trimmed().toStdString();
}

bool productArchived(const ::mb::json& row)
{
    return !jsonString(row, "archived_at").empty();
}

bool jsonFlag(const ::mb::json& row, const char* key, bool fallback)
{
    if (!row.contains(key) || row[key].is_null()) {
        return fallback;
    }
    if (row[key].is_boolean()) {
        return row[key].get<bool>();
    }
    if (row[key].is_number()) {
        return row[key].get<double>() != 0.0;
    }
    if (row[key].is_string()) {
        const auto value = row[key].get<std::string>();
        return value == "1" || value == "true" || value == "True";
    }
    return fallback;
}

void pushError(::mb::json& errors, int row, const std::string& column, const std::string& message)
{
    errors.push_back({
        {"row", row},
        {"column", column},
        {"message", message}
    });
}

std::string textField(const ::mb::json& row, const char* key)
{
    if (!row.contains(key) || row[key].is_null()) {
        return {};
    }
    if (row[key].is_string()) {
        return trimText(row[key].get<std::string>());
    }
    if (row[key].is_number()) {
        const double number = row[key].get<double>();
        if (!std::isfinite(number)) {
            return {};
        }
        const double whole = std::round(number);
        if (std::abs(number - whole) < 0.0000001 && std::abs(whole) < 1e15) {
            return QString::number(static_cast<qlonglong>(whole)).toStdString();
        }
        return QString::number(number, 'g', 15).toStdString();
    }
    return {};
}

bool readNumber(const ::mb::json& row, const char* key, double& out, std::string& message)
{
    if (!row.contains(key) || row[key].is_null()) {
        message = "Must be a number.";
        return false;
    }
    if (row[key].is_number()) {
        out = row[key].get<double>();
    } else if (row[key].is_string()) {
        const QString text = QString::fromStdString(row[key].get<std::string>()).trimmed();
        if (text.isEmpty()) {
            message = "Must be a number.";
            return false;
        }
        bool ok = false;
        out = text.toDouble(&ok);
        if (!ok) {
            message = "Must be a number.";
            return false;
        }
    } else {
        message = "Must be a number.";
        return false;
    }
    if (!std::isfinite(out)) {
        message = "Must be a number.";
        return false;
    }
    if (out < 0) {
        message = "Cannot be negative.";
        return false;
    }
    return true;
}

::mb::json readTags(const ::mb::json& value, bool& ok, std::string& message)
{
    ok = true;
    QStringList parts;
    if (value.is_null()) {
        return ::mb::json::array();
    }
    if (value.is_array()) {
        for (const auto& item : value) {
            if (item.is_string()) {
                parts.append(QString::fromStdString(item.get<std::string>()));
            } else if (item.is_number()) {
                parts.append(QString::number(item.get<double>()));
            } else {
                ok = false;
                message = "Tags must be text, separated by commas.";
                return ::mb::json::array();
            }
        }
    } else if (value.is_string()) {
        const QString text = QString::fromStdString(value.get<std::string>()).trimmed();
        if (text.startsWith(QLatin1Char('['))) {
            try {
                const auto parsed = ::mb::json::parse(value.get<std::string>());
                if (parsed.is_array()) {
                    return readTags(parsed, ok, message);
                }
            } catch (const std::exception&) {
            }
        }
        parts = text.split(QLatin1Char(','));
    } else {
        ok = false;
        message = "Tags must be text, separated by commas.";
        return ::mb::json::array();
    }

    ::mb::json tags = ::mb::json::array();
    QSet<QString> seen;
    for (const QString& part : parts) {
        const QString tag = part.trimmed();
        if (tag.isEmpty() || seen.contains(tag)) {
            continue;
        }
        seen.insert(tag);
        tags.push_back(tag.toStdString());
    }
    return tags;
}

::mb::json productTags(const ::mb::json& product)
{
    if (!product.contains("tags") || product["tags"].is_null()) {
        return ::mb::json::array();
    }
    bool ok = true;
    std::string message;
    return readTags(product["tags"], ok, message);
}

std::string sqlNow()
{
    return QDateTime::currentDateTime().toString(QStringLiteral("yyyy-MM-dd HH:mm:ss")).toStdString();
}

std::string makeId(int salt)
{
    return ::mb::generateTimeBasedId() + std::to_string(salt);
}

void bindProductInsert(soci::session& sql,
                       const std::string& id,
                       const std::string& stamp,
                       const std::string& org,
                       const ParsedRow& row)
{
    const std::string tags = row.tags.dump();
    const std::string thumbnail;
    const std::string archived;
    const std::string kind = "goods";
    const int track = 1;
    std::string name = row.name;
    std::string unit = row.unit;
    std::string barcode = row.barcode;
    std::string sku = row.sku;
    std::string organization = org;
    std::string created = stamp;
    std::string updated = stamp;
    std::string recordId = id;
    double buying = row.buying;
    double selling = row.selling;
    double stock = row.stock;
    double reorder = row.reorder;
    sql << "INSERT INTO product ("
           "id, created, updated, name, unit, barcode, sku, "
           "buying_price, selling_price, stock, reorder_level, tags, "
           "organization, thumbnail, archived_at, track_stock, kind) "
           "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        soci::use(recordId), soci::use(created), soci::use(updated),
        soci::use(name), soci::use(unit), soci::use(barcode), soci::use(sku),
        soci::use(buying), soci::use(selling), soci::use(stock), soci::use(reorder),
        soci::use(tags), soci::use(organization), soci::use(thumbnail),
        soci::use(archived), soci::use(track), soci::use(kind);
}

void bindProductUpdate(soci::session& sql, const std::string& stamp, const PlannedUpdate& row)
{
    std::string updated = stamp;
    std::string name = row.name;
    std::string unit = row.unit;
    std::string tags = row.tagsJson;
    std::string id = row.id;
    double buying = row.buying;
    double selling = row.selling;
    double stock = row.stock;
    double reorder = row.reorder;
    sql << "UPDATE product SET updated = ?, name = ?, unit = ?, "
           "buying_price = ?, selling_price = ?, stock = ?, reorder_level = ?, tags = ? "
           "WHERE id = ?",
        soci::use(updated), soci::use(name), soci::use(unit),
        soci::use(buying), soci::use(selling), soci::use(stock), soci::use(reorder),
        soci::use(tags), soci::use(id);
}

void bindMovement(soci::session& sql,
                  const std::string& id,
                  const std::string& stamp,
                  const std::string& productId,
                  double delta,
                  double balance,
                  const std::string& teller,
                  const std::string& org)
{
    std::string recordId = id;
    std::string created = stamp;
    std::string updated = stamp;
    std::string product = productId;
    const std::string salesId;
    const std::string reason = "import";
    std::string tellerId = teller;
    std::string organization = org;
    double qty = delta;
    double after = balance;
    sql << "INSERT INTO stock_movement ("
           "id, created, updated, product_id, sales_id, reason, "
           "qty_delta, balance_after, teller, organization) "
           "VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)",
        soci::use(recordId), soci::use(created), soci::use(updated),
        soci::use(product), soci::use(salesId), soci::use(reason),
        soci::use(qty), soci::use(after), soci::use(tellerId), soci::use(organization);
}

} // namespace

void importStock(::mb::MbRequest& req, ::mb::MbResponse& res)
{
    if (!allowRoles(req, res, kImportRoles)) {
        return;
    }

    try {
        const auto body = req.jsonBody();
        const bool dryRun = !body.contains("dry_run") || !body["dry_run"].is_boolean()
                || body["dry_run"].get<bool>();
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const std::string org = authOrg(auth);
        const std::string tellerId = authUserId(auth);
        const auto rows = body.value("rows", ::mb::json::array());

        ::mb::json errors = ::mb::json::array();
        if (!rows.is_array()) {
            pushError(errors, 0, "file", "The sheet has no products to import.");
        } else if (rows.empty()) {
            pushError(errors, 0, "file", "The sheet has no products to import.");
        }

        std::vector<ParsedRow> parsed;
        std::unordered_map<std::string, int> seenKeys;
        if (rows.is_array()) {
            for (std::size_t index = 0; index < rows.size(); ++index) {
                const auto& item = rows[index];
                const int fallbackRow = static_cast<int>(index) + 2;
                if (!item.is_object()) {
                    pushError(errors, fallbackRow, "row", "This row is not a product record.");
                    continue;
                }

                int rowNo = fallbackRow;
                if (item.contains("row") && item["row"].is_number()) {
                    rowNo = static_cast<int>(item["row"].get<double>());
                }

                for (auto it = item.begin(); it != item.end(); ++it) {
                    const std::string key = it.key();
                    if (std::find(kFields.begin(), kFields.end(), key) == kFields.end()) {
                        pushError(errors, rowNo, key, "This column is not part of the stock sheet.");
                    }
                }

                ParsedRow row;
                row.row = rowNo;
                row.name = textField(item, "name");
                row.unit = textField(item, "unit");
                row.barcode = textField(item, "barcode");
                row.sku = textField(item, "sku");

                if (QString::fromStdString(row.name).size() < 3) {
                    pushError(errors, rowNo, "name", "Name must be at least 3 characters.");
                }
                if (row.unit.empty()) {
                    pushError(errors, rowNo, "unit", "Unit is required.");
                }
                if (row.barcode.empty() && row.sku.empty()) {
                    pushError(errors, rowNo, "barcode",
                              "Enter a barcode, or a SKU when the barcode cell is empty.");
                }

                std::string numberMessage;
                if (!readNumber(item, "buying_price", row.buying, numberMessage)) {
                    pushError(errors, rowNo, "buying_price", numberMessage);
                }
                if (!readNumber(item, "selling_price", row.selling, numberMessage)) {
                    pushError(errors, rowNo, "selling_price", numberMessage);
                }
                if (!readNumber(item, "stock", row.stock, numberMessage)) {
                    pushError(errors, rowNo, "stock", numberMessage);
                }
                if (!readNumber(item, "reorder_level", row.reorder, numberMessage)) {
                    pushError(errors, rowNo, "reorder_level", numberMessage);
                }

                if (!item.contains("tags")) {
                    pushError(errors, rowNo, "tags", "Tags must be text, separated by commas.");
                } else {
                    bool tagsOk = true;
                    std::string tagsMessage;
                    row.tags = readTags(item["tags"], tagsOk, tagsMessage);
                    if (!tagsOk) {
                        pushError(errors, rowNo, "tags", tagsMessage);
                    }
                }

                if (!row.barcode.empty() || !row.sku.empty()) {
                    const std::string key = row.barcode.empty()
                            ? std::string("sku:") + row.sku
                            : std::string("barcode:") + row.barcode;
                    const auto found = seenKeys.find(key);
                    if (found != seenKeys.end()) {
                        const std::string label = row.barcode.empty()
                                ? "SKU " + row.sku
                                : "Barcode " + row.barcode;
                        pushError(errors, rowNo, row.barcode.empty() ? "sku" : "barcode",
                                  label + " is also on row " + std::to_string(found->second) + ".");
                    } else {
                        seenKeys.emplace(key, rowNo);
                    }
                }
                parsed.push_back(std::move(row));
            }
        }

        ::mb::json creates = ::mb::json::array();
        ::mb::json updates = ::mb::json::array();
        ::mb::json unchanged = ::mb::json::array();
        std::vector<ParsedRow> createRows;
        std::vector<PlannedUpdate> updateRows;

        if (errors.empty() && !parsed.empty()) {
            const auto products = listAll(req.mbApp(), "product");
            std::unordered_map<std::string, std::vector<std::size_t>> liveBarcode;
            std::unordered_map<std::string, std::vector<std::size_t>> liveSku;
            std::unordered_map<std::string, std::vector<std::size_t>> archivedBarcode;
            std::unordered_map<std::string, std::vector<std::size_t>> archivedSku;

            for (std::size_t index = 0; index < products.size(); ++index) {
                const auto& product = products[index];
                if (jsonString(product, "organization") != org) {
                    continue;
                }
                const std::string barcode = trimText(jsonString(product, "barcode"));
                const std::string sku = trimText(jsonString(product, "sku"));
                auto& barcodeMap = productArchived(product) ? archivedBarcode : liveBarcode;
                auto& skuMap = productArchived(product) ? archivedSku : liveSku;
                if (!barcode.empty()) {
                    barcodeMap[barcode].push_back(index);
                }
                if (!sku.empty()) {
                    skuMap[sku].push_back(index);
                }
            }

            std::unordered_map<std::string, int> claimedProducts;
            for (const ParsedRow& row : parsed) {
                const bool byBarcode = !row.barcode.empty();
                const std::string key = byBarcode ? row.barcode : row.sku;
                const auto& live = byBarcode ? liveBarcode : liveSku;
                const auto& archivedMap = byBarcode ? archivedBarcode : archivedSku;
                const std::string column = byBarcode ? "barcode" : "sku";
                const std::string label = byBarcode ? "Barcode " + key : "SKU " + key;

                const auto liveHit = live.find(key);
                const auto archivedHit = archivedMap.find(key);
                const std::size_t liveCount = liveHit == live.end() ? 0 : liveHit->second.size();
                const std::size_t archivedCount = archivedHit == archivedMap.end() ? 0 : archivedHit->second.size();

                if (liveCount > 1) {
                    pushError(errors, row.row, column, label + " matches more than one product.");
                    continue;
                }
                if (liveCount == 0 && archivedCount > 0) {
                    pushError(errors, row.row, column,
                              label + " matches an archived product. Restore it before importing.");
                    continue;
                }
                if (liveCount == 0) {
                    creates.push_back({
                        {"row", row.row},
                        {"name", row.name},
                        {"unit", row.unit},
                        {"barcode", row.barcode},
                        {"sku", row.sku},
                        {"stock", row.stock}
                    });
                    createRows.push_back(row);
                    continue;
                }

                const auto& product = products[liveHit->second.front()];
                const std::string productId = jsonString(product, "id");
                if (jsonString(product, "kind") == "service") {
                    pushError(errors, row.row, "name",
                              "This product is a service and does not track stock.");
                    continue;
                }
                if (!jsonFlag(product, "track_stock", true)) {
                    pushError(errors, row.row, "stock",
                              "Stock tracking is turned off for this product.");
                    continue;
                }

                const auto claimed = claimedProducts.find(productId);
                if (claimed != claimedProducts.end()) {
                    pushError(errors, row.row, column,
                              "This row matches the same product as row "
                              + std::to_string(claimed->second) + ".");
                    continue;
                }
                claimedProducts.emplace(productId, row.row);

                const ::mb::json existingTags = productTags(product);
                ::mb::json changes = ::mb::json::object();
                const std::string existingName = jsonString(product, "name");
                const std::string existingUnit = jsonString(product, "unit");
                if (existingName != row.name) {
                    changes["name"] = {{"from", existingName}, {"to", row.name}};
                }
                if (existingUnit != row.unit) {
                    changes["unit"] = {{"from", existingUnit}, {"to", row.unit}};
                }
                const double existingBuying = jsonNumber(product, "buying_price", 0);
                const double existingSelling = jsonNumber(product, "selling_price", 0);
                const double existingStock = jsonNumber(product, "stock", 0);
                const double existingReorder = jsonNumber(product, "reorder_level", 0);
                if (!sameNumber(existingBuying, row.buying)) {
                    changes["buying_price"] = {{"from", existingBuying}, {"to", row.buying}};
                }
                if (!sameNumber(existingSelling, row.selling)) {
                    changes["selling_price"] = {{"from", existingSelling}, {"to", row.selling}};
                }
                if (!sameNumber(existingStock, row.stock)) {
                    changes["stock"] = {{"from", existingStock}, {"to", row.stock}};
                }
                if (!sameNumber(existingReorder, row.reorder)) {
                    changes["reorder_level"] = {{"from", existingReorder}, {"to", row.reorder}};
                }
                if (existingTags != row.tags) {
                    changes["tags"] = {{"from", existingTags}, {"to", row.tags}};
                }

                if (changes.empty()) {
                    unchanged.push_back({{"row", row.row}, {"name", existingName}});
                    continue;
                }

                updates.push_back({
                    {"row", row.row},
                    {"id", productId},
                    {"name", existingName},
                    {"changes", changes}
                });
                PlannedUpdate planned;
                planned.id = productId;
                planned.name = row.name;
                planned.unit = row.unit;
                planned.tagsJson = row.tags.dump();
                planned.buying = row.buying;
                planned.selling = row.selling;
                planned.stock = row.stock;
                planned.reorder = row.reorder;
                planned.previousStock = existingStock;
                planned.stockChanged = !sameNumber(existingStock, row.stock);
                updateRows.push_back(std::move(planned));
            }
        }

        if (!errors.empty()) {
            creates = ::mb::json::array();
            updates = ::mb::json::array();
            unchanged = ::mb::json::array();
            createRows.clear();
            updateRows.clear();
        }

        ::mb::json payload = {
            {"errors", errors},
            {"creates", creates},
            {"updates", updates},
            {"unchanged", unchanged}
        };

        if (dryRun || !errors.empty()) {
            if (!dryRun && !errors.empty()) {
                payload["message"] = "Nothing was saved. Fix the sheet and try again.";
                res.sendJSON(400, payload);
            } else {
                res.sendJSON(200, payload);
            }
            return;
        }

        const std::string stamp = sqlNow();
        int salt = 0;
        auto sql = req.mbApp().db().session();
        soci::transaction transaction(*sql);
        for (const ParsedRow& row : createRows) {
            const std::string id = makeId(++salt);
            bindProductInsert(*sql, id, stamp, org, row);
            if (std::abs(row.stock) >= 0.0000001) {
                bindMovement(*sql, makeId(++salt), stamp, id, row.stock, row.stock, tellerId, org);
            }
        }
        for (const PlannedUpdate& row : updateRows) {
            bindProductUpdate(*sql, stamp, row);
            if (row.stockChanged) {
                const double delta = row.stock - row.previousStock;
                bindMovement(*sql, makeId(++salt), stamp, row.id, delta, row.stock, tellerId, org);
            }
        }
        transaction.commit();

        res.sendJSON(200, {
            {"created", static_cast<int>(createRows.size())},
            {"updated", static_cast<int>(updateRows.size())},
            {"unchanged", static_cast<int>(unchanged.size())},
            {"errors", ::mb::json::array()}
        });
    } catch (const std::exception& error) {
        qWarning() << "Stock import rolled back:" << error.what();
        res.sendJSON(400, {
            {"message", "The import was not saved. Nothing was changed."},
            {"errors", ::mb::json::array()}
        });
    }
}

} // namespace digisto::mb
