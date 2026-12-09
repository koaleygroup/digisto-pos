#ifndef STOCKWORKBOOK_H
#define STOCKWORKBOOK_H

#include <QString>
#include <QVariantMap>

// Reads a stock workbook of the fixed Digisto column set.
// `ok` is true only when the header and every data row are valid.
QVariantMap parseStockWorkbook(const QString &filePath);

#endif
