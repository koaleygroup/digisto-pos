import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

DsDrawer {
    id: root
    width: Math.min(560, mainApp.width * 0.92)

    // Optional pre-selected creditor (from list / audit).
    property var creditor: null
    property bool lockCreditor: false
    signal repaid()

    property var openSales: []
    property int selectedSaleIndex: -1
    property bool resetting: false

    title: qsTr("Record Repayment")

    footerActions: DsButton {
        enabled: dsPermissionManager.canUpdateCreditors
                 && !repayrequest.running
                 && !opensalesrequest.running
        busy: repayrequest.running || opensalesrequest.running
        text: qsTr("Submit Repayment")
        iconType: IconType.receiptRefund
        bgColor: Theme.successColor
        textColor: Theme.baseColor
        Layout.alignment: Qt.AlignVCenter
        onClicked: submitRepayment()
    }

    ScrollView {
        id: scrollView
        clip: true
        anchors.fill: parent
        anchors.leftMargin: Theme.baseSpacing
        anchors.rightMargin: Theme.baseSpacing
        anchors.topMargin: Theme.smSpacing
        anchors.bottomMargin: Theme.baseSpacing
        contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

        Column {
            width: scrollView.availableWidth
            spacing: Theme.smSpacing

            DsInputSelectorWithSearch {
                id: creditorSelector
                visible: !root.lockCreditor
                label: qsTr("Select Creditor")
                mandatory: true
                allowMultipleSelection: false
                displayFields: ["name", "id_number"]
                collection: "creditors"
                searchInput.placeholderText: qsTr("Search creditor by name…")
                width: parent.width
                sortByKey: "name"
                sortAsc: true
            }

            DsLabel {
                visible: root.lockCreditor && !!root.creditor
                width: parent.width
                text: root.creditor
                      ? qsTr("Creditor: %1 — Outstanding %2 %3")
                            .arg(root.creditor.name || "")
                            .arg(orgCurrency.symbol)
                            .arg(Utils.commafy(root.creditor.balance || 0))
                      : ""
                color: Theme.txtPrimaryColor
                fontSize: Theme.baseFontSize
                wrapMode: Text.WordWrap
            }

            DsLabel {
                visible: !root.lockCreditor && root.creditor
                width: parent.width
                text: qsTr("Outstanding balance: %1 %2")
                        .arg(orgCurrency.symbol)
                        .arg(Utils.commafy((root.creditor && root.creditor.balance) ? root.creditor.balance : 0))
                color: Theme.txtHintColor
                fontSize: Theme.smFontSize
                wrapMode: Text.WordWrap
            }

            Column {
                width: parent.width
                spacing: Theme.btnRadius

                DsLabel {
                    text: qsTr("Attach Credit Sale")
                    color: Theme.txtPrimaryColor
                    fontSize: Theme.smFontSize
                }

                DsComboBox {
                    id: salecb
                    width: parent.width
                    height: Theme.inputHeight + Theme.xsSpacing
                    radius: Theme.btnRadius
                    bgColor: Theme.bodyColor
                    enabled: root.openSales.length > 0
                    model: root.openSales
                    textRole: "label"
                    formattingFunc: function(v) {
                        if (!v)
                            return qsTr("No open credit sales")
                        if (typeof v === "object")
                            return v.label || qsTr("Credit sale")
                        return String(v)
                    }
                    onCurrentIndexChanged: {
                        root.selectedSaleIndex = currentIndex
                        if (currentIndex >= 0 && root.openSales[currentIndex]) {
                            const rem = Number(root.openSales[currentIndex].remaining_amount || 0)
                            if (rem > 0)
                                amountinput.input.text = rem.toFixed(2)
                        }
                    }
                }

                DsLabel {
                    visible: !!root.creditor && root.openSales.length === 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: qsTr("No open credit sales found for this creditor. You can still repay against the outstanding balance without attaching a sale.")
                    color: Theme.txtHintColor
                    fontSize: Theme.smFontSize
                }
            }

            DsInputWithLabel {
                id: amountinput
                mandatory: true
                label: qsTr("Amount to repay") + ` (${orgCurrency.symbol})`
                input.placeholderText: qsTr("0.0")
                width: parent.width
                validator: DoubleValidator { bottom: 0.01 }
            }

            Column {
                width: parent.width
                spacing: Theme.btnRadius

                DsLabel {
                    text: qsTr("Payment method")
                    color: Theme.txtPrimaryColor
                    fontSize: Theme.smFontSize
                }

                DsComboBox {
                    id: methodcb
                    width: parent.width
                    height: Theme.inputHeight + Theme.xsSpacing
                    radius: Theme.btnRadius
                    bgColor: Theme.bodyColor
                    textRole: "label"
                    model: [
                        { id: "cash", label: qsTr("Cash") },
                        { id: "mpesa", label: qsTr("M-Pesa") },
                        { id: "card", label: qsTr("Card") },
                        { id: "bank_transfer", label: qsTr("Bank Transfer") },
                        { id: "cheque", label: qsTr("Cheque") },
                        { id: "other", label: qsTr("Other") }
                    ]
                    formattingFunc: function(v) {
                        if (!v)
                            return "--"
                        if (typeof v === "object")
                            return v.label || "--"
                        return String(v)
                    }
                }
            }

            DsInputWithLabel {
                id: notesinput
                label: qsTr("Notes")
                input.placeholderText: qsTr("Optional")
                width: parent.width
            }
        }
    }

    Connections {
        target: creditorSelector.dataModel
        function onCountChanged() { syncCreditorFromSelector() }
    }

    Requests {
        id: repayrequest
        path: "/fn/credit-repay"
        method: "POST"
        baseUrl: dsController.baseUrl
        token: dsController.token
    }

    Requests {
        id: opensalesrequest
        path: "/fn/credit-open-sales"
        method: "GET"
        baseUrl: dsController.baseUrl
        token: dsController.token
    }

    function syncCreditorFromSelector() {
        if (root.lockCreditor || root.resetting)
            return
        if (creditorSelector.dataModel.count === 0) {
            root.creditor = null
            root.openSales = []
            root.selectedSaleIndex = -1
            return
        }
        const selected = creditorSelector.dataModel.get(0)
        root.creditor = {
            id: selected.id,
            name: selected.name,
            balance: selected.balance,
            approved: selected.approved,
            id_number: selected.id_number
        }
        loadOpenSales()
    }

    function loadOpenSales() {
        root.openSales = []
        root.selectedSaleIndex = -1
        salecb.currentIndex = -1
        if (!root.creditor || !root.creditor.id)
            return

        opensalesrequest.clear()
        opensalesrequest.query = { creditor_id: root.creditor.id }
        var res = opensalesrequest.send()
        if (res.status !== 200) {
            mainApp.toast.error(Utils.error(res))
            return
        }

        var items = (res.data && res.data.items) ? res.data.items : []
        var mapped = []
        for (var i = 0; i < items.length; i++) {
            var row = items[i]
            var remaining = Number(row.remaining_amount || 0)
            var created = row.created
                    ? Qt.formatDateTime(new Date(row.created), "yyyy-MM-dd hh:mm AP")
                    : ""
            mapped.push({
                sales_id: row.sales_id,
                remaining_amount: remaining,
                original_amount: Number(row.original_amount || row.amount || 0),
                label: qsTr("Sale %1 — remain %2 %3 (%4)")
                         .arg(row.sales_id || "?")
                         .arg(orgCurrency.symbol)
                         .arg(Utils.commafy(remaining))
                         .arg(created)
            })
        }
        root.openSales = mapped
        if (mapped.length > 0) {
            salecb.currentIndex = 0
            root.selectedSaleIndex = 0
            amountinput.input.text = Number(mapped[0].remaining_amount || 0).toFixed(2)
        }
    }

    function submitRepayment() {
        if (!root.creditor || !root.creditor.id) {
            showMessage(qsTr("Error"), qsTr("Select a creditor first."))
            return
        }

        var amount = parseFloat(amountinput.input.text.trim())
        if (isNaN(amount) || amount <= 0) {
            showMessage(qsTr("Error"), qsTr("Enter a valid repayment amount."))
            return
        }

        var outstanding = Number(root.creditor.balance || 0)
        if (amount > outstanding + 0.0001) {
            showMessage(qsTr("Error"), qsTr("Amount exceeds outstanding balance."))
            return
        }

        var salesId = ""
        if (root.selectedSaleIndex >= 0 && root.openSales[root.selectedSaleIndex]) {
            var sale = root.openSales[root.selectedSaleIndex]
            salesId = sale.sales_id || ""
            var remaining = Number(sale.remaining_amount || 0)
            if (salesId && amount > remaining + 0.0001) {
                showMessage(qsTr("Error"),
                            qsTr("Amount exceeds remaining credit on the selected sale (%1 %2).")
                                .arg(orgCurrency.symbol)
                                .arg(Utils.commafy(remaining)))
                return
            }
        }

        var method = "cash"
        if (methodcb.currentIndex >= 0 && methodcb.model[methodcb.currentIndex])
            method = methodcb.model[methodcb.currentIndex].id || "cash"

        repayrequest.clear()
        repayrequest.body = {
            creditor_id: root.creditor.id,
            sales_id: salesId,
            amount: amount,
            payment_method: method,
            notes: notesinput.input.text.trim()
        }
        var res = repayrequest.send()
        if (res.status === 200) {
            root.repaid()
            root.close()
            mainApp.toast.success(qsTr("Repayment recorded"))
        } else {
            showMessage(qsTr("Repayment Error"), Utils.error(res))
        }
    }

    function resetForm() {
        root.resetting = true
        amountinput.input.text = ""
        notesinput.input.text = ""
        methodcb.currentIndex = 0
        root.openSales = []
        root.selectedSaleIndex = -1
        salecb.currentIndex = -1
        if (!root.lockCreditor) {
            creditorSelector.dataModel.clear()
            if (root.creditor)
                creditorSelector.dataModel.append(root.creditor)
        }
        root.resetting = false
    }

    onOpened: {
        resetForm()
        if (root.creditor && root.creditor.id)
            loadOpenSales()
        amountinput.input.forceActiveFocus()
    }
}
