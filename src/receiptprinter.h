#ifndef RECEIPTPRINTER_H
#define RECEIPTPRINTER_H

#include <QObject>
#include <QPrinterInfo>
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
    Q_INVOKABLE QStringList printerNames() const;
    Q_INVOKABLE QString systemDefaultPrinter() const;

    // Empty printerName uses the system default. Receipts are skipped when disabled.
    Q_PROPERTY(bool receiptsEnabled READ receiptsEnabled WRITE setReceiptsEnabled NOTIFY receiptsEnabledChanged)
    Q_PROPERTY(QString printerName READ printerName WRITE setPrinterName NOTIFY printerNameChanged)

    bool receiptsEnabled() const;
    void setReceiptsEnabled(bool enabled);
    QString printerName() const;
    void setPrinterName(const QString &name);

signals:
    void receiptsEnabledChanged();
    void printerNameChanged();

private:
    bool submit(const QString &html);
    QPrinterInfo selectedPrinter() const;
    QString saleHtml(const QVariantMap &sale,
                     const QVariantList &products,
                     const QVariantMap &payments,
                     const QVariantMap &business) const;
    QString writePdf(const QString &html, const QString &fileName) const;

    QString m_lastHtml;
    bool m_receiptsEnabled = true;
    QString m_printerName;
};

#endif // RECEIPTPRINTER_H
