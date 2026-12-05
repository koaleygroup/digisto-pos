import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 520
    height: 420
    modal: true
    x: (mainApp.width-width)/2
    y: (mainApp.height-height)/2
    closePolicy: Popup.NoAutoClose

    property var creditor: null
    signal repaid()

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
    }

    contentItem: Item {
        anchors.fill: parent

        ColumnLayout {
            spacing: Theme.smSpacing
            anchors.fill: parent
            anchors.margins: Theme.baseSpacing

            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: Theme.btnHeight

                DsLabel {
                    fontSize: Theme.h1
                    color: Theme.txtHintColor
                    text: qsTr("Record Repayment")
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: parent.left
                }

                DsIconButton {
                    iconType: IconType.x
                    textColor: Theme.txtPrimaryColor
                    bgColor: "transparent"
                    bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
                    bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
                    radius: height/2
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.right: parent.right
                    onClicked: root.close()
                }
            }

            DsLabel {
                Layout.fillWidth: true
                text: creditor
                      ? qsTr("Creditor: %1 — Outstanding %2 %3")
                            .arg(creditor.name || "")
                            .arg(orgCurrency.symbol)
                            .arg(Utils.commafy(creditor.balance || 0))
                      : ""
                color: Theme.txtPrimaryColor
                fontSize: Theme.baseFontSize
                wrapMode: Text.WordWrap
            }

            DsInputWithLabel {
                id: amountinput
                mandatory: true
                label: qsTr("Amount") + ` (${orgCurrency.symbol})`
                input.placeholderText: qsTr("0.0")
                Layout.fillWidth: true
                validator: DoubleValidator { bottom: 0.01 }
            }

            DsComboBox {
                id: methodcb
                Layout.fillWidth: true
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
                formattingFunc: (v) => v ? v : "--"
            }

            DsInputWithLabel {
                id: notesinput
                label: qsTr("Notes")
                input.placeholderText: qsTr("Optional")
                Layout.fillWidth: true
            }

            Item { Layout.fillHeight: true; width: 1 }

            DsButton {
                Layout.alignment: Qt.AlignRight
                enabled: dsPermissionManager.canUpdateCreditors
                busy: repayrequest.running
                text: qsTr("Record Payment")
                iconType: IconType.receiptRefund
                onClicked: submitRepayment()
            }
        }
    }

    Requests {
        id: repayrequest
        path: "/fn/credit-repay"
        method: "POST"
        baseUrl: dsController.baseUrl
        token: dsController.token
    }

    function submitRepayment() {
        if (!creditor || !creditor.id) {
            showMessage(qsTr("Error"), qsTr("No creditor selected."))
            return
        }

        var amount = parseFloat(amountinput.input.text.trim())
        if (isNaN(amount) || amount <= 0) {
            showMessage(qsTr("Error"), qsTr("Enter a valid repayment amount."))
            return
        }

        var outstanding = Number(creditor.balance || 0)
        if (amount > outstanding + 0.0001) {
            showMessage(qsTr("Error"), qsTr("Amount exceeds outstanding balance."))
            return
        }

        repayrequest.clear()
        var method = "cash"
        if (methodcb.currentIndex >= 0 && methodcb.model[methodcb.currentIndex])
            method = methodcb.model[methodcb.currentIndex].id || "cash"

        repayrequest.body = {
            creditor_id: creditor.id,
            amount: amount,
            payment_method: method,
            notes: notesinput.input.text.trim()
        }
        var res = repayrequest.send()
        if (res.status === 200) {
            toast.success(qsTr("Repayment recorded"))
            root.repaid()
            root.close()
        } else {
            showMessage(qsTr("Repayment Error"), Utils.error(res))
        }
    }

    onOpened: {
        amountinput.input.text = ""
        notesinput.input.text = ""
        methodcb.currentIndex = 0
        amountinput.input.forceActiveFocus()
    }
}
