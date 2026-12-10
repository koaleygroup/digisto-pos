import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../controls"
import "../popups"
import "settings"

DsPage {
    id: root
    title: qsTr("Settings")
    headerShown: false

    property string section: "general"
    property int consumedSerial: -1

    readonly property var sections: [
        { id: "general", label: qsTr("General"), icon: IconType.adjustments },
        { id: "business", label: qsTr("Business"), icon: IconType.buildingStore },
        { id: "payments", label: qsTr("Payments"), icon: IconType.creditCard },
        { id: "devices", label: qsTr("Devices"), icon: IconType.printer },
        { id: "mail", label: qsTr("Mail"), icon: IconType.mail },
        { id: "account", label: qsTr("Account"), icon: IconType.user }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.preferredWidth: Theme.pageSidebarWidth
            Layout.minimumWidth: 180
            Layout.maximumWidth: Theme.pageSidebarWidth
            Layout.fillHeight: true
            color: Theme.baseColor

            Rectangle {
                width: 1
                height: parent.height
                color: Theme.baseAlt1Color
                anchors.right: parent.right
            }

            Column {
                id: navCol
                anchors.fill: parent
                anchors.margins: Theme.smSpacing
                anchors.rightMargin: Theme.smSpacing + 1
                spacing: Theme.btnRadius

                DsLabel {
                    text: qsTr("Settings")
                    fontSize: Theme.h2
                    color: Theme.txtPrimaryColor
                    bottomPadding: Theme.smSpacing
                }

                Repeater {
                    model: root.sections

                    delegate: Rectangle {
                        width: navCol.width
                        height: Theme.btnHeight
                        radius: Theme.btnRadius
                        color: navMa.pressed ? withOpacity(Theme.baseAlt1Color, 0.55)
                                             : (root.section === modelData.id || navMa.containsMouse)
                                               ? Theme.baseAlt1Color
                                               : "transparent"

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.smSpacing
                            anchors.rightMargin: Theme.smSpacing
                            spacing: Theme.smSpacing

                            DsIcon {
                                iconType: modelData.icon
                                iconSize: 18
                                iconColor: root.section === modelData.id ? Theme.txtPrimaryColor
                                                                         : Theme.txtHintColor
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            DsLabel {
                                id: sectionLabel
                                text: modelData.label
                                fontSize: Theme.baseFontSize
                                isBold: root.section === modelData.id
                                color: root.section === modelData.id ? Theme.txtPrimaryColor
                                                                     : Theme.txtHintColor
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: navMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: root.section = modelData.id
                        }
                    }
                }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Item {
                id: columnHost
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.leftMargin: Theme.baseSpacing
                anchors.topMargin: Theme.baseSpacing
                anchors.bottomMargin: Theme.baseSpacing
                width: Math.max(0, Math.min(parent.width - Theme.baseSpacing * 2, Theme.wrapperWidth))

                StackLayout {
                    anchors.fill: parent
                    currentIndex: root.indexFor(root.section)

                    DsGeneralSettings {}
                    DsBusinessSettings {}
                    DsPaymentsSettings {
                        id: paymentsPage
                        onEditPayment: function(method) { paymentDrawer.openMethod(method) }
                        onAddPayment: paymentDrawer.openNew()
                        onPaymentsSaved: paymentDrawer.close()
                    }
                    DsDevicesSettings {}
                    DsMailSettings {}
                    DsAccountSettings {}
                }
            }
        }
    }

    DsPaymentMethodDrawer {
        id: paymentDrawer
        // Stay on the window overlay. A parent inside the settings column left the
        // dimmer on top of the panel, so the screen locked until restart.
        parent: Overlay.overlay
        closePolicy: Drawer.CloseOnEscape | Drawer.CloseOnPressOutside
        onCommitMethod: function(method) { paymentsPage.saveMethod(method) }
        onRemoveMethod: function(methodId) { paymentsPage.deleteMethod(methodId) }
    }

    function indexFor(id) {
        var order = ["general", "business", "payments", "devices", "mail", "account"]
        var idx = order.indexOf(id)
        return idx < 0 ? 0 : idx
    }

    function normalizeSection(action) {
        if (!action)
            return ""
        var key = String(action).toLowerCase()
        if (key === "general" || key === qsTr("General").toLowerCase())
            return "general"
        if (key === "business" || key === qsTr("Business").toLowerCase())
            return "business"
        if (key === "payments" || key === qsTr("Payments").toLowerCase())
            return "payments"
        if (key === "devices" || key === qsTr("Devices").toLowerCase())
            return "devices"
        if (key === "mail" || key === qsTr("Mail").toLowerCase())
            return "mail"
        if (key === "account" || key === qsTr("Account").toLowerCase())
            return "account"
        return ""
    }

    Connections {
        target: globalModels
        function onPendingActionChanged() { consumeNav() }
    }

    Component.onCompleted: consumeNav()

    function consumeNav() {
        var action = globalModels.pendingAction
        if (!action || action.view !== "settings" || action.serial === consumedSerial)
            return false
        consumedSerial = action.serial
        var next = normalizeSection(action.action)
        if (next)
            section = next
        return true
    }
}
