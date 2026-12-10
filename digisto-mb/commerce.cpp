#include "commerce.h"

#include "access.h"
#include "stockimport.h"

#include <QDate>
#include <QDateTime>
#include <QString>

#include <algorithm>
#include <cmath>
#include <vector>

#include <mantisbase/mantisbase.h>
#include <mantisbase/core/database.h>
#include <mantisbase/core/email.h>
#include <mantisbase/core/http.h>
#include <mantisbase/core/middlewares.h>
#include <mantisbase/utils/utils.h>
#include <soci/soci.h>

namespace digisto::mb {

namespace {

const std::vector<std::string> kSellRoles{"cashier", "admin", "manager"};
const std::vector<std::string> kStockRoles{"admin", "manager", "stock_manager"};
const std::vector<std::string> kManageRoles{"admin", "manager"};
const std::vector<std::string> kAnyStaff{"admin", "manager", "cashier", "stock_manager"};

std::string nowIso()
{
    return QDateTime::currentDateTime().toString(Qt::ISODate).toStdString();
}

// The entity API never returns a password. Password changes still need the stored hash.
std::string storedPasswordHash(const ::mb::MantisBase& app, const std::string& id)
{
    auto sql = app.db().session();
    std::string hash;
    *sql << "SELECT IFNULL(password, '') FROM tellers WHERE id = :id",
        soci::use(id),
        soci::into(hash);
    if (!sql->got_data()) {
        return {};
    }
    return hash;
}

bool flag(const ::mb::json& row, const char* key, bool fallback)
{
    if (!row.contains(key) || row[key].is_null()) {
        return fallback;
    }
    if (row[key].is_boolean()) {
        return row[key].get<bool>();
    }
    if (row[key].is_number()) {
        return row[key].get<double>() != 0;
    }
    return fallback;
}

::mb::json loadBusiness(const ::mb::MantisBase& app)
{
    const auto rows = app.entity("business").list();
    if (rows.empty()) {
        return ::mb::json::object();
    }
    return rows.front();
}

::mb::json mailStatus(const ::mb::MantisBase& app)
{
    ::mb::json smtp = app.settings().getScriptingValue("smtp");
    if (!smtp.is_object()) {
        smtp = ::mb::json::object();
    }
    if (!smtp.contains("host") || !smtp["host"].is_string()) {
        smtp["host"] = "";
    }
    if (!smtp.contains("port") || !smtp["port"].is_number()) {
        smtp["port"] = 587;
    }
    if (!smtp.contains("user") || !smtp["user"].is_string()) {
        smtp["user"] = "";
    }
    if (!smtp.contains("password") || !smtp["password"].is_string()) {
        smtp["password"] = "";
    }
    if (!smtp.contains("from") || !smtp["from"].is_string()) {
        smtp["from"] = "";
    }
    if (!smtp.contains("tls") || !smtp["tls"].is_boolean()) {
        smtp["tls"] = true;
    }
    return {
        {"configured", app.mailer().isConfigured()},
        {"smtp", smtp}
    };
}

bool archived(const ::mb::json& row)
{
    return row.contains("archived_at") && row["archived_at"].is_string() && !row["archived_at"].get<std::string>().empty();
}

bool productHasTag(const ::mb::json& product, const std::string& tag)
{
    const auto tags = product.value("tags", ::mb::json::array());
    if (!tags.is_array()) {
        return false;
    }
    for (const auto& entry : tags) {
        if (entry.is_string() && entry.get<std::string>() == tag) {
            return true;
        }
        if (entry.is_object() && entry.value("data", "") == tag) {
            return true;
        }
    }
    return false;
}

bool promoMatches(const ::mb::json& promo, const ::mb::json& product, double qty, const QDateTime& now)
{
    if (!flag(promo, "active", true) || archived(promo)) {
        return false;
    }
    if (qty + 0.0001 < jsonNumber(promo, "min_qty", 0)) {
        return false;
    }
    const auto starts = promo.value("starts_at", "");
    const auto ends = promo.value("ends_at", "");
    if (!starts.empty()) {
        const auto dt = QDateTime::fromString(QString::fromStdString(starts), Qt::ISODate);
        if (dt.isValid() && now < dt) {
            return false;
        }
    }
    if (!ends.empty()) {
        const auto dt = QDateTime::fromString(QString::fromStdString(ends), Qt::ISODate);
        if (dt.isValid() && now > dt) {
            return false;
        }
    }
    const auto scope = promo.value("scope", "all");
    if (scope == "all" || scope.empty()) {
        return true;
    }
    const auto targets = promo.value("targets", ::mb::json::array());
    if (!targets.is_array()) {
        return false;
    }
    if (scope == "products") {
        const auto id = product.value("id", "");
        for (const auto& target : targets) {
            if (target.is_string() && target.get<std::string>() == id) {
                return true;
            }
        }
        return false;
    }
    if (scope == "tag") {
        for (const auto& target : targets) {
            if (target.is_string() && productHasTag(product, target.get<std::string>())) {
                return true;
            }
        }
    }
    return false;
}

double applyKind(const std::string& kind, double value, double listUnit)
{
    if (kind == "percent") {
        return std::max(0.0, listUnit * (1.0 - value / 100.0));
    }
    if (kind == "amount") {
        return std::max(0.0, listUnit - value);
    }
    if (kind == "fixed_price") {
        return std::max(0.0, value);
    }
    return listUnit;
}

struct Quote
{
    ::mb::json lines = ::mb::json::array();
    double subtotal = 0;
    double discount = 0;
    double discountManual = 0;
    double total = 0;
    double profit = 0;
    std::string error;
};

bool manualAuthorized(const ::mb::MantisBase& app, const ::mb::json& auth, const ::mb::json& body, const ::mb::json& business)
{
    if (roleAllowed(auth, kManageRoles)) {
        return true;
    }
    if (!flag(business, "allow_manual_discount", false)) {
        return false;
    }
    const std::string pin = body.value("manager_pin", "");
    if (pin.empty()) {
        return false;
    }
    try {
        for (const auto& teller : listAll(app, "tellers")) {
            const auto role = teller.value("role", "");
            if (role != "admin" && role != "manager") {
                continue;
            }
            const auto stored = teller.value("pin", "");
            if (!stored.empty() && ::mb::verifyPassword(pin, stored)) {
                return true;
            }
        }
    } catch (...) {
        return false;
    }
    return false;
}

Quote priceCart(const ::mb::MantisBase& app, const ::mb::json& body, const ::mb::json& auth)
{
    Quote quote;
    const auto business = loadBusiness(app);
    const bool promosOn = flag(business, "promotions_enabled", false);
    const bool stack = business.value("promo_stack", "best") == "stack";
    const auto now = QDateTime::currentDateTime();
    const auto requested = body.value("products", ::mb::json::array());
    if (!requested.is_array() || requested.empty()) {
        quote.error = "Add at least one item";
        return quote;
    }

    bool wantsManual = false;
    const auto manualLines = body.value("manual_lines", ::mb::json::array());
    const auto ticket = body.value("ticket_discount", ::mb::json::object());
    if (manualLines.is_array() && !manualLines.empty()) {
        wantsManual = true;
    }
    if (ticket.is_object() && jsonNumber(ticket, "value", 0) > 0) {
        wantsManual = true;
    }
    if (wantsManual && !manualAuthorized(app, auth, body, business)) {
        quote.error = "A manager PIN is required for a manual discount";
        return quote;
    }

    std::vector<::mb::json> promos;
    if (promosOn) {
        try {
            promos = listAll(app, "promotion");
        } catch (...) {
            promos.clear();
        }
    }

    struct Draft {
        ::mb::json receipt;
        double listUnit = 0;
        double unit = 0;
        double qty = 0;
        double cost = 0;
        double manualOff = 0;
        std::string label;
        std::string promotionId;
    };
    std::vector<Draft> drafts;

    for (const auto& item : requested) {
        const std::string productId = item.value("id", "");
        const double qty = jsonNumber(item, "quantity", jsonNumber(item, "qty", 0));
        if (productId.empty() || qty <= 0) {
            quote.error = "Each item needs a product and a quantity";
            return quote;
        }
        const auto product = app.entity("product").read(productId);
        if (!product.has_value() || archived(*product)) {
            quote.error = "An item is no longer for sale";
            return quote;
        }
        const double listUnit = jsonNumber(*product, "selling_price", 0);
        double unit = listUnit;
        std::string label;
        std::string promotionId;
        if (promosOn) {
            if (stack) {
                for (const auto& promo : promos) {
                    if (!promoMatches(promo, *product, qty, now)) {
                        continue;
                    }
                    unit = applyKind(promo.value("kind", ""), jsonNumber(promo, "value", 0), unit);
                    if (!label.empty()) {
                        label += " + ";
                    }
                    label += promo.value("name", "Promotion");
                    promotionId = promo.value("id", "");
                }
            } else {
                double best = listUnit;
                for (const auto& promo : promos) {
                    if (!promoMatches(promo, *product, qty, now)) {
                        continue;
                    }
                    const double candidate = applyKind(promo.value("kind", ""), jsonNumber(promo, "value", 0), listUnit);
                    if (candidate < best - 0.0001) {
                        best = candidate;
                        label = promo.value("name", "Promotion");
                        promotionId = promo.value("id", "");
                    }
                }
                unit = best;
            }
        }

        double manualOff = 0;
        if (manualLines.is_array()) {
            for (const auto& manual : manualLines) {
                if (manual.value("id", "") != productId) {
                    continue;
                }
                const double before = unit;
                unit = applyKind(manual.value("kind", "amount"), jsonNumber(manual, "value", 0), unit);
                manualOff += (before - unit) * qty;
                const auto reason = manual.value("reason", "Manual");
                label = label.empty() ? reason : label + " + " + reason;
            }
        }

        Draft draft;
        draft.listUnit = listUnit;
        draft.unit = unit;
        draft.qty = qty;
        draft.cost = jsonNumber(*product, "buying_price", 0);
        draft.manualOff = manualOff;
        draft.label = label;
        draft.promotionId = promotionId;
        // Prefer sku; fall back to barcode. Do not nest .value() calls — the
        // fallback is evaluated eagerly and null barcode fields throw.
        std::string sku = jsonString(*product, "sku");
        if (sku.empty()) {
            sku = jsonString(*product, "barcode");
        }
        draft.receipt = {
            {"id", productId},
            {"name", jsonString(*product, "name")},
            {"unit", jsonString(*product, "unit")},
            {"sku", sku},
            {"quantity", qty},
            {"list_unit_price", listUnit},
            {"selling_price", unit},
            {"unit_cost", draft.cost},
            {"promotion_id", promotionId},
            {"discount_label", label}
        };
        drafts.push_back(draft);
    }

    double netBeforeTicket = 0;
    for (const auto& draft : drafts) {
        netBeforeTicket += draft.unit * draft.qty;
    }
    double ticketOff = 0;
    if (ticket.is_object() && jsonNumber(ticket, "value", 0) > 0 && netBeforeTicket > 0) {
        const auto kind = ticket.value("kind", "amount");
        const double value = jsonNumber(ticket, "value", 0);
        if (kind == "percent") {
            ticketOff = netBeforeTicket * (value / 100.0);
        } else {
            ticketOff = value;
        }
        ticketOff = std::min(ticketOff, netBeforeTicket);
        const auto reason = ticket.value("reason", "Manual");
        const double shareBase = netBeforeTicket;
        for (auto& draft : drafts) {
            const double lineNet = draft.unit * draft.qty;
            const double share = shareBase <= 0 ? 0 : ticketOff * (lineNet / shareBase);
            if (draft.qty > 0) {
                draft.unit = std::max(0.0, (lineNet - share) / draft.qty);
            }
            draft.manualOff += share;
            draft.label = draft.label.empty() ? reason : draft.label + " + " + reason;
            draft.receipt["selling_price"] = draft.unit;
            draft.receipt["discount_label"] = draft.label;
        }
    }

    for (auto& draft : drafts) {
        const double listLine = draft.listUnit * draft.qty;
        const double charged = draft.unit * draft.qty;
        const double lineDiscount = std::max(0.0, listLine - charged);
        draft.receipt["discount_amount"] = lineDiscount;
        quote.lines.push_back(draft.receipt);
        quote.subtotal += listLine;
        quote.discount += lineDiscount;
        quote.discountManual += draft.manualOff;
        quote.total += charged;
        quote.profit += (draft.unit - draft.cost) * draft.qty;
    }
    return quote;
}

::mb::json ensureOpenShift(const ::mb::MantisBase& app, const std::string& teller, const std::string& org)
{
    const auto rows = listAll(app, "shift");
    for (const auto& row : rows) {
        if (jsonString(row, "teller") == teller && jsonString(row, "status") == "open") {
            return row;
        }
    }
    ::mb::json shift = {
        {"teller", teller},
        {"status", "open"},
        {"opening_float", 0},
        {"counted_cash", 0},
        {"expected_cash", 0},
        {"variance", 0},
        {"opened_at", nowIso()},
        {"summary", ::mb::json::object()}
    };
    if (!org.empty()) {
        shift["organization"] = org;
    }
    return app.entity("shift").create(shift);
}

::mb::json findOpenShift(const ::mb::MantisBase& app, const std::string& teller)
{
    for (const auto& row : listAll(app, "shift")) {
        if (jsonString(row, "teller") == teller && jsonString(row, "status") == "open") {
            return row;
        }
    }
    return ::mb::json();
}

bool canAdjustStock(const ::mb::json& user)
{
    if (!user.contains("permissions") || !user["permissions"].is_object()) {
        return false;
    }
    return flag(user["permissions"], "adjust_stock", false);
}

double paymentSum(const ::mb::json& payments)
{
    double paid = 0;
    if (!payments.is_object()) {
        return 0;
    }
    for (auto it = payments.begin(); it != payments.end(); ++it) {
        if (it.value().is_object()) {
            paid += jsonNumber(it.value(), "amount", 0);
        } else if (it.value().is_number()) {
            paid += it.value().get<double>();
        }
    }
    return paid;
}

} // namespace

void applyStockDelta(const ::mb::MantisBase& app,
                     const std::string& productId,
                     double delta,
                     const std::string& reason,
                     const std::string& salesId,
                     const std::string& teller,
                     const std::string& org)
{
    if (productId.empty() || std::abs(delta) < 0.0000001) {
        return;
    }
    const auto product = app.entity("product").read(productId);
    if (!product.has_value()) {
        return;
    }
    const auto kind = product->value("kind", "goods");
    if (!flag(*product, "track_stock", true) || kind == "service") {
        return;
    }
    const double next = jsonNumber(*product, "stock", 0) + delta;
    app.entity("product").update(productId, {{"stock", next}});
    ::mb::json movement = {
        {"product_id", productId},
        {"sales_id", salesId},
        {"reason", reason},
        {"qty_delta", delta},
        {"balance_after", next},
        {"teller", teller}
    };
    if (!org.empty()) {
        movement["organization"] = org;
    }
    app.entity("stock_movement").create(movement);
}

void registerCommerceRoutes(::mb::MantisBase& app)
{
    auto& router = app.router();

    router.Get("/fn/setup-status", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        bool needsSetup = true;
        bool allowSignup = false;
        try {
            needsSetup = req.mbApp().entity("tellers").isEmpty();
            allowSignup = flag(loadBusiness(req.mbApp()), "allow_self_signup", false);
        } catch (...) {
            needsSetup = true;
        }
        res.sendJSON(200, {{"needs_setup", needsSetup}, {"allow_self_signup", allowSignup}});
    });

    router.Get("/fn/staff-roster", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        ::mb::json items = ::mb::json::array();
        try {
            for (const auto& row : listAll(req.mbApp(), "tellers")) {
                if (!flag(row, "active", true)) {
                    continue;
                }
                const bool hasPin = row.contains("pin") && row["pin"].is_string() && !row["pin"].get<std::string>().empty();
                items.push_back(::mb::json{
                    {"id", row.value("id", "")},
                    {"name", row.value("name", "")},
                    {"role", row.value("role", "cashier")},
                    {"has_pin", hasPin}
                });
            }
        } catch (const std::exception& e) {
            res.sendJSON(500, {{"message", e.what()}});
            return;
        }
        res.sendJSON(200, {{"items", items}});
    });

    router.Post("/fn/setup", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        try {
            if (!req.mbApp().entity("tellers").isEmpty()) {
                res.sendJSON(409, {{"message", "An owner already exists"}});
                return;
            }
            const auto body = req.jsonBody();
            const std::string name = body.value("name", "");
            const std::string email = body.value("email", "");
            const std::string password = body.value("password", "");
            if (name.size() < 3 || email.find('@') == std::string::npos || password.size() < 8) {
                res.sendJSON(400, {{"message", "Name, email, and a password of 8 characters are required"}});
                return;
            }
            auto created = req.mbApp().entity("tellers").create({
                {"name", name},
                {"email", email},
                {"password", password},
                {"role", "admin"},
                {"active", true},
                {"reset_password_on_login", false}
            });
            res.sendJSON(200, {{"user", publicUser(created)}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    });

    router.Post("/fn/signup", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        try {
            if (!flag(loadBusiness(req.mbApp()), "allow_self_signup", false)) {
                res.sendJSON(403, {{"message", "Self signup is turned off"}});
                return;
            }
            const auto body = req.jsonBody();
            const std::string name = body.value("name", "");
            const std::string email = body.value("email", "");
            const std::string password = body.value("password", "");
            if (name.size() < 3 || email.find('@') == std::string::npos || password.size() < 8) {
                res.sendJSON(400, {{"message", "Name, email, and a password of 8 characters are required"}});
                return;
            }
            ::mb::json row = {
                {"name", name},
                {"email", email},
                {"password", password},
                {"role", "cashier"},
                {"active", true},
                {"reset_password_on_login", false}
            };
            if (body.contains("mobile")) {
                row["mobile"] = body["mobile"];
            }
            auto created = req.mbApp().entity("tellers").create(row);
            res.sendJSON(200, {{"user", publicUser(created)}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    });

    // Passwords use POST /api/v1/auth/tellers/login. This route only checks a till PIN.
    router.Post("/fn/pin-login", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        try {
            const auto body = req.jsonBody();
            const std::string identity = jsonString(body, "identity");
            const std::string secret = jsonString(body, "secret");
            if (identity.empty() || secret.size() < 4 || secret.size() > 8) {
                res.sendJSON(400, {{"message", "Enter the email and a PIN"}});
                return;
            }
            auto user = req.mbApp().entity("tellers").queryFromCols(identity, {"email"});
            if (!user.has_value()) {
                user = req.mbApp().entity("tellers").read(identity);
            }
            if (!user.has_value()) {
                res.sendJSON(401, {{"message", "Login failed"}});
                return;
            }
            if (!flag(*user, "active", true)) {
                res.sendJSON(403, {{"message", "This account is on hold. Contact an admin."}});
                return;
            }
            const auto pin = jsonString(*user, "pin");
            if (pin.empty() || !::mb::verifyPassword(secret, pin)) {
                res.sendJSON(401, {{"message", "Login failed"}});
                return;
            }
            const auto id = jsonString(*user, "id");
            const auto token = req.mbApp().auth().createToken({{"id", id}, {"entity", "tellers"}}, -1);
            res.sendJSON(200, {{"token", token}, {"user", publicUser(*user)}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    });

    router.Get("/fn/shift", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        const auto tellerId = authUserId(req.get<::mb::json>("auth", ::mb::json::object()));
        try {
            for (const auto& row : listAll(req.mbApp(), "shift")) {
                if (jsonString(row, "teller") == tellerId && jsonString(row, "status") == "open") {
                    res.sendJSON(200, {
                        {"open", true},
                        {"id", jsonString(row, "id")},
                        {"opening_float", jsonNumber(row, "opening_float", 0)},
                        {"opened_at", jsonString(row, "opened_at")}
                    });
                    return;
                }
            }
            res.sendJSON(200, {{"open", false}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/shift-open", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kSellRoles)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto tellerId = authUserId(auth);
            const double opening = jsonNumber(req.jsonBody(), "opening_float", 0);
            auto shift = ensureOpenShift(req.mbApp(), tellerId, authOrg(auth));
            if (jsonNumber(shift, "opening_float", 0) == 0 && opening > 0) {
                shift = req.mbApp().entity("shift").update(jsonString(shift, "id"), {{"opening_float", opening}});
            }
            res.sendJSON(200, {
                {"open", true},
                {"id", jsonString(shift, "id")},
                {"opening_float", jsonNumber(shift, "opening_float", 0)},
                {"opened_at", jsonString(shift, "opened_at")}
            });
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/stock-adjust", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto tellerId = authUserId(auth);
            const auto user = req.mbApp().entity("tellers").read(tellerId);
            const auto role = user.has_value() ? jsonString(*user, "role") : authRole(auth);
            const bool manager = role == "admin" || role == "manager" || role == "stock_manager";
            const bool tellerAllowed = role == "cashier" && user.has_value() && canAdjustStock(*user);
            if (!manager && !tellerAllowed) {
                res.sendJSON(403, {{"message", "You do not have access to change stock"}});
                return;
            }
            const auto body = req.jsonBody();
            const auto productId = jsonString(body, "product_id");
            if (productId.empty() || !body.contains("stock") || !body["stock"].is_number()) {
                res.sendJSON(400, {{"message", "Choose a product and enter the counted stock"}});
                return;
            }
            const auto product = req.mbApp().entity("product").read(productId);
            if (!product.has_value()) {
                res.sendJSON(404, {{"message", "Product was not found"}});
                return;
            }
            const double next = body["stock"].get<double>();
            const double delta = next - jsonNumber(*product, "stock", 0);
            applyStockDelta(req.mbApp(), productId, delta, "count", "", tellerId, authOrg(auth));
            res.sendJSON(200, {{"id", productId}, {"stock", next}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    // Admin write-off: reduce on-hand stock for spillage, expiry, or other loss.
    // Kept separate from /fn/stock-adjust so counted stock updates stay unchanged.
    router.Post("/fn/stock-teardown", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, {"admin"})) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto tellerId = authUserId(auth);
            const auto body = req.jsonBody();
            const auto productId = jsonString(body, "product_id");
            const auto reasonRaw = jsonString(body, "reason");
            const auto note = jsonString(body, "note");
            if (productId.empty()) {
                res.sendJSON(400, {{"message", "Choose a product to write off"}});
                return;
            }
            if (!body.contains("qty") || !body["qty"].is_number()) {
                res.sendJSON(400, {{"message", "Enter how much stock to write off"}});
                return;
            }
            const double qty = body["qty"].get<double>();
            if (qty <= 0) {
                res.sendJSON(400, {{"message", "Write-off quantity must be more than zero"}});
                return;
            }

            std::string reason = reasonRaw;
            if (reason != "spillage" && reason != "expiry" && reason != "other") {
                res.sendJSON(400, {{"message", "Pick a write-off reason: spillage, expiry, or other"}});
                return;
            }
            if (reason == "other" && !note.empty()) {
                reason = "other: " + note;
            }

            const auto product = req.mbApp().entity("product").read(productId);
            if (!product.has_value()) {
                res.sendJSON(404, {{"message", "Product was not found"}});
                return;
            }
            const double current = jsonNumber(*product, "stock", 0);
            if (qty > current) {
                res.sendJSON(400, {{"message", "Write-off quantity cannot be more than quantity on hand"}});
                return;
            }

            applyStockDelta(req.mbApp(), productId, -qty, reason, "", tellerId, authOrg(auth));
            const double next = current - qty;
            res.sendJSON(200, {
                {"id", productId},
                {"stock", next},
                {"qty", qty},
                {"reason", reason}
            });
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/change-password", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto body = req.jsonBody();
            const auto id = authUserId(auth);
            const auto user = req.mbApp().entity("tellers").read(id);
            if (!user.has_value()) {
                res.sendJSON(401, {{"message", "Login failed"}});
                return;
            }
            const auto oldPassword = jsonString(body, "oldPassword");
            const auto password = jsonString(body, "password");
            const auto hash = storedPasswordHash(req.mbApp(), id);
            if (password.size() < 8 || hash.empty() || !::mb::verifyPassword(oldPassword, hash)) {
                res.sendJSON(400, {{"message", "The current password does not match"}});
                return;
            }
            auto updated = req.mbApp().entity("tellers").update(id, {
                {"password", password},
                {"reset_password_on_login", false}
            });
            res.sendJSON(200, publicUser(updated));
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    // Signed-in till reset. No current password and no email, for counters without SMTP.
    router.Post("/fn/set-own-password", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto body = req.jsonBody();
            const auto password = jsonString(body, "password");
            const auto confirm = jsonString(body, "passwordConfirm");
            if (password.size() < 8 || password != confirm) {
                res.sendJSON(400, {{"message", "Enter the same new password twice, at least 8 characters"}});
                return;
            }
            auto updated = req.mbApp().entity("tellers").update(authUserId(auth), {
                {"password", password},
                {"reset_password_on_login", false}
            });
            res.sendJSON(200, publicUser(updated));
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/mail", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            res.sendJSON(200, mailStatus(req.mbApp()));
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/mail", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            int port = static_cast<int>(jsonNumber(body, "port", 587));
            if (port < 1 || port > 65535) {
                port = 587;
            }
            const ::mb::json smtp = {
                {"host", jsonString(body, "host")},
                {"port", port},
                {"user", jsonString(body, "user")},
                {"password", jsonString(body, "password")},
                {"from", jsonString(body, "from")},
                {"tls", flag(body, "tls", true)}
            };
            req.mbApp().settings().setScriptingValue("smtp", smtp);
            res.sendJSON(200, mailStatus(req.mbApp()));
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/mail-test", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto to = jsonString(req.jsonBody(), "to");
            if (to.find('@') == std::string::npos) {
                res.sendJSON(400, {{"message", "Enter an email address to send the test to"}});
                return;
            }
            req.mbApp().mailer().sendTest(to);
            res.sendJSON(200, {{"sent", true}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/staff", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            ::mb::json items = ::mb::json::array();
            for (const auto& row : listAll(req.mbApp(), "tellers")) {
                const bool hasPin = row.contains("pin") && row["pin"].is_string() && !row["pin"].get<std::string>().empty();
                items.push_back(::mb::json{
                    {"id", jsonString(row, "id")},
                    {"name", jsonString(row, "name")},
                    {"email", jsonString(row, "email")},
                    {"role", jsonString(row, "role", "cashier")},
                    {"active", flag(row, "active", true)},
                    {"has_pin", hasPin},
                    {"adjust_stock", canAdjustStock(row)}
                });
            }
            res.sendJSON(200, {{"items", items}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/staff-save", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            const std::string id = jsonString(body, "id");
            const std::string name = jsonString(body, "name");
            const std::string email = jsonString(body, "email");
            std::string role = jsonString(body, "role");
            const std::string password = jsonString(body, "password");
            const std::string pin = jsonString(body, "pin");
            const bool active = !body.contains("active") || flag(body, "active", true);
            const bool knownRole = role == "admin" || role == "manager" || role == "cashier" || role == "stock_manager";
            if (name.size() < 3 || email.find('@') == std::string::npos || !knownRole) {
                res.sendJSON(400, {{"message", "Name, email, and a role are required"}});
                return;
            }
            if (!pin.empty() && (pin.size() < 4 || pin.size() > 8)) {
                res.sendJSON(400, {{"message", "PIN must be 4 to 8 characters"}});
                return;
            }
            const bool setStock = body.contains("adjust_stock");
            const ::mb::json permissions = {{"adjust_stock", role == "cashier" && flag(body, "adjust_stock", false)}};
            ::mb::json saved;
            if (id.empty()) {
                if (password.size() < 8) {
                    res.sendJSON(400, {{"message", "A new person needs a password of 8 characters"}});
                    return;
                }
                saved = req.mbApp().entity("tellers").create({
                    {"name", name},
                    {"email", email},
                    {"password", password},
                    {"role", role},
                    {"active", active},
                    {"reset_password_on_login", false},
                    {"permissions", permissions}
                });
            } else {
                ::mb::json patch = {
                    {"name", name},
                    {"email", email},
                    {"role", role},
                    {"active", active}
                };
                if (setStock) {
                    patch["permissions"] = permissions;
                }
                if (password.size() >= 8) {
                    patch["password"] = password;
                } else if (!password.empty()) {
                    res.sendJSON(400, {{"message", "A replacement password needs 8 characters"}});
                    return;
                }
                saved = req.mbApp().entity("tellers").update(id, patch);
            }
            if (!pin.empty()) {
                saved = req.mbApp().entity("tellers").update(jsonString(saved, "id"), {{"pin", ::mb::hashPassword(pin)}});
            }
            const bool hasPin = saved.contains("pin") && saved["pin"].is_string() && !saved["pin"].get<std::string>().empty();
            res.sendJSON(200, {
                {"id", jsonString(saved, "id")},
                {"name", jsonString(saved, "name")},
                {"email", jsonString(saved, "email")},
                {"role", jsonString(saved, "role")},
                {"active", flag(saved, "active", true)},
                {"has_pin", hasPin},
                {"adjust_stock", canAdjustStock(saved)}
            });
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/staff-delete", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const std::string id = jsonString(req.jsonBody(), "id");
            if (id.empty()) {
                res.sendJSON(400, {{"message", "Choose a person to remove"}});
                return;
            }
            if (id == authUserId(auth)) {
                res.sendJSON(400, {{"message", "You cannot remove your own account"}});
                return;
            }
            req.mbApp().entity("tellers").remove(id);
            res.sendJSON(200, {{"id", id}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/set-pin", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto body = req.jsonBody();
            std::string target = body.value("id", authUserId(auth));
            if (target != authUserId(auth) && !roleAllowed(auth, kManageRoles)) {
                res.sendJSON(403, {{"message", "You do not have access to this feature"}});
                return;
            }
            const std::string pin = body.value("pin", "");
            if (pin.size() < 4 || pin.size() > 8) {
                res.sendJSON(400, {{"message", "PIN must be 4 to 8 characters"}});
                return;
            }
            req.mbApp().entity("tellers").update(target, {{"pin", ::mb::hashPassword(pin)}});
            res.sendJSON(200, {{"message", "PIN saved"}});
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/business", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kAnyStaff)) {
            return;
        }
        res.sendJSON(200, loadBusiness(req.mbApp()));
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/business", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            auto current = loadBusiness(req.mbApp());
            const auto body = req.jsonBody();
            const auto id = current.value("id", "");
            if (id.empty()) {
                res.sendJSON(500, {{"message", "Business record is missing"}});
                return;
            }
            ::mb::json patch = ::mb::json::object();
            const char* keys[] = {
                "vertical", "currency", "allow_self_signup", "loyalty_enabled", "loyalty_earn_rate",
                "loyalty_redeem_value", "loyalty_min_redeem", "promotions_enabled", "allow_manual_discount",
                "promo_stack", "recipes_enabled", "payment_modes", "profile"
            };
            for (const char* key : keys) {
                if (body.contains(key)) {
                    patch[key] = body[key];
                }
            }
            if (patch.contains("vertical")) {
                const auto vertical = patch.value("vertical", "shop");
                if (vertical != "shop" && vertical != "restaurant" && vertical != "service") {
                    res.sendJSON(400, {{"message", "Unknown business type"}});
                    return;
                }
            }
            auto updated = req.mbApp().entity("business").update(id, patch);
            res.sendJSON(200, updated);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/sell-catalog", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kSellRoles)) {
            return;
        }
        const auto query = QString::fromStdString(req.queryParamValue("q")).trimmed().toLower();
        ::mb::json items = ::mb::json::array();
        ::mb::json tags = ::mb::json::array();
        std::vector<std::string> seenTags;
        try {
            for (const auto& product : listAll(req.mbApp(), "product")) {
                if (archived(product)) {
                    continue;
                }
                const auto tagList = product.value("tags", ::mb::json::array());
                if (tagList.is_array()) {
                    for (const auto& tag : tagList) {
                        std::string value;
                        if (tag.is_string()) {
                            value = tag.get<std::string>();
                        } else if (tag.is_object()) {
                            value = tag.value("data", "");
                        }
                        if (!value.empty() && std::find(seenTags.begin(), seenTags.end(), value) == seenTags.end()) {
                            seenTags.push_back(value);
                            tags.push_back(::mb::json(value));
                        }
                    }
                }
                if (!query.isEmpty()) {
                    const auto hay = QString::fromStdString(
                                         product.value("name", "") + " " + product.value("unit", "") + " "
                                         + product.value("barcode", "") + " " + product.value("sku", ""))
                                         .toLower();
                    bool tagHit = false;
                    for (const auto& tag : seenTags) {
                        if (QString::fromStdString(tag).toLower().contains(query) && productHasTag(product, tag)) {
                            tagHit = true;
                            break;
                        }
                    }
                    if (!hay.contains(query) && !tagHit) {
                        continue;
                    }
                }
                if (items.size() >= 100) {
                    continue;
                }
                items.push_back(::mb::json{
                    {"id", product.value("id", "")},
                    {"name", product.value("name", "")},
                    {"unit", product.value("unit", "")},
                    {"barcode", product.value("barcode", "")},
                    {"sku", product.value("sku", "")},
                    {"selling_price", jsonNumber(product, "selling_price", 0)},
                    {"stock", jsonNumber(product, "stock", 0)},
                    {"tags", product.value("tags", ::mb::json::array())}
                });
            }
        } catch (const std::exception& e) {
            res.sendJSON(500, {{"message", e.what()}});
            return;
        }
        res.sendJSON(200, {{"items", items}, {"tags", tags}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/quote", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kSellRoles)) {
            return;
        }
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        const auto quote = priceCart(req.mbApp(), req.jsonBody(), auth);
        if (!quote.error.empty()) {
            res.sendJSON(400, {{"message", quote.error}});
            return;
        }
        res.sendJSON(200, {
            {"products", quote.lines},
            {"subtotal", quote.subtotal},
            {"discount", quote.discount},
            {"totals", quote.total},
            {"profit", quote.profit}
        });
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/checkout", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kSellRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const std::string org = authOrg(auth);
            const std::string tellerId = authUserId(auth);
            const auto quote = priceCart(req.mbApp(), body, auth);
            if (!quote.error.empty()) {
                res.sendJSON(400, {{"message", quote.error}});
                return;
            }
            const double clientTotals = jsonNumber(body, "totals", quote.total);
            if (std::abs(clientTotals - quote.total) > 0.05) {
                res.sendJSON(409, {
                    {"message", "Prices changed. Review the total and take payment again."},
                    {"server_total", quote.total},
                    {"products", quote.lines}
                });
                return;
            }
            const auto payments = body.value("payments", ::mb::json::object());
            if (std::abs(paymentSum(payments) - quote.total) > 0.05) {
                res.sendJSON(400, {{"message", "Payments must match the amount due"}});
                return;
            }

            const auto business = loadBusiness(req.mbApp());
            std::string customerId = body.value("customer_id", "");
            double pointsRedeem = jsonNumber(body, "loyalty_points", 0);
            double loyaltyMoney = 0;
            if (flag(business, "loyalty_enabled", false) && pointsRedeem > 0 && !customerId.empty()) {
                const auto customer = req.mbApp().entity("customer").read(customerId);
                if (!customer.has_value()) {
                    res.sendJSON(400, {{"message", "Customer was not found"}});
                    return;
                }
                const double balance = jsonNumber(*customer, "loyalty_points", 0);
                const double minRedeem = jsonNumber(business, "loyalty_min_redeem", 0);
                const double redeemValue = jsonNumber(business, "loyalty_redeem_value", 1);
                if (pointsRedeem > balance + 0.001 || (minRedeem > 0 && pointsRedeem < minRedeem)) {
                    res.sendJSON(400, {{"message", "Those points cannot be redeemed"}});
                    return;
                }
                loyaltyMoney = pointsRedeem * redeemValue;
                const double paidLoyalty = payments.contains("loyalty") && payments["loyalty"].is_object()
                        ? jsonNumber(payments["loyalty"], "amount", 0)
                        : 0;
                if (std::abs(paidLoyalty - loyaltyMoney) > 0.05 || loyaltyMoney > quote.total + 0.05) {
                    res.sendJSON(400, {{"message", "Loyalty payment does not match the points"}});
                    return;
                }
            }

            std::string creditCreditorId;
            std::string creditCreditorName;
            double creditAmount = 0;
            if (payments.contains("credit") && payments["credit"].is_object()) {
                const auto& creditPay = payments["credit"];
                creditAmount = jsonNumber(creditPay, "amount", 0);
                if (creditAmount > 0) {
                    const auto data = creditPay.value("data", ::mb::json::object());
                    creditCreditorId = data.value("creditor_id", "");
                    creditCreditorName = data.value("creditor_name", "");
                    if (creditCreditorId.empty()) {
                        res.sendJSON(400, {{"message", "Credit payment requires an approved creditor"}});
                        return;
                    }
                    const auto creditor = req.mbApp().entity("creditors").read(creditCreditorId);
                    if (!creditor.has_value() || !flag(*creditor, "approved", false)) {
                        res.sendJSON(400, {{"message", "Creditor is not approved for credit sales"}});
                        return;
                    }
                    if (creditCreditorName.empty()) {
                        creditCreditorName = creditor->value("name", "");
                    }
                }
            }

            bool creditNeedsSignOff = false;
            if (payments.is_object()) {
                for (auto it = payments.begin(); it != payments.end(); ++it) {
                    if (!it.value().is_object()) {
                        continue;
                    }
                    const auto& pay = it.value();
                    const std::string kind = pay.value("kind", pay.value("type", it.key()));
                    if (kind != "credit" && it.key() != "credit") {
                        continue;
                    }
                    const auto data = pay.value("data", ::mb::json::object());
                    const double cap = data.is_object() ? jsonNumber(data, "credit_cap", 0) : 0;
                    if (cap > 0 && jsonNumber(pay, "amount", 0) > cap + 0.001) {
                        creditNeedsSignOff = true;
                    }
                }
            }
            if (creditNeedsSignOff && !manualAuthorized(req.mbApp(), auth, body, business)) {
                res.sendJSON(400, {{"message", "A manager PIN is required for credit above the limit"}});
                return;
            }

            const auto shift = findOpenShift(req.mbApp(), tellerId);
            if (!shift.is_object()) {
                res.sendJSON(400, {{"message", "Open a shift before selling"}});
                return;
            }
            const auto saleCount = listAll(req.mbApp(), "sales").size() + 1;
            ::mb::json salesData = {
                {"totals", quote.total},
                {"total", quote.total},
                {"subtotal", quote.subtotal},
                {"discount", quote.discount},
                {"discount_manual", quote.discountManual},
                {"tax", 0},
                {"profit", quote.profit},
                {"payments", payments},
                {"teller", tellerId},
                {"status", "completed"},
                {"number", std::to_string(saleCount)},
                {"shift_id", jsonString(shift, "id")},
                {"customer_id", customerId},
                {"loyalty_earned", 0},
                {"loyalty_redeemed", pointsRedeem}
            };
            if (!org.empty()) {
                salesData["organization"] = org;
            }
            auto salesRecord = req.mbApp().entity("sales").create(salesData);
            const auto salesId = salesRecord.value("id", "");

            const bool service = business.value("vertical", "shop") == "service";
            int lineNo = 1;
            for (const auto& line : quote.lines) {
                ::mb::json row = {
                    {"sales_id", salesId},
                    {"line_no", lineNo++},
                    {"product_id", line.value("id", "")},
                    {"sku", line.value("sku", "")},
                    {"name", line.value("name", "")},
                    {"unit", line.value("unit", "")},
                    {"qty", jsonNumber(line, "quantity", 0)},
                    {"list_unit_price", jsonNumber(line, "list_unit_price", 0)},
                    {"discount_amount", jsonNumber(line, "discount_amount", 0)},
                    {"unit_price", jsonNumber(line, "selling_price", 0)},
                    {"discount_label", line.value("discount_label", "")},
                    {"promotion_id", line.value("promotion_id", "")},
                    {"unit_cost", jsonNumber(line, "unit_cost", 0)},
                    {"tax_rate", 0}
                };
                if (!org.empty()) {
                    row["organization"] = org;
                }
                req.mbApp().entity("sale_line").create(row);
                if (!service) {
                    applyStockDelta(req.mbApp(), line.value("id", ""), -jsonNumber(line, "quantity", 0),
                                    "sale", salesId, tellerId, org);
                }
            }

            if (creditAmount > 0 && !creditCreditorId.empty()) {
                const auto creditor = req.mbApp().entity("creditors").read(creditCreditorId);
                const double previous = creditor.has_value() ? jsonNumber(*creditor, "balance", 0) : 0;
                const double balanceAfter = previous + creditAmount;
                ::mb::json ledger = {
                    {"creditor_id", creditCreditorId},
                    {"creditor_name", creditCreditorName},
                    {"sales_id", salesId},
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

            if (flag(business, "loyalty_enabled", false) && !customerId.empty()) {
                const auto customer = req.mbApp().entity("customer").read(customerId);
                double points = customer.has_value() ? jsonNumber(*customer, "loyalty_points", 0) : 0;
                if (pointsRedeem > 0) {
                    points -= pointsRedeem;
                    ::mb::json redeem = {
                        {"customer_id", customerId},
                        {"sales_id", salesId},
                        {"entry_type", "redeem"},
                        {"points", pointsRedeem},
                        {"balance_after", points},
                        {"teller", tellerId},
                        {"notes", "Redeemed at checkout"}
                    };
                    if (!org.empty()) {
                        redeem["organization"] = org;
                    }
                    req.mbApp().entity("loyalty_ledger").create(redeem);
                }
                double earnBase = 0;
                if (payments.is_object()) {
                    for (auto it = payments.begin(); it != payments.end(); ++it) {
                        if (it.key() == "credit" || it.key() == "loyalty") {
                            continue;
                        }
                        if (it.value().is_object()) {
                            earnBase += jsonNumber(it.value(), "amount", 0);
                        }
                    }
                }
                const double earned = std::floor(earnBase * jsonNumber(business, "loyalty_earn_rate", 0));
                if (earned > 0) {
                    points += earned;
                    ::mb::json earn = {
                        {"customer_id", customerId},
                        {"sales_id", salesId},
                        {"entry_type", "earn"},
                        {"points", earned},
                        {"balance_after", points},
                        {"teller", tellerId},
                        {"notes", "Earned on paid amount"}
                    };
                    if (!org.empty()) {
                        earn["organization"] = org;
                    }
                    req.mbApp().entity("loyalty_ledger").create(earn);
                    salesRecord["loyalty_earned"] = earned;
                    req.mbApp().entity("sales").update(salesId, {{"loyalty_earned", earned}});
                }
                req.mbApp().entity("customer").update(customerId, {{"loyalty_points", points}});
            }

            salesRecord["products"] = quote.lines;
            salesRecord["payments"] = payments;
            res.sendJSON(200, salesRecord);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/product-archive", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        try {
            const auto id = req.jsonBody().value("id", "");
            if (id.empty() || !req.mbApp().entity("product").read(id).has_value()) {
                res.sendJSON(404, {{"message", "Product was not found"}});
                return;
            }
            auto updated = req.mbApp().entity("product").update(id, {{"archived_at", nowIso()}});
            res.sendJSON(200, updated);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/void-sale", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto salesId = req.jsonBody().value("sales_id", "");
            const auto sale = req.mbApp().entity("sales").read(salesId);
            if (!sale.has_value()) {
                res.sendJSON(404, {{"message", "Sale was not found"}});
                return;
            }
            if (sale->value("status", "completed") == "voided") {
                res.sendJSON(400, {{"message", "Sale is already voided"}});
                return;
            }
            const auto org = authOrg(auth);
            for (const auto& line : listAll(req.mbApp(), "sale_line")) {
                if (line.value("sales_id", "") != salesId) {
                    continue;
                }
                applyStockDelta(req.mbApp(), line.value("product_id", ""), jsonNumber(line, "qty", 0),
                                "void", salesId, authUserId(auth), org);
            }
            auto updated = req.mbApp().entity("sales").update(salesId, {{"status", "voided"}});
            res.sendJSON(200, updated);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/close-day", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
            const auto tellerId = authUserId(auth);
            ::mb::json shift = ::mb::json::object();
            for (const auto& row : listAll(req.mbApp(), "shift")) {
                if (jsonString(row, "status") == "open" && (jsonString(row, "teller") == tellerId || shift.empty())) {
                    if (jsonString(row, "teller") == tellerId) {
                        shift = row;
                        break;
                    }
                    if (shift.empty()) {
                        shift = row;
                    }
                }
            }
            if (shift.empty() || jsonString(shift, "id").empty()) {
                res.sendJSON(400, {{"message", "There is no open day to close"}});
                return;
            }
            const auto shiftId = jsonString(shift, "id");
            double cash = jsonNumber(shift, "opening_float", 0);
            double discount = 0;
            double discountManual = 0;
            double voids = 0;
            ::mb::json tenders = ::mb::json::object();
            for (const auto& sale : listAll(req.mbApp(), "sales")) {
                if (jsonString(sale, "shift_id") != shiftId) {
                    continue;
                }
                if (jsonString(sale, "status", "completed") == "voided") {
                    voids += jsonNumber(sale, "totals", 0);
                    continue;
                }
                discount += jsonNumber(sale, "discount", 0);
                discountManual += jsonNumber(sale, "discount_manual", 0);
                const auto payments = sale.value("payments", ::mb::json::object());
                if (!payments.is_object()) {
                    continue;
                }
                for (auto it = payments.begin(); it != payments.end(); ++it) {
                    const double amount = it.value().is_object() ? jsonNumber(it.value(), "amount", 0) : 0;
                    tenders[it.key()] = jsonNumber(tenders, it.key().c_str(), 0) + amount;
                    if (it.key() == "cash") {
                        cash += amount;
                    }
                }
            }
            const double counted = jsonNumber(req.jsonBody(), "counted_cash", cash);
            ::mb::json summary = {
                {"tenders", tenders},
                {"discount", discount},
                {"discount_manual", discountManual},
                {"discount_automatic", std::max(0.0, discount - discountManual)},
                {"voids", voids}
            };
            auto updated = req.mbApp().entity("shift").update(shiftId, {
                {"status", "closed"},
                {"closed_at", nowIso()},
                {"counted_cash", counted},
                {"expected_cash", cash},
                {"variance", counted - cash},
                {"summary", summary}
            });
            res.sendJSON(200, updated);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/dashboard/summary", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        const auto today = QDate::currentDate();
        double todaySales = 0;
        double yesterdaySales = 0;
        double expectedCash = 0;
        bool dayOpen = false;
        double openingFloat = 0;
        std::string openedAt;
        try {
            for (const auto& sale : listAll(req.mbApp(), "sales")) {
                if (jsonString(sale, "status", "completed") == "voided") {
                    continue;
                }
                const auto created = QDateTime::fromString(QString::fromStdString(sale.value("created", "")), Qt::ISODate);
                if (!created.isValid()) {
                    continue;
                }
                const double totals = jsonNumber(sale, "totals", 0);
                if (created.date() == today) {
                    todaySales += totals;
                    const auto payments = sale.value("payments", ::mb::json::object());
                    if (payments.is_object() && payments.contains("cash") && payments["cash"].is_object()) {
                        expectedCash += jsonNumber(payments["cash"], "amount", 0);
                    }
                } else if (created.date() == today.addDays(-1)) {
                    yesterdaySales += totals;
                }
            }
            for (const auto& shift : listAll(req.mbApp(), "shift")) {
                if (jsonString(shift, "status") == "open") {
                    dayOpen = true;
                    if (openedAt.empty()) {
                        openingFloat = jsonNumber(shift, "opening_float", 0);
                        openedAt = jsonString(shift, "opened_at");
                    }
                    expectedCash += jsonNumber(shift, "opening_float", 0);
                }
            }
            double openCredit = 0;
            int lowStock = 0;
            for (const auto& customer : listAll(req.mbApp(), "customer")) {
                if (flag(customer, "credit_enabled", false)) {
                    openCredit += jsonNumber(customer, "balance", 0);
                }
            }
            for (const auto& product : listAll(req.mbApp(), "product")) {
                if (archived(product)) {
                    continue;
                }
                const double level = jsonNumber(product, "reorder_level", 0);
                if (level > 0 && jsonNumber(product, "stock", 0) <= level) {
                    lowStock++;
                }
            }
            res.sendJSON(200, {
                {"today_sales", todaySales},
                {"yesterday_sales", yesterdaySales},
                {"expected_cash", expectedCash},
                {"open_credit", openCredit},
                {"low_stock", lowStock},
                {"day_open", dayOpen},
                {"opening_float", openingFloat},
                {"opened_at", openedAt}
            });
        } catch (const std::exception& e) {
            res.sendJSON(500, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/price-list", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
        ::mb::json items = ::mb::json::array();
        try {
            for (const auto& product : listAll(req.mbApp(), "product")) {
                if (archived(product)) {
                    continue;
                }
                ::mb::json body = {{"products", ::mb::json::array({{{"id", product.value("id", "")}, {"quantity", 1}}})}};
                const auto quote = priceCart(req.mbApp(), body, auth);
                double nowPrice = jsonNumber(product, "selling_price", 0);
                if (quote.error.empty() && !quote.lines.empty()) {
                    nowPrice = jsonNumber(quote.lines.front(), "selling_price", nowPrice);
                }
                items.push_back(::mb::json{
                    {"name", product.value("name", "")},
                    {"unit", product.value("unit", "")},
                    {"shelf_price", jsonNumber(product, "selling_price", 0)},
                    {"now_price", nowPrice}
                });
            }
        } catch (const std::exception& e) {
            res.sendJSON(500, {{"message", e.what()}});
            return;
        }
        res.sendJSON(200, {{"items", items}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/low-stock", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        ::mb::json items = ::mb::json::array();
        for (const auto& product : listAll(req.mbApp(), "product")) {
            if (archived(product)) {
                continue;
            }
            const double level = jsonNumber(product, "reorder_level", 0);
            const double stock = jsonNumber(product, "stock", 0);
            if (level > 0 && stock <= level) {
                items.push_back(::mb::json{
                    {"id", product.value("id", "")},
                    {"name", product.value("name", "")},
                    {"unit", product.value("unit", "")},
                    {"stock", stock},
                    {"reorder_level", level}
                });
            }
        }
        res.sendJSON(200, {{"items", items}, {"count", items.size()}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/promotions", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        ::mb::json items = ::mb::json::array();
        for (const auto& row : listAll(req.mbApp(), "promotion")) {
            if (!archived(row)) {
                items.push_back(row);
            }
        }
        res.sendJSON(200, {{"items", items}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/promotion-save", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            const auto name = body.value("name", "");
            const auto kind = body.value("kind", "percent");
            if (name.empty() || (kind != "percent" && kind != "amount" && kind != "fixed_price")) {
                res.sendJSON(400, {{"message", "Name and a percent, amount, or fixed price are required"}});
                return;
            }
            ::mb::json row = {
                {"name", name},
                {"kind", kind},
                {"value", jsonNumber(body, "value", 0)},
                {"scope", body.value("scope", "all")},
                {"targets", body.value("targets", ::mb::json::array())},
                {"min_qty", jsonNumber(body, "min_qty", 0)},
                {"starts_at", body.value("starts_at", "")},
                {"ends_at", body.value("ends_at", "")},
                {"active", flag(body, "active", true)}
            };
            const auto org = authOrg(req.get<::mb::json>("auth", ::mb::json::object()));
            if (!org.empty()) {
                row["organization"] = org;
            }
            const auto id = body.value("id", "");
            auto saved = id.empty()
                    ? req.mbApp().entity("promotion").create(row)
                    : req.mbApp().entity("promotion").update(id, row);
            res.sendJSON(200, saved);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/import-stock", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        importStock(req, res);
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/supplier-save", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kStockRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            if (body.value("name", "").empty()) {
                res.sendJSON(400, {{"message", "Supplier name is required"}});
                return;
            }
            auto created = req.mbApp().entity("suppliers").create(body);
            res.sendJSON(200, created);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Post("/fn/creditor-save", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        try {
            const auto body = req.jsonBody();
            if (body.value("name", "").empty()) {
                res.sendJSON(400, {{"message", "Name is required"}});
                return;
            }
            auto created = req.mbApp().entity("creditors").create(body);
            ::mb::json customer = {
                {"name", created.value("name", "")},
                {"email", created.value("email", "")},
                {"mobile", created.value("mobile", ::mb::json::object())},
                {"id_number", created.value("id_number", "")},
                {"notes", created.value("notes", "")},
                {"credit_enabled", true},
                {"approved", flag(created, "approved", false)},
                {"balance", jsonNumber(created, "balance", 0)},
                {"loyalty_points", 0},
                {"creditor_id", created.value("id", "")}
            };
            const auto org = created.value("organization", "");
            if (!org.empty()) {
                customer["organization"] = org;
            }
            req.mbApp().entity("customer").create(customer);
            res.sendJSON(200, created);
        } catch (const std::exception& e) {
            res.sendJSON(400, {{"message", e.what()}});
        }
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/customers", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kManageRoles)) {
            return;
        }
        const bool creditOnly = req.queryParamValue("credit") == "1";
        ::mb::json items = ::mb::json::array();
        for (const auto& row : listAll(req.mbApp(), "customer")) {
            if (creditOnly && !flag(row, "credit_enabled", false)) {
                continue;
            }
            items.push_back(row);
        }
        res.sendJSON(200, {{"items", items}});
    }, {::mb::requireEntityAuth("tellers")});

    router.Get("/fn/customer-lookup", [](::mb::MbRequest& req, ::mb::MbResponse& res) {
        if (!allowRoles(req, res, kSellRoles)) {
            return;
        }
        const auto phone = QString::fromStdString(req.queryParamValue("phone")).trimmed();
        ::mb::json items = ::mb::json::array();
        if (!phone.isEmpty()) {
            for (const auto& row : listAll(req.mbApp(), "customer")) {
                const auto hay = QString::fromStdString(row.value("phone", "") + " " + row.value("mobile", ::mb::json::object()).dump());
                if (hay.contains(phone)) {
                    items.push_back(::mb::json{
                        {"id", row.value("id", "")},
                        {"name", row.value("name", "")},
                        {"phone", row.value("phone", "")},
                        {"loyalty_points", jsonNumber(row, "loyalty_points", 0)},
                        {"balance", jsonNumber(row, "balance", 0)},
                        {"approved", flag(row, "approved", false)}
                    });
                }
            }
        }
        res.sendJSON(200, {{"items", items}});
    }, {::mb::requireEntityAuth("tellers")});
}

} // namespace digisto::mb
