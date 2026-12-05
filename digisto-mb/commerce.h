#ifndef DIGISTO_MB_COMMERCE_H
#define DIGISTO_MB_COMMERCE_H

#include <string>

namespace mb {
class MantisBase;
}

namespace digisto::mb {

void registerCommerceRoutes(::mb::MantisBase& app);

void applyStockDelta(const ::mb::MantisBase& app,
                     const std::string& productId,
                     double delta,
                     const std::string& reason,
                     const std::string& salesId,
                     const std::string& teller,
                     const std::string& org);

} // namespace digisto::mb

#endif
