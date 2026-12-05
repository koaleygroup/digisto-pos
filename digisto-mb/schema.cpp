#include "schema.h"

#include "access.h"

#include <QDebug>
#include <string>

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/database.h>
#include <mantisbase/core/models/access_rules.h>
#include <mantisbase/core/models/auth_methods.h>
#include <mantisbase/core/models/entity_schema.h>
#include <soci/soci.h>

namespace digisto::mb {

namespace {

constexpr int kSchemaVersion = 1;

::mb::MbAccessRule authTellersRule()
{
    return ::mb::MbAccessRule("auth", "", "tellers");
}

// Empty mode is MantisBase admin-only. Digisto roles cannot pass it, so HTTP
// writes go through /fn routes that check the teller role and then use the
// server entity API.
::mb::MbAccessRule adminOnlyRule()
{
    return ::mb::MbAccessRule("");
}

bool entityExists(::mb::MantisBase& app, const std::string& name)
{
    return app.hasEntity(name) || ::mb::MbEntitySchema::tableExists(app, name);
}

void syncEntity(::mb::MantisBase& app, ::mb::MbEntitySchema schema, bool migrateExisting)
{
    if (const auto err = schema.validate()) {
        qWarning() << "Digisto schema validation failed for"
                   << QString::fromStdString(schema.name())
                   << ":" << QString::fromStdString(*err);
        return;
    }

    const bool exists = entityExists(app, schema.name());
    try {
        if (!exists) {
            ::mb::MbEntitySchema::createTable(schema);
            qInfo() << "Created Digisto entity:" << QString::fromStdString(schema.name());
            return;
        }
        if (!migrateExisting) {
            return;
        }
        auto body = schema.toJSON();
        const auto id = app.entity(schema.name()).id();
        body["id"] = id;
        ::mb::MbEntitySchema::updateTable(app, id, body);
        qInfo() << "Updated Digisto entity:" << QString::fromStdString(schema.name());
    } catch (const std::exception& e) {
        qWarning() << "Failed syncing Digisto entity"
                   << QString::fromStdString(schema.name())
                   << ":" << e.what();
    }
}

void lockMutations(::mb::MbEntitySchema& schema)
{
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(adminOnlyRule());
    schema.setUpdateRule(adminOnlyRule());
    schema.setDeleteRule(adminOnlyRule());
}

void serverOnly(::mb::MbEntitySchema& schema)
{
    schema.setListRule(adminOnlyRule());
    schema.setGetRule(adminOnlyRule());
    schema.setAddRule(adminOnlyRule());
    schema.setUpdateRule(adminOnlyRule());
    schema.setDeleteRule(adminOnlyRule());
}

void ensureTellers(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "tellers", "auth");
    schema.setHasApi(true);
    schema.setAuthMethods(::mb::MbAuthMethods{});
    // Signup is /fn/setup and /fn/signup. Open registration is closed.
    schema.setAddRule(adminOnlyRule());
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(adminOnlyRule());

    schema.addField(::mb::MbEntitySchemaField("mobile", "json"));
    schema.addField(::mb::MbEntitySchemaField("permissions", "json"));
    schema.addField(::mb::MbEntitySchemaField("role", "string"));
    schema.addField(::mb::MbEntitySchemaField("reset_password_on_login", "bool"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    schema.addField(::mb::MbEntitySchemaField("pin", "string"));
    schema.addField(::mb::MbEntitySchemaField("active", "bool"));

    syncEntity(app, schema, migrateExisting);
}

void ensureProduct(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "product", "base");
    schema.setHasApi(true);
    // Add and update stay on the entity API so thumbnail uploads keep working.
    // Delete is closed; Stock archives through /fn/product-archive.
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(adminOnlyRule());

    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("unit", "string"));
    schema.addField(::mb::MbEntitySchemaField("barcode", "string"));
    schema.addField(::mb::MbEntitySchemaField("sku", "string"));
    schema.addField(::mb::MbEntitySchemaField("buying_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("selling_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("stock", "double"));
    schema.addField(::mb::MbEntitySchemaField("reorder_level", "double"));
    schema.addField(::mb::MbEntitySchemaField("tags", "json"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    schema.addField(::mb::MbEntitySchemaField("thumbnail", "file"));
    schema.addField(::mb::MbEntitySchemaField("archived_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("track_stock", "bool"));
    schema.addField(::mb::MbEntitySchemaField("kind", "string"));

    syncEntity(app, schema, migrateExisting);
}

void ensureSales(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "sales", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(adminOnlyRule());
    schema.setUpdateRule(adminOnlyRule());
    schema.setDeleteRule(adminOnlyRule());

    schema.addField(::mb::MbEntitySchemaField("totals", "double"));
    schema.addField(::mb::MbEntitySchemaField("payments", "json"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("discount", "double"));
    schema.addField(::mb::MbEntitySchemaField("discount_manual", "double"));
    schema.addField(::mb::MbEntitySchemaField("profit", "double"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    schema.addField(::mb::MbEntitySchemaField("number", "string"));
    schema.addField(::mb::MbEntitySchemaField("status", "string"));
    schema.addField(::mb::MbEntitySchemaField("shift_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("customer_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("subtotal", "double"));
    schema.addField(::mb::MbEntitySchemaField("tax", "double"));
    schema.addField(::mb::MbEntitySchemaField("total", "double"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_earned", "double"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_redeemed", "double"));

    syncEntity(app, schema, migrateExisting);
}

void ensureSaleItems(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "sale_items", "base");
    schema.setHasApi(true);
    lockMutations(schema);
    schema.addField(::mb::MbEntitySchemaField("sales_id", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("products", "json"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureSaleLine(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "sale_line", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("sales_id", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("line_no", "double"));
    schema.addField(::mb::MbEntitySchemaField("product_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("sku", "string"));
    schema.addField(::mb::MbEntitySchemaField("name", "string"));
    schema.addField(::mb::MbEntitySchemaField("unit", "string"));
    schema.addField(::mb::MbEntitySchemaField("qty", "double"));
    schema.addField(::mb::MbEntitySchemaField("list_unit_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("discount_amount", "double"));
    schema.addField(::mb::MbEntitySchemaField("unit_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("discount_label", "string"));
    schema.addField(::mb::MbEntitySchemaField("promotion_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("unit_cost", "double"));
    schema.addField(::mb::MbEntitySchemaField("tax_rate", "double"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureStockMovement(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "stock_movement", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("product_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("sales_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("reason", "string"));
    schema.addField(::mb::MbEntitySchemaField("qty_delta", "double"));
    schema.addField(::mb::MbEntitySchemaField("balance_after", "double"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureSupply(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "supply", "base");
    schema.setHasApi(true);
    lockMutations(schema);
    schema.addField(::mb::MbEntitySchemaField("amount", "double"));
    schema.addField(::mb::MbEntitySchemaField("products", "json"));
    schema.addField(::mb::MbEntitySchemaField("supplier", "string"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureSuppliers(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "suppliers", "base");
    schema.setHasApi(true);
    lockMutations(schema);
    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("email", "string"));
    schema.addField(::mb::MbEntitySchemaField("mobile", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureCreditors(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "creditors", "base");
    schema.setHasApi(true);
    lockMutations(schema);
    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("email", "string"));
    schema.addField(::mb::MbEntitySchemaField("mobile", "json"));
    schema.addField(::mb::MbEntitySchemaField("id_number", "string"));
    schema.addField(::mb::MbEntitySchemaField("notes", "string"));
    schema.addField(::mb::MbEntitySchemaField("approved", "bool"));
    schema.addField(::mb::MbEntitySchemaField("balance", "double"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureCreditPayments(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "credit_payments", "base");
    schema.setHasApi(true);
    lockMutations(schema);
    schema.addField(::mb::MbEntitySchemaField("creditor_id", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("creditor_name", "string"));
    schema.addField(::mb::MbEntitySchemaField("sales_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("entry_type", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("amount", "double").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("payment_method", "string"));
    schema.addField(::mb::MbEntitySchemaField("balance_after", "double"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("notes", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureBusiness(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "business", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("vertical", "string"));
    schema.addField(::mb::MbEntitySchemaField("currency", "string"));
    schema.addField(::mb::MbEntitySchemaField("allow_self_signup", "bool"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_enabled", "bool"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_earn_rate", "double"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_redeem_value", "double"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_min_redeem", "double"));
    schema.addField(::mb::MbEntitySchemaField("promotions_enabled", "bool"));
    schema.addField(::mb::MbEntitySchemaField("allow_manual_discount", "bool"));
    schema.addField(::mb::MbEntitySchemaField("promo_stack", "string"));
    schema.addField(::mb::MbEntitySchemaField("recipes_enabled", "bool"));
    schema.addField(::mb::MbEntitySchemaField("payment_modes", "json"));
    schema.addField(::mb::MbEntitySchemaField("profile", "json"));
    schema.addField(::mb::MbEntitySchemaField("schema_version", "double"));
    syncEntity(app, schema, migrateExisting);
}

void ensurePromotion(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "promotion", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("kind", "string"));
    schema.addField(::mb::MbEntitySchemaField("value", "double"));
    schema.addField(::mb::MbEntitySchemaField("scope", "string"));
    schema.addField(::mb::MbEntitySchemaField("targets", "json"));
    schema.addField(::mb::MbEntitySchemaField("min_qty", "double"));
    schema.addField(::mb::MbEntitySchemaField("starts_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("ends_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("active", "bool"));
    schema.addField(::mb::MbEntitySchemaField("archived_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureCustomer(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "customer", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("email", "string"));
    schema.addField(::mb::MbEntitySchemaField("mobile", "json"));
    schema.addField(::mb::MbEntitySchemaField("phone", "string"));
    schema.addField(::mb::MbEntitySchemaField("id_number", "string"));
    schema.addField(::mb::MbEntitySchemaField("notes", "string"));
    schema.addField(::mb::MbEntitySchemaField("credit_enabled", "bool"));
    schema.addField(::mb::MbEntitySchemaField("approved", "bool"));
    schema.addField(::mb::MbEntitySchemaField("balance", "double"));
    schema.addField(::mb::MbEntitySchemaField("loyalty_points", "double"));
    schema.addField(::mb::MbEntitySchemaField("creditor_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureLoyaltyLedger(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "loyalty_ledger", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("customer_id", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("sales_id", "string"));
    schema.addField(::mb::MbEntitySchemaField("entry_type", "string"));
    schema.addField(::mb::MbEntitySchemaField("points", "double"));
    schema.addField(::mb::MbEntitySchemaField("balance_after", "double"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("notes", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

void ensureShift(::mb::MantisBase& app, bool migrateExisting)
{
    ::mb::MbEntitySchema schema(app, "shift", "base");
    schema.setHasApi(true);
    serverOnly(schema);
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("status", "string"));
    schema.addField(::mb::MbEntitySchemaField("opening_float", "double"));
    schema.addField(::mb::MbEntitySchemaField("counted_cash", "double"));
    schema.addField(::mb::MbEntitySchemaField("expected_cash", "double"));
    schema.addField(::mb::MbEntitySchemaField("variance", "double"));
    schema.addField(::mb::MbEntitySchemaField("opened_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("closed_at", "string"));
    schema.addField(::mb::MbEntitySchemaField("summary", "json"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    syncEntity(app, schema, migrateExisting);
}

int readSchemaVersion(::mb::MantisBase& app)
{
    if (!entityExists(app, "business")) {
        return 0;
    }
    try {
        const auto rows = app.entity("business").list();
        if (rows.empty()) {
            return 0;
        }
        return static_cast<int>(jsonNumber(rows.front(), "schema_version", 0));
    } catch (const std::exception& e) {
        qWarning() << "Failed reading Digisto schema version:" << e.what();
        return 0;
    }
}

void seedBusiness(::mb::MantisBase& app)
{
    try {
        auto rows = app.entity("business").list();
        if (!rows.empty()) {
            return;
        }
        app.entity("business").create({
            {"vertical", "shop"},
            {"currency", "KES"},
            {"allow_self_signup", false},
            {"loyalty_enabled", false},
            {"loyalty_earn_rate", 1.0},
            {"loyalty_redeem_value", 1.0},
            {"loyalty_min_redeem", 0.0},
            {"promotions_enabled", false},
            {"allow_manual_discount", false},
            {"promo_stack", "best"},
            {"recipes_enabled", false},
            {"payment_modes", ::mb::json::array({"cash", "mpesa", "card", "cheque", "credit"})},
            {"profile", ::mb::json::object()},
            {"schema_version", 0}
        });
    } catch (const std::exception& e) {
        qWarning() << "Failed seeding Digisto business:" << e.what();
    }
}

::mb::json productArray(const ::mb::json& blob)
{
    if (!blob.contains("products") || blob["products"].is_null()) {
        return ::mb::json::array();
    }
    if (blob["products"].is_array()) {
        return blob["products"];
    }
    if (blob["products"].is_string()) {
        try {
            auto parsed = ::mb::json::parse(blob["products"].get<std::string>());
            if (parsed.is_array()) {
                return parsed;
            }
        } catch (const std::exception&) {
        }
    }
    return ::mb::json::array();
}

void backfillSaleLines(::mb::MantisBase& app)
{
    try {
        if (!entityExists(app, "sale_items") || !entityExists(app, "sale_line")) {
            return;
        }
        const auto blobs = listAll(app, "sale_items");
        const auto existingLines = listAll(app, "sale_line");
        for (const auto& blob : blobs) {
            const std::string salesId = jsonString(blob, "sales_id");
            if (salesId.empty()) {
                continue;
            }
            bool exists = false;
            for (const auto& line : existingLines) {
                if (jsonString(line, "sales_id") == salesId) {
                    exists = true;
                    break;
                }
            }
            if (exists) {
                continue;
            }
            const auto products = productArray(blob);
            int lineNo = 1;
            for (const auto& item : products) {
                if (!item.is_object()) {
                    continue;
                }
                const double qty = jsonNumber(item, "quantity", jsonNumber(item, "qty", 0));
                const double price = jsonNumber(item, "selling_price", 0);
                const double cost = jsonNumber(item, "buying_price", 0);
                auto row = ::mb::json{
                    {"sales_id", salesId},
                    {"line_no", lineNo++},
                    {"product_id", jsonString(item, "id")},
                    {"sku", jsonString(item, "barcode")},
                    {"name", jsonString(item, "name")},
                    {"unit", jsonString(item, "unit")},
                    {"qty", qty},
                    {"list_unit_price", price},
                    {"discount_amount", 0},
                    {"unit_price", price},
                    {"discount_label", ""},
                    {"promotion_id", ""},
                    {"unit_cost", cost},
                    {"tax_rate", 0}
                };
                const auto org = jsonString(blob, "organization");
                if (!org.empty()) {
                    row["organization"] = org;
                }
                app.entity("sale_line").create(row);
            }
        }
    } catch (const std::exception& e) {
        qWarning() << "Failed backfilling sale lines:" << e.what();
    }
}

void backfillCustomers(::mb::MantisBase& app)
{
    try {
        if (!entityExists(app, "creditors") || !entityExists(app, "customer")) {
            return;
        }
        const auto creditors = listAll(app, "creditors");
        const auto customers = listAll(app, "customer");
        for (const auto& creditor : creditors) {
            const std::string creditorId = jsonString(creditor, "id");
            bool exists = false;
            for (const auto& customer : customers) {
                if (jsonString(customer, "creditor_id") == creditorId) {
                    exists = true;
                    break;
                }
            }
            if (exists || creditorId.empty()) {
                continue;
            }
            ::mb::json mobile = ::mb::json::object();
            if (creditor.contains("mobile") && creditor["mobile"].is_object()) {
                mobile = creditor["mobile"];
            }
            bool approved = false;
            if (creditor.contains("approved") && creditor["approved"].is_boolean()) {
                approved = creditor["approved"].get<bool>();
            }
            auto row = ::mb::json{
                {"name", jsonString(creditor, "name")},
                {"email", jsonString(creditor, "email")},
                {"mobile", mobile},
                {"id_number", jsonString(creditor, "id_number")},
                {"notes", jsonString(creditor, "notes")},
                {"credit_enabled", true},
                {"approved", approved},
                {"balance", jsonNumber(creditor, "balance", 0)},
                {"loyalty_points", 0},
                {"creditor_id", creditorId}
            };
            const auto org = jsonString(creditor, "organization");
            if (!org.empty()) {
                row["organization"] = org;
            }
            app.entity("customer").create(row);
        }
    } catch (const std::exception& e) {
        qWarning() << "Failed backfilling customers:" << e.what();
    }
}

void bumpSchemaVersion(::mb::MantisBase& app)
{
    try {
        auto rows = app.entity("business").list();
        if (rows.empty()) {
            return;
        }
        app.entity("business").update(rows.front().value("id", ""), {{"schema_version", kSchemaVersion}});
    } catch (const std::exception& e) {
        qWarning() << "Failed storing Digisto schema version:" << e.what();
    }
}

void dropBrokenSalesView(::mb::MantisBase& app)
{
    try {
        auto sql = app.db().session();
        std::string id;
        std::string schemaJson;
        *sql << "SELECT id, schema FROM mb_tables "
                "WHERE json_extract(schema, '$.name') = 'sales_view'",
            soci::into(id), soci::into(schemaJson);

        if (!sql->got_data() || id.empty() || schemaJson.empty()) {
            return;
        }

        const auto table = ::mb::json::parse(schemaJson);
        const bool missingFields = !table.contains("fields")
                || !table["fields"].is_array()
                || table["fields"].empty();
        if (!missingFields) {
            return;
        }

        ::mb::MbEntitySchema::dropTable(app, id);
        qInfo() << "Dropped broken Digisto entity: sales_view";
    } catch (const std::exception& e) {
        qWarning() << "Failed repairing sales_view:" << e.what();
    }
}

} // namespace

void ensureDigistoSchema(::mb::MantisBase& app)
{
    const bool migrateExisting = readSchemaVersion(app) < kSchemaVersion;

    ensureTellers(app, migrateExisting);
    ensureProduct(app, migrateExisting);
    ensureSales(app, migrateExisting);
    ensureSaleItems(app, migrateExisting);
    ensureSaleLine(app, migrateExisting);
    ensureStockMovement(app, migrateExisting);
    ensureSupply(app, migrateExisting);
    ensureSuppliers(app, migrateExisting);
    ensureCreditors(app, migrateExisting);
    ensureCreditPayments(app, migrateExisting);
    ensureBusiness(app, migrateExisting);
    ensurePromotion(app, migrateExisting);
    ensureCustomer(app, migrateExisting);
    ensureLoyaltyLedger(app, migrateExisting);
    ensureShift(app, migrateExisting);
    dropBrokenSalesView(app);

    seedBusiness(app);
    // Backfill stays idempotent. A failed first run may already have stored
    // schema version 1, so this cannot wait for the next migration.
    backfillSaleLines(app);
    backfillCustomers(app);
    if (migrateExisting) {
        bumpSchemaVersion(app);
    }
}

} // namespace digisto::mb
