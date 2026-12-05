#ifndef RECEIPTPRINTER_H
#define RECEIPTPRINTER_H

#include <QObject>
#include <QVariantMap>
#include <QVariantList>

class ReceiptPrinter : public QObject
{
    Q_OBJECT
public:
    explicit ReceiptPrinter(QObject *parent = nullptr);

    // Returns true when a print job was submitted. Returns false (without error)
    // when no printer is available or print support is unavailable.
    // `business` may include: name, motto, address, phone, email, taxId,
    // website, logoPath, receiptFooter.
    Q_INVOKABLE bool printSaleReceipt(const QVariantMap &sale,
                                      const QVariantList &products = {},
                                      const QVariantMap &payments = {},
                                      const QVariantMap &business = {});

    Q_INVOKABLE QString saveSalePdf(const QVariantMap &sale,
                                    const QVariantList &products = {},
                                    const QVariantMap &payments = {},
                                    const QVariantMap &business = {});

    Q_INVOKABLE QString savePriceListPdf(const QVariantList &products = {},
                                         const QVariantMap &business = {});

    Q_INVOKABLE bool reprintLast();

    Q_INVOKABLE bool hasDefaultPrinter() const;

private:
    QString saleHtml(const QVariantMap &sale,
                     const QVariantList &products,
                     const QVariantMap &payments,
                     const QVariantMap &business) const;
    QString writePdf(const QString &html, const QString &fileName) const;

    QString m_lastHtml;
};

#endif // RECEIPTPRINTER_H
