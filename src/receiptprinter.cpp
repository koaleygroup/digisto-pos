#include "receiptprinter.h"

#include <QDateTime>
#include <QDebug>
#include <QDir>
#include <QFileInfo>
#include <QPrinter>
#include <QPrinterInfo>
#include <QStandardPaths>
#include <QTextDocument>
#include <QUrl>

namespace {

QString esc(const QString &value)
{
    return value.toHtmlEscaped();
}

QString fileUrlForLocalPath(const QString &path)
{
    if (path.isEmpty()) {
        return {};
    }
    if (path.startsWith(QStringLiteral("file:"))) {
        return path;
    }
    return QUrl::fromLocalFile(path).toString();
}

} // namespace

ReceiptPrinter::ReceiptPrinter(QObject *parent)
    : QObject{parent}
{
}

bool ReceiptPrinter::hasDefaultPrinter() const
{
    const QPrinterInfo info = QPrinterInfo::defaultPrinter();
    return !info.isNull() && !info.printerName().trimmed().isEmpty();
}

QStringList ReceiptPrinter::printerNames() const
{
    return QPrinterInfo::availablePrinterNames();
}

QString ReceiptPrinter::systemDefaultPrinter() const
{
    return QPrinterInfo::defaultPrinter().printerName();
}

bool ReceiptPrinter::receiptsEnabled() const
{
    return m_receiptsEnabled;
}

void ReceiptPrinter::setReceiptsEnabled(bool enabled)
{
    if (m_receiptsEnabled == enabled) {
        return;
    }
    m_receiptsEnabled = enabled;
    emit receiptsEnabledChanged();
}

QString ReceiptPrinter::printerName() const
{
    return m_printerName;
}

void ReceiptPrinter::setPrinterName(const QString &name)
{
    const QString trimmed = name.trimmed();
    if (m_printerName == trimmed) {
        return;
    }
    m_printerName = trimmed;
    emit printerNameChanged();
}

QPrinterInfo ReceiptPrinter::selectedPrinter() const
{
    if (!m_printerName.isEmpty()) {
        return QPrinterInfo::printerInfo(m_printerName);
    }
    return QPrinterInfo::defaultPrinter();
}

bool ReceiptPrinter::submit(const QString &html)
{
    if (!m_receiptsEnabled) {
        qDebug() << "Receipt print skipped: printing is turned off";
        return false;
    }

    const QPrinterInfo info = selectedPrinter();
    if (info.isNull() || info.printerName().trimmed().isEmpty()) {
        qDebug() << "Receipt print skipped: no printer attached";
        return false;
    }

    try {
        QPrinter printer(info);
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

bool ReceiptPrinter::printSaleReceipt(const QVariantMap &sale,
                                      const QVariantList &products,
                                      const QVariantMap &payments,
                                      const QVariantMap &business)
{
    const QString html = saleHtml(sale, products, payments, business);
    m_lastHtml = html;
    return submit(html);
}

QString ReceiptPrinter::saveSalePdf(const QVariantMap &sale,
                                    const QVariantList &products,
                                    const QVariantMap &payments,
                                    const QVariantMap &business)
{
    const QString html = saleHtml(sale, products, payments, business);
    m_lastHtml = html;
    return writePdf(html, QStringLiteral("sale-slip.pdf"));
}

QString ReceiptPrinter::savePriceListPdf(const QVariantList &products, const QVariantMap &business)
{
    const QString storeName = business.value(QStringLiteral("name")).toString().trimmed().isEmpty()
            ? QStringLiteral("Digisto POS")
            : business.value(QStringLiteral("name")).toString().trimmed();
    QString html = QStringLiteral("<html><body style='font-family: sans-serif; font-size: 11pt;'>");
    html += QStringLiteral("<h2>%1</h2><p>Price list</p><table width='100%' cellspacing='0' cellpadding='4'>")
                .arg(esc(storeName));
    html += QStringLiteral("<tr><td><b>Item</b></td><td align='right'><b>Shelf</b></td><td align='right'><b>Now</b></td></tr>");
    for (const QVariant &itemVar : products) {
        const QVariantMap item = itemVar.toMap();
        const QString name = QStringLiteral("%1 %2")
                                 .arg(item.value(QStringLiteral("unit")).toString(),
                                      item.value(QStringLiteral("name")).toString())
                                 .trimmed();
        const double shelf = item.value(QStringLiteral("shelf_price")).toDouble();
        const double now = item.value(QStringLiteral("now_price"), shelf).toDouble();
        html += QStringLiteral("<tr><td>%1</td><td align='right'>%2</td><td align='right'>%3</td></tr>")
                    .arg(esc(name), QString::number(shelf, 'f', 2), QString::number(now, 'f', 2));
    }
    html += QStringLiteral("</table></body></html>");
    return writePdf(html, QStringLiteral("price-list.pdf"));
}

bool ReceiptPrinter::reprintLast()
{
    if (m_lastHtml.isEmpty()) {
        return false;
    }
    return submit(m_lastHtml);
}

QString ReceiptPrinter::writePdf(const QString &html, const QString &fileName) const
{
    const QString dir = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation) + QStringLiteral("/Digisto");
    QDir().mkpath(dir);
    const QString path = dir + QLatin1Char('/') + fileName;
    QPrinter printer(QPrinter::HighResolution);
    printer.setOutputFormat(QPrinter::PdfFormat);
    printer.setOutputFileName(path);
    QTextDocument doc;
    doc.setHtml(html);
    doc.print(&printer);
    return path;
}

QString ReceiptPrinter::saleHtml(const QVariantMap &sale,
                                 const QVariantList &products,
                                 const QVariantMap &payments,
                                 const QVariantMap &business) const
{
    const QString storeName = business.value(QStringLiteral("name")).toString().trimmed().isEmpty()
            ? QStringLiteral("Digisto POS")
            : business.value(QStringLiteral("name")).toString().trimmed();
    const QString motto = business.value(QStringLiteral("motto")).toString().trimmed();
    const QString address = business.value(QStringLiteral("address")).toString().trimmed();
    const QString phone = business.value(QStringLiteral("phone")).toString().trimmed();
    const QString email = business.value(QStringLiteral("email")).toString().trimmed();
    const QString taxId = business.value(QStringLiteral("taxId")).toString().trimmed();
    const QString website = business.value(QStringLiteral("website")).toString().trimmed();
    const QString footer = business.value(QStringLiteral("receiptFooter")).toString().trimmed().isEmpty()
            ? QStringLiteral("Thank you!")
            : business.value(QStringLiteral("receiptFooter")).toString().trimmed();
    const QString logoPath = business.value(QStringLiteral("logoPath")).toString().trimmed();
    const QString logoUrl = fileUrlForLocalPath(logoPath);

    QString html;
    html += QStringLiteral("<html><body style='font-family: monospace; font-size: 11pt;'>");

    if (!logoUrl.isEmpty() && QFileInfo::exists(logoPath.startsWith(QStringLiteral("file:"))
                                               ? QUrl(logoPath).toLocalFile()
                                               : logoPath)) {
        html += QStringLiteral("<div style='text-align:center; margin-bottom:6px;'>"
                               "<img src='%1' height='64'/></div>")
                    .arg(esc(logoUrl));
    }

    html += QStringLiteral("<h2 style='text-align:center; margin:0;'>%1</h2>").arg(esc(storeName));
    if (!motto.isEmpty()) {
        html += QStringLiteral("<p style='text-align:center; margin:2px 0; font-style:italic;'>%1</p>")
                    .arg(esc(motto));
    }

    QStringList contactLines;
    if (!address.isEmpty()) {
        contactLines << esc(address);
    }
    if (!phone.isEmpty()) {
        contactLines << QStringLiteral("Tel: %1").arg(esc(phone));
    }
    if (!email.isEmpty()) {
        contactLines << esc(email);
    }
    if (!website.isEmpty()) {
        contactLines << esc(website);
    }
    if (!taxId.isEmpty()) {
        contactLines << QStringLiteral("Tax/PIN: %1").arg(esc(taxId));
    }
    if (!contactLines.isEmpty()) {
        html += QStringLiteral("<p style='text-align:center; margin:4px 0; font-size:9pt;'>%1</p>")
                    .arg(contactLines.join(QStringLiteral("<br/>")));
    }

    html += QStringLiteral("<p style='text-align:center; margin:4px 0;'>Payment Receipt</p>");
    html += QStringLiteral("<hr/>");

    const QString saleId = sale.value(QStringLiteral("id")).toString();
    const QString created = sale.value(QStringLiteral("created")).toString();
    html += QStringLiteral("<p><b>Sale:</b> %1<br/><b>Date:</b> %2</p>")
                .arg(esc(saleId),
                     created.isEmpty()
                         ? QDateTime::currentDateTime().toString(Qt::ISODate)
                         : esc(created));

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
        const double discount = item.value(QStringLiteral("discount_amount")).toDouble();
        const QString discountLabel = item.value(QStringLiteral("discount_label")).toString();
        computedTotals += line;
        html += QStringLiteral("<tr><td>%1").arg(esc(name));
        if (discount > 0.009) {
            const double listUnit = item.value(QStringLiteral("list_unit_price")).toDouble();
            html += QStringLiteral("<br/><span style='font-size:9pt;'>%1 %2</span>")
                        .arg(esc(discountLabel.isEmpty() ? QStringLiteral("Discount") : discountLabel),
                             QString::number(listUnit * qty, 'f', 2));
        }
        html += QStringLiteral("</td><td align='right'>%1</td><td align='right'>%2</td></tr>")
                    .arg(QString::number(qty, 'f', 2), QString::number(line, 'f', 2));
    }
    html += QStringLiteral("</table><hr/>");

    const double discountTotal = sale.value(QStringLiteral("discount")).toDouble();
    if (discountTotal > 0.009) {
        const double subtotal = sale.contains(QStringLiteral("subtotal"))
                ? sale.value(QStringLiteral("subtotal")).toDouble()
                : computedTotals + discountTotal;
        html += QStringLiteral("<p>Subtotal: %1<br/>Discount: %2</p>")
                    .arg(QString::number(subtotal, 'f', 2), QString::number(discountTotal, 'f', 2));
    }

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
                        .arg(esc(label), QString::number(amount, 'f', 2));
        }
        html += QStringLiteral("</p>");
    }

    html += QStringLiteral("<p style='text-align:center;'>%1</p>").arg(esc(footer));
    html += QStringLiteral(
        "<p style='text-align:center; margin-top:10px; font-size:8pt; color:#555;'>"
        "Powered by Digisto<br/>"
        "a product of Koaley Group<br/>"
        "digisto.koaleygroup.dev"
        "</p></body></html>");
    return html;
}
