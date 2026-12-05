import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("Payments")

    property var selectedIds: []

    Component.onCompleted: reloadSelection()

    function reloadSelection() {
        selectedIds = dsController.allowedPaymentModeIds()
        modesRepeater.model = null
        modesRepeater.model = globalModels.paymentMethodsCatalog
    }

    function isSelected(uid) {
        return selectedIds.indexOf(uid) >= 0
    }

    function toggleMode(uid, enabled) {
        var next = selectedIds.slice()
        var idx = next.indexOf(uid)
        if (enabled && idx < 0)
            next.push(uid)
        if (!enabled && idx >= 0)
            next.splice(idx, 1)

        // Cash cannot be fully disabled.
        if (next.indexOf("cash") < 0)
            next.unshift("cash")

        selectedIds = next
        dsController.setAllowedPaymentModeIds(next)
        toast.success(qsTr("Payment methods updated"))
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Accepted Payment Methods")
        desc: qsTr("Choose which payment modes cashiers can use at checkout. These are stored locally and in organization settings when available.")

        Column {
            width: parent.width
            spacing: Theme.xsSpacing

            Repeater {
                id: modesRepeater
                model: globalModels.paymentMethodsCatalog

                delegate: RowLayout {
                    width: parent.width
                    spacing: Theme.xsSpacing

                    Image {
                        source: modelData.image
                        width: 36
                        height: 24
                        fillMode: Image.PreserveAspectFit
                        Layout.alignment: Qt.AlignVCenter
                    }

                    DsLabel {
                        text: modelData.label
                        fontSize: Theme.baseFontSize
                        color: Theme.txtPrimaryColor
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }

                    DsSwitch {
                        checked: root.isSelected(modelData.uid)
                        enabled: modelData.uid !== "cash"
                        Layout.alignment: Qt.AlignVCenter
                        onCheckedChanged: {
                            var currentlyOn = root.isSelected(modelData.uid)
                            if (checked === currentlyOn)
                                return
                            root.toggleMode(modelData.uid, checked)
                        }
                    }
                }
            }
        }
    }

    DsSettingsCard {
        width: root.width
        title: qsTr("Receipt Printing")
        desc: qsTr("Receipts are sent to the system default printer after a successful checkout. If no printer is attached, printing is skipped automatically.")

        DsLabel {
            width: parent.width
            wrapMode: Text.WordWrap
            text: receiptPrinter.hasDefaultPrinter()
                  ? qsTr("Default printer detected. Receipts will print automatically.")
                  : qsTr("No default printer detected. Receipts will not be printed until a printer is configured.")
            fontSize: Theme.baseFontSize
            color: Theme.txtHintColor
        }
    }
}
