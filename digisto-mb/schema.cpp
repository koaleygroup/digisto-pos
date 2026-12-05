#include "schema.h"

#include <QDebug>
#include <string>

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/database.h>
#include <mantisbase/core/models/access_rules.h>
#include <mantisbase/core/models/auth_methods.h>
#include <mantisbase/core/models/entity_schema.h>
#include <mantisbase/core/models/entity_schema_field.h>
#include <soci/soci.h>

namespace digisto::mb {

namespace {

::mb::MbAccessRule publicRule()
{
    return ::mb::MbAccessRule("public");
}

::mb::MbAccessRule authTellersRule()
{
    return ::mb::MbAccessRule("auth", "", "tellers");
}

void createIfMissing(::mb::MantisBase& app, ::mb::MbEntitySchema schema)
{
    // Prefer registry lookup so views already recorded in mb_tables are skipped.
    if (app.hasEntity(schema.name()) || ::mb::MbEntitySchema::tableExists(app, schema.name())) {
        return;
    }

    if (const auto err = schema.validate()) {
        qWarning() << "Digisto schema validation failed for"
                    << QString::fromStdString(schema.name())
                    << ":" << QString::fromStdString(*err);
        return;
    }

    try {
        ::mb::MbEntitySchema::createTable(schema);
        qInfo() << "Created Digisto entity:" << QString::fromStdString(schema.name());
    } catch (const std::exception& e) {
        qWarning() << "Failed creating Digisto entity"
                    << QString::fromStdString(schema.name())
                    << ":" << e.what();
    }
}

void ensureTellers(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "tellers", "auth");
    schema.setHasApi(true);
    schema.setAuthMethods(::mb::MbAuthMethods{}); // password on, verification off
    schema.setAddRule(publicRule());              // allow sign-up without token
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    // Auth defaults already include: id/created/updated/name/email/password/avatar_url/email_verified.
    schema.addField(::mb::MbEntitySchemaField("mobile", "json"));
    schema.addField(::mb::MbEntitySchemaField("permissions", "json"));
    schema.addField(::mb::MbEntitySchemaField("role", "string"));
    schema.addField(::mb::MbEntitySchemaField("reset_password_on_login", "bool"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureProduct(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "product", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("unit", "string"));
    schema.addField(::mb::MbEntitySchemaField("barcode", "string"));
    schema.addField(::mb::MbEntitySchemaField("buying_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("selling_price", "double"));
    schema.addField(::mb::MbEntitySchemaField("stock", "double"));
    schema.addField(::mb::MbEntitySchemaField("tags", "json"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));
    schema.addField(::mb::MbEntitySchemaField("thumbnail", "file"));

    createIfMissing(app, schema);
}

void ensureSales(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "sales", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("totals", "double"));
    schema.addField(::mb::MbEntitySchemaField("payments", "json"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("discount", "double"));
    schema.addField(::mb::MbEntitySchemaField("profit", "double"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureSaleItems(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "sale_items", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("sales_id", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("products", "json"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureSupply(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "supply", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("amount", "double"));
    schema.addField(::mb::MbEntitySchemaField("products", "json"));
    schema.addField(::mb::MbEntitySchemaField("supplier", "string"));
    schema.addField(::mb::MbEntitySchemaField("teller", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureSuppliers(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "suppliers", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("email", "string"));
    schema.addField(::mb::MbEntitySchemaField("mobile", "string"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureCreditors(::mb::MantisBase& app)
{
    ::mb::MbEntitySchema schema(app, "creditors", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

    schema.addField(::mb::MbEntitySchemaField("name", "string").setRequired(true));
    schema.addField(::mb::MbEntitySchemaField("email", "string"));
    schema.addField(::mb::MbEntitySchemaField("mobile", "json"));
    schema.addField(::mb::MbEntitySchemaField("id_number", "string"));
    schema.addField(::mb::MbEntitySchemaField("notes", "string"));
    schema.addField(::mb::MbEntitySchemaField("approved", "bool"));
    schema.addField(::mb::MbEntitySchemaField("balance", "double"));
    schema.addField(::mb::MbEntitySchemaField("organization", "string"));

    createIfMissing(app, schema);
}

void ensureCreditPayments(::mb::MantisBase& app)
{
    // Ledger of credit sales and repayments for audit trails.
    // entry_type: sale_credit | repayment | adjustment
    ::mb::MbEntitySchema schema(app, "credit_payments", "base");
    schema.setHasApi(true);
    schema.setListRule(authTellersRule());
    schema.setGetRule(authTellersRule());
    schema.setAddRule(authTellersRule());
    schema.setUpdateRule(authTellersRule());
    schema.setDeleteRule(authTellersRule());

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

    createIfMissing(app, schema);
}

void dropBrokenSalesView(::mb::MantisBase& app)
{
    // Older bootstraps could create a sales_view row without `fields`, which
    // makes list/read handlers throw. Prefer querying `sales` directly.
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
    ensureTellers(app);
    ensureProduct(app);
    ensureSales(app);
    ensureSaleItems(app);
    ensureSupply(app);
    ensureSuppliers(app);
    ensureCreditors(app);
    ensureCreditPayments(app);
    dropBrokenSalesView(app);
}

} // namespace digisto::mb
