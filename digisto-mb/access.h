#ifndef DIGISTO_MB_ACCESS_H
#define DIGISTO_MB_ACCESS_H

#include <string>
#include <vector>

#include <mantisbase/mantisbase.h>

namespace mb {
class MbRequest;
class MbResponse;
}

namespace digisto::mb {

std::string authOrg(const ::mb::json& auth);
std::string authUserId(const ::mb::json& auth);
std::string authRole(const ::mb::json& auth);

::mb::json publicUser(::mb::json user);

bool roleAllowed(const ::mb::json& auth, const std::vector<std::string>& roles);

/** Writes 403 and returns false when the signed-in teller's role is not listed. */
bool allowRoles(::mb::MbRequest& req, ::mb::MbResponse& res, const std::vector<std::string>& roles);

::mb::Records listAll(const ::mb::MantisBase& app, const std::string& entityName);

double jsonNumber(const ::mb::json& row, const char* key, double fallback = 0.0);

/** Missing or null fields return the fallback. Numbers are converted to text. */
std::string jsonString(const ::mb::json& row, const char* key, const std::string& fallback = {});

} // namespace digisto::mb

#endif
