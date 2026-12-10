import QtQuick
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsSettingsStackPage {
    id: root
    title: qsTr("Payments")

    property var methods: []

    signal editPayment(var method)
    signal addPayment()
    signal paymentsSaved()

    Component.onCompleted: load()

    function load() {
        methods = dsController.paymentMethods()
    }

    function kindOf(method) {
        return globalModels.paymentKindById(method ? method.kind : "")
    }

    function blurbFor(method) {
        var cfg = method.config || {}
        if (method.kind === "card") {
            if (cfg.attachment === "physical")
                return qsTr("Card terminal attached to this counter")
            return cfg.requireTxnId === false
                    ? qsTr("Separate card machine")
                    : qsTr("Separate machine. Teller enters part of the transaction id")
        }
        if (method.kind === "mobile" || method.kind === "online") {
            if (cfg.syncOnline && cfg.allowOffline)
                return qsTr("Checked online, and allowed when the till is offline")
            if (cfg.syncOnline)
                return qsTr("Checked with the payment service")
            if (cfg.requireTxnCode)
                return qsTr("Teller enters the transaction code")
            return qsTr("Recorded on the till")
        }
        if (method.kind === "credit" && cfg.capEnabled && Number(cfg.capAmount) > 0)
            return qsTr("Manager sign-off above %1").arg(cfg.capAmount)
        if (method.kind === "cheque")
            return cfg.requireReference === false ? qsTr("A cheque against the sale") : qsTr("Teller enters the cheque number")
        if (method.kind === "voucher")
            return cfg.requireReference === false ? qsTr("A gift card or voucher") : qsTr("Teller enters the voucher code")
        if (method.kind === "other" && cfg.requireReference)
            return qsTr("Teller enters a reference")
        return kindOf(method).blurb
    }

    function writeMethods(next) {
        mainApp.confirmSettingsChange("sales", "update", qsTr("payment methods"), function() {
            dsController.setPaymentMethods(next)
            root.methods = dsController.paymentMethods()
            root.paymentsSaved()
            toast.success(qsTr("Payment methods updated"))
        })
    }

    function saveMethod(method) {
        var next = []
        var replaced = false
        for (var i = 0; i < methods.length; i++) {
            if (methods[i].id === method.id) {
                next.push(method)
                replaced = true
            } else if (!(method.kind === "cash" && methods[i].kind === "cash")) {
                next.push(methods[i])
            }
        }
        if (!replaced)
            next.push(method)
        writeMethods(next)
    }

    function deleteMethod(methodId) {
        var next = []
        for (var i = 0; i < methods.length; i++) {
            if (methods[i].id !== methodId)
                next.push(methods[i])
        }
        writeMethods(next)
    }

    DsLabel {
        width: parent.width
        text: qsTr("Each method the till can take. Card and mobile money can be added more than once, for different machines or providers.")
        fontSize: Theme.smFontSize
        color: Theme.txtHintColor
        wrapMode: Text.WordWrap
    }

    Grid {
        id: methodGrid
        width: parent.width
        columns: width < 520 ? 1 : (width < 760 ? 2 : 3)
        columnSpacing: Theme.smSpacing
        rowSpacing: Theme.smSpacing

        readonly property real cardWidth: columns <= 1
                ? width
                : (width - columnSpacing * (columns - 1)) / columns

        Repeater {
            model: root.methods

            delegate: Rectangle {
                width: methodGrid.cardWidth
                height: 104
                radius: Theme.btnRadius
                color: Theme.baseColor
                border.width: 1
                border.color: Theme.shadowColor

                Row {
                    anchors.fill: parent
                    anchors.margins: Theme.smSpacing
                    spacing: Theme.smSpacing

                    Rectangle {
                        width: 36
                        height: 36
                        radius: Theme.btnRadius
                        color: Theme.baseAlt1Color
                        anchors.verticalCenter: parent.verticalCenter

                        DsIcon {
                            anchors.centerIn: parent
                            iconType: root.kindOf(modelData).icon
                            iconSize: 18
                            iconColor: Theme.txtPrimaryColor
                        }
                    }

                    Column {
                        width: parent.width - 36 - parent.spacing
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        DsLabel {
                            width: parent.width
                            text: modelData.name
                            fontSize: Theme.baseFontSize
                            color: Theme.txtPrimaryColor
                            elide: Text.ElideRight
                        }

                        DsLabel {
                            width: parent.width
                            text: root.blurbFor(modelData)
                            fontSize: Theme.xsFontSize
                            color: Theme.txtHintColor
                            elide: Text.ElideRight
                        }

                        Rectangle {
                            width: pillLabel.implicitWidth + Theme.smSpacing
                            height: 18
                            radius: 9
                            color: modelData.enabled ? Theme.successAltColor : Theme.baseAlt1Color

                            DsLabel {
                                id: pillLabel
                                anchors.centerIn: parent
                                text: modelData.enabled ? qsTr("Enabled") : qsTr("Off")
                                fontSize: Theme.xsFontSize
                                color: modelData.enabled ? Theme.successColor : Theme.txtHintColor
                            }
                        }
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.editPayment(modelData)
                }
            }
        }

        Rectangle {
            width: methodGrid.cardWidth
            height: 104
            radius: Theme.btnRadius
            color: "transparent"
            border.width: 1
            border.color: Theme.shadowColor

            Column {
                anchors.centerIn: parent
                spacing: Theme.btnRadius

                DsIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    iconType: IconType.plus
                    iconSize: 18
                    iconColor: Theme.txtHintColor
                }

                DsLabel {
                    text: qsTr("Add a method")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.addPayment()
            }
        }
    }
}
