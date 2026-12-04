#ifndef DIGISTO_MB_SCHEMA_H
#define DIGISTO_MB_SCHEMA_H

namespace mb {
class MantisBase;
}

namespace digisto::mb {

/** Create Digisto entities (auth + POS tables) if they do not already exist. */
void ensureDigistoSchema(::mb::MantisBase& app);

} // namespace digisto::mb

#endif // DIGISTO_MB_SCHEMA_H
