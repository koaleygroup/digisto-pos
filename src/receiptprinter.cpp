#include "receiptprinter.h"

#include <QDateTime>
#include <QDebug>
#include <QPrinter>
#include <QPrinterInfo>
#include <QTextDocument>

ReceiptPrinter::ReceiptPrinter(QObject *parent)
    : QObject{parent}
{
}

bool ReceiptPrinter::hasDefaultPrinter() const
{
    const QPrinterInfo info = QPrinterInfo::defaultPrinter();
    return !info.isNull() && !info.printerName().trimmed().isEmpty();
}

bool ReceiptPrinter::printSaleReceipt(const QVariantMap &sale,
                                      const QVariantList &products,
                                      const QVariantMap &payments,
                                      const QString &storeName)
{
    if (!hasDefaultPrinter()) {
        qDebug() << "Receipt print skipped: no default printer attached";
        return false;
    }

    QString html;
    html += QStringLiteral("<html><body style='font-family: monospace; font-size: 11pt;'>");
    html += QStringLiteral("<h2 style='text-align:center; margin:0;'>%1</h2>").arg(storeName.toHtmlEscaped());
    html += QStringLiteral("<p style='text-align:center; margin:4px 0;'>Payment Receipt</p>");
    html += QStringLiteral("<hr/>");

    const QString saleId = sale.value(QStringLiteral("id")).toString();
    const QString created = sale.value(QStringLiteral("created")).toString();
    html += QStringLiteral("<p><b>Sale:</b> %1<br/><b>Date:</b> %2</p>")
                .arg(saleId.toHtmlEscaped(),
                     created.isEmpty()
                         ? QDateTime::currentDateTime().toString(Qt::ISODate)
                         : created.toHtmlEscaped());

    html += QStringLiteral("<table width='100%' cellspacing='0' cellpadding='2'>");
    html += QStringLiteral("<tr><td><b>Item</b></td><td align='right'><b>Qty</b></td>"
                           "<td align='right'><b>Amount</b></td></tr>");

    double computedTotals = 0.0;
    for (const QVariant &itemVar : products) {
        const QVariantMap item = itemVar.toMap();
        const QString name = QStringLiteral("%1 %2")
                                 .arg(item.value(QStringLiteral("unit")).toString(),
                                      item.value(QStringLiteral("name")).toString())
                                 .trimmed();
        const double qty = item.value(QStringLiteral("quantity")).toDouble();
        const double price = item.value(QStringLiteral("selling_price")).toDouble();
        const double line = qty * price;
        computedTotals += line;
        html += QStringLiteral("<tr><td>%1</td><td align='right'>%2</td><td align='right'>%3</td></tr>")
                    .arg(name.toHtmlEscaped(),
                         QString::number(qty, 'f', 2),
                         QString::number(line, 'f', 2));
    }
    html += QStringLiteral("</table><hr/>");

    const double totals = sale.contains(QStringLiteral("totals"))
                              ? sale.value(QStringLiteral("totals")).toDouble()
                              : computedTotals;
    html += QStringLiteral("<p><b>Total:</b> %1</p>").arg(QString::number(totals, 'f', 2));

    if (!payments.isEmpty()) {
        html += QStringLiteral("<p><b>Payments</b><br/>");
        for (auto it = payments.constBegin(); it != payments.constEnd(); ++it) {
            const QVariantMap p = it.value().toMap();
            const QString label = p.value(QStringLiteral("label"), it.key()).toString();
            const double amount = p.value(QStringLiteral("amount")).toDouble();
            if (amount <= 0) {
                continue;
            }
            html += QStringLiteral("%1: %2<br/>")
                        .arg(label.toHtmlEscaped(), QString::number(amount, 'f', 2));
        }
        html += QStringLiteral("</p>");
    }

    html += QStringLiteral("<p style='text-align:center;'>Thank you!</p></body></html>");

    try {
        QPrinter printer(QPrinterInfo::defaultPrinter());
        printer.setFullPage(false);
        QTextDocument doc;
        doc.setHtml(html);
        doc.print(&printer);
        qDebug() << "Receipt sent to printer:" << printer.printerName();
        return true;
    } catch (const std::exception &e) {
        qWarning() << "Receipt print failed:" << e.what();
        return false;
    } catch (...) {
        qWarning() << "Receipt print failed with unknown error";
        return false;
    }
}
