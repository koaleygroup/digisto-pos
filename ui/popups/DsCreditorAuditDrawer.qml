import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    width: Math.min(mainApp.width * 0.55, 720)

    property var creditor: null
    property ListModel ledgerModel: ListModel {}

    signal requestRepayment(var creditor)

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.baseSpacing
        spacing: Theme.smSpacing

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.xsSpacing

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2

                DsLabel {
                    text: qsTr("Credit Audit")
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                }

                DsLabel {
                    text: creditor ? (creditor.name || "") : ""
                    fontSize: Theme.h2
                    color: Theme.txtPrimaryColor
                    Layout.fillWidth: true
                    elide: DsLabel.ElideRight
                }
            }

            DsButton {
                visible: !!creditor
                enabled: dsPermissionManager.canUpdateCreditors
                text: qsTr("Record Repayment")
                iconType: IconType.receiptRefund
                onClicked: root.requestRepayment(creditor)
            }

            DsIconButton {
                iconType: IconType.x
                textColor: Theme.txtPrimaryColor
                bgColor: "transparent"
                bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                radius: height/2
                onClicked: root.close()
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.baseSpacing

            DsLabel {
                text: qsTr("Outstanding: %1 %2")
                        .arg(orgCurrency.symbol)
                        .arg(Utils.commafy((creditor && creditor.balance) ? creditor.balance : 0))
                color: Theme.txtPrimaryColor
                fontSize: Theme.lgFontSize
                Layout.fillWidth: true
            }

            DsIconButton {
                iconType: IconType.reload
                enabled: !auditrequest.running
                textColor: Theme.txtPrimaryColor
                bgColor: "transparent"
                bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                radius: height/2
                onClicked: loadAudit()
            }
        }

        DsTable {
            Layout.fillWidth: true
            Layout.fillHeight: true
            headerModel: auditHeader
            dataModel: ledgerModel
            busy: auditrequest.running
            accessAllowed: dsPermissionManager.canViewCreditors
        }
    }

    ListModel {
        id: auditHeader

        ListElement { title: qsTr("When"); sortable: false; width: 180; flex: 1; value: "created_label" }
        ListElement { title: qsTr("Type"); sortable: false; width: 120; flex: 1; value: "entry_type_label" }
        ListElement { title: qsTr("Amount"); sortable: false; width: 120; flex: 1; value: "amount_label" }
        ListElement { title: qsTr("Method"); sortable: false; width: 100; flex: 1; value: "payment_method" }
        ListElement { title: qsTr("Balance After"); sortable: false; width: 130; flex: 1; value: "balance_after_label" }
        ListElement { title: qsTr("Sale / Notes"); sortable: false; width: 180; flex: 2; value: "detail" }
    }

    Requests {
        id: auditrequest
        method: "GET"
        path: "/fn/credit-audit"
        token: dsController.token
        baseUrl: dsController.baseUrl
    }

    function entryTypeLabel(type) {
        switch (type) {
        case "sale_credit": return qsTr("Sale on credit")
        case "repayment": return qsTr("Repayment")
        case "adjustment": return qsTr("Adjustment")
        default: return type || "--"
        }
    }

    function loadAudit() {
        if (!creditor || !creditor.id)
            return
        if (!dsPermissionManager.canViewCreditors) {
            showPermissionDeniedWarning(toast)
            return
        }

        auditrequest.clear()
        auditrequest.query = { creditor_id: creditor.id }
        var res = auditrequest.send()
        ledgerModel.clear()

        if (res.status !== 200) {
            toast.error(Utils.error(res))
            return
        }

        var data = res.data || {}
        if (data.creditor)
            creditor = data.creditor

        var items = data.items || []
        for (var i = 0; i < items.length; i++) {
            var row = items[i]
            var amount = Number(row.amount || 0)
            var signed = (row.entry_type === "repayment") ? -amount : amount
            row.created_label = Qt.formatDateTime(new Date(row.created), "ddd MMM d, yyyy hh:mm AP")
            row.entry_type_label = entryTypeLabel(row.entry_type)
            row.amount_label = (signed < 0 ? "-" : "+") + " " + orgCurrency.symbol + " " + Utils.commafy(amount)
            row.balance_after_label = orgCurrency.symbol + " " + Utils.commafy(row.balance_after || 0)
            row.detail = (row.sales_id ? ("Sale " + row.sales_id + " — ") : "") + (row.notes || "")
            row.payment_method = row.payment_method || "--"
            ledgerModel.append(row)
        }
    }

    onOpened: loadAudit()
}
