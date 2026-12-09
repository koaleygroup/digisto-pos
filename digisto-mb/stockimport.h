#ifndef DIGISTO_MB_STOCKIMPORT_H
#define DIGISTO_MB_STOCKIMPORT_H

namespace mb {
class MbRequest;
class MbResponse;
}

namespace digisto::mb {

void importStock(::mb::MbRequest& req, ::mb::MbResponse& res);

} // namespace digisto::mb

#endif
