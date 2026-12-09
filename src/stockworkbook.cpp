#include "stockworkbook.h"

#include <xlsxdocument.h>
#include <xlsxcellrange.h>

#include <QFileInfo>
#include <QUrl>
#include <QVariantList>
#include <QVariantMap>

#include <cmath>

namespace {

const QStringList kColumns{
    QStringLiteral("name"),
    QStringLiteral("unit"),
    QStringLiteral("barcode"),
    QStringLiteral("sku"),
    QStringLiteral("buying_price"),
    QStringLiteral("selling_price"),
    QStringLiteral("stock"),
    QStringLiteral("reorder_level"),
    QStringLiteral("tags")
};

QString localPath(QString path)
{
    path = path.trimmed();
    if (path.startsWith(QStringLiteral("file:"))) {
        const QString converted = QUrl(path).toLocalFile();
        if (!converted.isEmpty()) {
            path = converted;
        }
    }
    return path;
}

QVariantMap makeError(int row, const QString &column, const QString &message)
{
    QVariantMap error;
    error.insert(QStringLiteral("row"), row);
    error.insert(QStringLiteral("column"), column);
    error.insert(QStringLiteral("message"), message);
    return error;
}

QString cellText(const QVariant &value)
{
    if (!value.isValid() || value.isNull()) {
        return {};
    }
    const int type = value.typeId();
    if (type == QMetaType::Double || type == QMetaType::Float) {
        const double number = value.toDouble();
        if (!std::isfinite(number)) {
            return {};
        }
        const double whole = std::round(number);
        if (std::abs(number - whole) < 0.0000001 && std::abs(whole) < 1e15) {
            return QString::number(static_cast<qlonglong>(whole));
        }
        return QString::number(number, 'g', 15);
    }
    if (type == QMetaType::Int || type == QMetaType::LongLong || type == QMetaType::UInt
        || type == QMetaType::ULongLong) {
        return QString::number(value.toLongLong());
    }
    return value.toString().trimmed();
}

bool cellNumber(const QVariant &value, double &out)
{
    if (!value.isValid() || value.isNull()) {
        return false;
    }
    const int type = value.typeId();
    if (type == QMetaType::Double || type == QMetaType::Float || type == QMetaType::Int
        || type == QMetaType::LongLong || type == QMetaType::UInt || type == QMetaType::ULongLong) {
        out = value.toDouble();
        return std::isfinite(out);
    }
    const QString text = value.toString().trimmed();
    if (text.isEmpty()) {
        return false;
    }
    bool ok = false;
    out = text.toDouble(&ok);
    return ok && std::isfinite(out);
}

QStringList splitTags(const QString &text)
{
    QStringList tags;
    const QStringList parts = text.split(QLatin1Char(','));
    for (const QString &part : parts) {
        const QString tag = part.trimmed();
        if (!tag.isEmpty() && !tags.contains(tag)) {
            tags.append(tag);
        }
    }
    return tags;
}

} // namespace

QVariantMap parseStockWorkbook(const QString &filePath)
{
    QVariantMap result;
    QVariantList errors;
    QVariantList rows;
    const QString path = localPath(filePath);
    const QFileInfo info(path);
    result.insert(QStringLiteral("fileName"), info.fileName());

    auto fail = [&](int row, const QString &column, const QString &message) {
        errors.append(makeError(row, column, message));
    };

    if (path.isEmpty() || !info.exists() || !info.isFile()) {
        fail(0, QStringLiteral("file"), QStringLiteral("Choose an Excel workbook (.xlsx)."));
    } else if (info.suffix().compare(QStringLiteral("xlsx"), Qt::CaseInsensitive) != 0) {
        fail(0, QStringLiteral("file"), QStringLiteral("Only an .xlsx workbook of the stock sample format can be imported."));
    } else {
        QXlsx::Document workbook(path);
        if (!workbook.load()) {
            fail(0, QStringLiteral("file"), QStringLiteral("This workbook could not be read. Use the sample format."));
        } else {
            const QXlsx::CellRange range = workbook.dimension();
            int lastColumn = range.isValid() ? range.lastColumn() : 0;
            while (lastColumn > 0 && cellText(workbook.read(1, lastColumn)).isEmpty()) {
                --lastColumn;
            }
            const int lastRow = range.isValid() ? range.lastRow() : 0;

            QHash<QString, int> columns;
            QStringList extras;
            for (int column = 1; column <= lastColumn; ++column) {
                const QString name = cellText(workbook.read(1, column));
                if (name.isEmpty()) {
                    fail(1, QStringLiteral("header"),
                         QStringLiteral("Column %1 has an empty header.").arg(column));
                    continue;
                }
                if (columns.contains(name)) {
                    fail(1, name, QStringLiteral("The header \"%1\" is repeated.").arg(name));
                    continue;
                }
                columns.insert(name, column);
                if (!kColumns.contains(name)) {
                    extras.append(name);
                }
            }

            QStringList missing;
            for (const QString &name : kColumns) {
                if (!columns.contains(name)) {
                    missing.append(name);
                }
            }
            if (!missing.isEmpty() || !extras.isEmpty()) {
                QString message = QStringLiteral("Row 1 must be exactly these columns: %1.")
                                      .arg(kColumns.join(QStringLiteral(", ")));
                if (!missing.isEmpty()) {
                    message += QStringLiteral(" Missing: %1.").arg(missing.join(QStringLiteral(", ")));
                }
                if (!extras.isEmpty()) {
                    message += QStringLiteral(" Remove: %1.").arg(extras.join(QStringLiteral(", ")));
                }
                fail(1, QStringLiteral("header"), message);
            }

            if (errors.isEmpty()) {
                QHash<QString, int> seenKeys;
                for (int row = 2; row <= lastRow; ++row) {
                    bool blank = true;
                    for (const QString &name : kColumns) {
                        if (!cellText(workbook.read(row, columns.value(name))).isEmpty()
                            && workbook.read(row, columns.value(name)).isValid()) {
                            blank = false;
                            break;
                        }
                    }
                    if (blank) {
                        continue;
                    }

                    const auto textAt = [&](const QString &name) {
                        return cellText(workbook.read(row, columns.value(name)));
                    };
                    const QString name = textAt(QStringLiteral("name"));
                    const QString unit = textAt(QStringLiteral("unit"));
                    const QString barcode = textAt(QStringLiteral("barcode"));
                    const QString sku = textAt(QStringLiteral("sku"));
                    const QString tagsText = textAt(QStringLiteral("tags"));

                    if (name.size() < 3) {
                        fail(row, QStringLiteral("name"),
                             QStringLiteral("Name must be at least 3 characters."));
                    }
                    if (unit.isEmpty()) {
                        fail(row, QStringLiteral("unit"), QStringLiteral("Unit is required."));
                    }
                    if (barcode.isEmpty() && sku.isEmpty()) {
                        fail(row, QStringLiteral("barcode"),
                             QStringLiteral("Enter a barcode, or a SKU when the barcode cell is empty."));
                    }

                    QVariantMap record;
                    record.insert(QStringLiteral("row"), row);
                    record.insert(QStringLiteral("name"), name);
                    record.insert(QStringLiteral("unit"), unit);
                    record.insert(QStringLiteral("barcode"), barcode);
                    record.insert(QStringLiteral("sku"), sku);
                    record.insert(QStringLiteral("tags"), splitTags(tagsText));

                    const QStringList numbers{
                        QStringLiteral("buying_price"),
                        QStringLiteral("selling_price"),
                        QStringLiteral("stock"),
                        QStringLiteral("reorder_level")
                    };
                    for (const QString &field : numbers) {
                        const QVariant raw = workbook.read(row, columns.value(field));
                        double number = 0;
                        if (cellText(raw).isEmpty() || !cellNumber(raw, number)) {
                            fail(row, field, QStringLiteral("Must be a number."));
                            continue;
                        }
                        if (number < 0) {
                            fail(row, field, QStringLiteral("Cannot be negative."));
                            continue;
                        }
                        record.insert(field, number);
                    }

                    const QString key = barcode.isEmpty()
                            ? QStringLiteral("sku:") + sku
                            : QStringLiteral("barcode:") + barcode;
                    if (!barcode.isEmpty() || !sku.isEmpty()) {
                        if (seenKeys.contains(key)) {
                            const QString label = barcode.isEmpty()
                                    ? QStringLiteral("SKU %1").arg(sku)
                                    : QStringLiteral("Barcode %1").arg(barcode);
                            fail(row, barcode.isEmpty() ? QStringLiteral("sku") : QStringLiteral("barcode"),
                                 QStringLiteral("%1 is also on row %2.").arg(label).arg(seenKeys.value(key)));
                        } else {
                            seenKeys.insert(key, row);
                        }
                    }

                    rows.append(record);
                }

                if (rows.isEmpty() && errors.isEmpty()) {
                    fail(0, QStringLiteral("file"), QStringLiteral("The sheet has no products to import."));
                }
            }
        }
    }

    if (!errors.isEmpty()) {
        rows.clear();
    }
    result.insert(QStringLiteral("ok"), errors.isEmpty() && !rows.isEmpty());
    result.insert(QStringLiteral("errors"), errors);
    result.insert(QStringLiteral("rows"), rows);
    return result;
}
