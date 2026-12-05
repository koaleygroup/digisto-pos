#include "access.h"

#include <algorithm>

#include <mantisbase/core/http.h>

namespace digisto::mb {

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

std::string authRole(const ::mb::json& auth)
{
    if (auth.contains("role") && auth["role"].is_string()) {
        return auth["role"].get<std::string>();
    }
    if (auth.contains("user") && auth["user"].is_object()) {
        const auto& user = auth["user"];
        if (user.contains("role") && user["role"].is_string()) {
            return user["role"].get<std::string>();
        }
    }
    return "";
}

::mb::json publicUser(::mb::json user)
{
    const bool hasPin = user.contains("pin") && user["pin"].is_string() && !user["pin"].get<std::string>().empty();
    user.erase("password");
    user.erase("pin");
    user["has_pin"] = hasPin;
    return user;
}

bool roleAllowed(const ::mb::json& auth, const std::vector<std::string>& roles)
{
    const auto role = authRole(auth);
    return std::find(roles.begin(), roles.end(), role) != roles.end();
}

bool allowRoles(::mb::MbRequest& req, ::mb::MbResponse& res, const std::vector<std::string>& roles)
{
    const auto auth = req.get<::mb::json>("auth", ::mb::json::object());
    std::string role = authRole(auth);
    bool active = true;
    try {
        const auto user = req.mbApp().entity("tellers").read(authUserId(auth));
        if (user.has_value()) {
            if (role.empty()) {
                role = jsonString(*user, "role");
            }
            if (user->contains("active") && (*user)["active"].is_boolean()) {
                active = (*user)["active"].get<bool>();
            }
        }
    } catch (const std::exception&) {
    }
    if (!active) {
        res.sendJSON(403, {{"message", "This account is on hold. Contact an admin."}});
        return false;
    }
    if (std::find(roles.begin(), roles.end(), role) != roles.end()) {
        return true;
    }
    res.sendJSON(403, {{"message", "You do not have access to this feature"}});
    return false;
}

::mb::Records listAll(const ::mb::MantisBase& app, const std::string& entityName)
{
    ::mb::Records all;
    std::string after;
    auto entity = app.entity(entityName);
    for (int guard = 0; guard < 200; ++guard) {
        ::mb::json opts = {{"pagination", {{"limit", 500}}}};
        if (!after.empty()) {
            opts["pagination"]["after"] = after;
        }
        const auto page = entity.listPage(opts);
        if (page.items.empty()) {
            break;
        }
        all.insert(all.end(), page.items.begin(), page.items.end());
        if (!page.has_more) {
            break;
        }
        after = jsonString(page.items.back(), "id");
        if (after.empty()) {
            break;
        }
    }
    return all;
}

double jsonNumber(const ::mb::json& row, const char* key, double fallback)
{
    if (!row.contains(key) || row[key].is_null()) {
        return fallback;
    }
    if (row[key].is_number()) {
        return row[key].get<double>();
    }
    if (row[key].is_string()) {
        try {
            return std::stod(row[key].get<std::string>());
        } catch (...) {
            return fallback;
        }
    }
    return fallback;
}

std::string jsonString(const ::mb::json& row, const char* key, const std::string& fallback)
{
    if (!row.is_object() || !row.contains(key) || row[key].is_null()) {
        return fallback;
    }
    if (row[key].is_string()) {
        return row[key].get<std::string>();
    }
    if (row[key].is_number() || row[key].is_boolean()) {
        return row[key].dump();
    }
    return fallback;
}

} // namespace digisto::mb
