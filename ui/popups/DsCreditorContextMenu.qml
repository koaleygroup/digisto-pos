import QtQuick
import QtQuick.Controls.Basic
import app.digisto.modules

import "../controls"

Popup {
    id: root
    width: 260
    height: col.implicitHeight + 2 * Theme.btnRadius
    padding: Theme.btnRadius
    modal: false
    focus: true
    closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

    property var creditor: null
    property int rowIndex: -1

    signal viewAudit(var creditor)
    signal recordRepayment(var creditor)
    signal toggleApproved(var creditor)
    signal deleteCreditor(var creditor)

    background: Rectangle {
        color: Theme.bodyColor
        radius: Theme.btnRadius
        border.width: 1
        border.color: Theme.baseAlt1Color
    }

    contentItem: Column {
        id: col
        width: root.width - 2 * Theme.btnRadius
        spacing: Theme.btnRadius

        DsLabel {
            width: parent.width
            text: creditor ? (creditor.name || qsTr("Creditor")) : ""
            elide: DsLabel.ElideRight
            color: Theme.txtHintColor
            fontSize: Theme.smFontSize
            leftPadding: Theme.btnRadius
            rightPadding: Theme.btnRadius
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.baseAlt1Color
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            text: qsTr("View audit trail")
            iconType: IconType.receipt
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.viewAudit(root.creditor)
            }
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            enabled: !!creditor && Number(creditor.balance || 0) > 0.0001
                     && dsPermissionManager.canUpdateCreditors
            text: qsTr("Record repayment")
            iconType: IconType.receiptRefund
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.recordRepayment(root.creditor)
            }
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            enabled: dsPermissionManager.canUpdateCreditors
            text: (creditor && creditor.approved)
                  ? qsTr("Disapprove for credit")
                  : qsTr("Approve for credit")
            iconType: (creditor && creditor.approved)
                      ? IconType.creditCardOff
                      : IconType.creditCard
            textColor: Theme.txtPrimaryColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.baseAlt1Color, 0.8)
            bgDown: withOpacity(Theme.baseAlt1Color, 0.6)
            onClicked: {
                root.close()
                root.toggleApproved(root.creditor)
            }
        }

        Rectangle {
            width: parent.width
            height: 1
            color: Theme.baseAlt1Color
            visible: canDelete()
        }

        DsButton {
            width: parent.width
            height: Theme.btnHeight
            visible: canDelete()
            enabled: dsPermissionManager.canDeleteCreditors
            text: qsTr("Delete creditor")
            iconType: IconType.trash
            textColor: Theme.dangerColor
            bgColor: "transparent"
            bgHover: withOpacity(Theme.dangerAltColor, 0.8)
            bgDown: withOpacity(Theme.dangerAltColor, 0.6)
            onClicked: {
                root.close()
                root.deleteCreditor(root.creditor)
            }
        }
    }

    function canDelete() {
        if (!creditor)
            return false
        return Math.abs(Number(creditor.balance || 0)) < 0.0001
    }

    function openFor(creditorData, index, globalX, globalY) {
        creditor = creditorData
        rowIndex = index
        x = Math.min(globalX, mainApp.width - width - Theme.baseSpacing)
        y = Math.min(globalY, mainApp.height - implicitHeight - Theme.baseSpacing)
        open()
    }
}
