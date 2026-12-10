import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import app.digisto.modules

import "../../controls"

DsPage {
    id: root
    title: qsTr("Welcome")
    headerShown: false

    component Separator : Item {
        implicitWidth: 3
        implicitHeight: Theme.smFontSize

        Rectangle {
            height: Theme.smFontSize
            width: 1
            color: Theme.txtHintColor
            anchors.centerIn: parent
        }
    }

    component WelcomeLink : Item {
        id: link
        property string prefixLabel: ""
        property string label: ""
        property string linkUrl: ""
        property string iconType: ""
        property bool prefixIconShown: true
        implicitWidth: linkRow.implicitWidth
        implicitHeight: linkRow.implicitHeight

        RowLayout {
            id: linkRow
            spacing: 4

            DsLabel {
                Layout.alignment: Qt.AlignVCenter
                text: link.prefixLabel
                fontSize: Theme.smFontSize
                color: Theme.txtHintColor
                visible: link.prefixLabel!=""
            }

            DsIcon {
                Layout.alignment: Qt.AlignVCenter
                iconType: link.iconType
                iconSize: Theme.smFontSize
                iconColor: linkMa.containsMouse ? Theme.primaryColor : Theme.infoColor
                visible: link.prefixIconShown
            }

            DsLabel {
                Layout.alignment: Qt.AlignVCenter
                text: link.label
                fontSize: Theme.smFontSize
                color: linkMa.containsMouse ? Theme.primaryColor : Theme.infoColor
            }

            DsIcon {
                Layout.alignment: Qt.AlignVCenter
                iconType: link.iconType
                iconSize: Theme.smFontSize
                iconColor: linkMa.containsMouse ? Theme.primaryColor : Theme.infoColor
                visible: !link.prefixIconShown
            }
        }

        MouseArea {
            id: linkMa
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Qt.openUrlExternally(link.linkUrl)
        }
    }

    readonly property var features: [
        {
            icon: IconType.cashRegister,
            title: qsTr("Till"),
            body: qsTr("Ring up a sale, take the payments you have switched on, and print a receipt.")
        },
        {
            icon: IconType.packageBox,
            title: qsTr("Stock"),
            body: qsTr("Keep products, receive goods, and export a price list for the shelf.")
        },
        {
            icon: IconType.books,
            title: qsTr("Books"),
            body: qsTr("Review sales for today, or for a week, a month, or a range you choose.")
        },
        {
            icon: IconType.creditCard,
            title: qsTr("Clients"),
            body: qsTr("Keep credit customers and record the payments they make against what they owe.")
        },
        {
            icon: IconType.users,
            title: qsTr("Staff"),
            body: qsTr("Tellers, managers, and stock managers each sign in with their own account.")
        }
    ]

    Flickable {
        id: scroller
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: footerRule.top
        contentWidth: width
        contentHeight: Math.max(height, panel.implicitHeight + Theme.baseSpacing * 2)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick

        RowLayout {
            id: panel
            width: Math.min(scroller.width - Theme.baseSpacing * 2, 880)
            anchors.horizontalCenter: parent.horizontalCenter
            y: panel.implicitHeight + Theme.baseSpacing * 2 < scroller.height
               ? Math.round((scroller.height - panel.implicitHeight) / 2)
               : Theme.baseSpacing
            spacing: Theme.lgSpacing

            ColumnLayout {
                Layout.preferredWidth: 300
                Layout.maximumWidth: 340
                Layout.alignment: Qt.AlignTop
                spacing: Theme.xsSpacing

                Image {
                    Layout.preferredHeight: 72
                    Layout.preferredWidth: 72
                    Layout.alignment: Qt.AlignLeft
                    source: "qrc:/assets/imgs/logo-nobg.png"
                    fillMode: Image.PreserveAspectFit
                }

                DsLabel {
                    text: qsTr("Digisto")
                    fontSize: Theme.h1
                    fontWeight: Font.Medium
                }

                DsLabel {
                    text: qsTr("Version %1").arg(Qt.application.version || "0.26.0")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                }

                DsLabel {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.btnRadius
                    text: qsTr("Counter sales, stock, and credit in one till.")
                    fontSize: Theme.baseFontSize
                    color: Theme.txtPrimaryColor
                    wrapMode: Text.WordWrap
                }

                DsLabel {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.btnRadius
                    text: qsTr("The first sign-in creates the owner. After that, staff and admins use their own accounts.")
                    fontSize: Theme.smFontSize
                    color: Theme.txtHintColor
                    wrapMode: Text.WordWrap
                }

                DsButton {
                    Layout.topMargin: Theme.smSpacing
                    Layout.alignment: Qt.AlignLeft
                    endIcon: IconType.arrowRight
                    text: qsTr("Sign in")
                    onClicked: root.goToLogin()
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignTop
                spacing: Theme.smSpacing

                DsLabel {
                    Layout.fillWidth: true
                    text: qsTr("What you can do")
                    fontSize: Theme.lgFontSize
                    color: Theme.txtHintColor
                }

                Repeater {
                    model: root.features

                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        spacing: Theme.xsSpacing

                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            Layout.alignment: Qt.AlignTop
                            radius: Theme.btnRadius
                            color: Theme.baseAlt1Color

                            DsIcon {
                                anchors.centerIn: parent
                                iconType: modelData.icon
                                iconSize: 18
                                iconColor: Theme.txtPrimaryColor
                            }
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2

                            DsLabel {
                                Layout.fillWidth: true
                                text: modelData.title
                                fontSize: Theme.lgFontSize
                            }

                            DsLabel {
                                Layout.fillWidth: true
                                text: modelData.body
                                fontSize: Theme.smFontSize
                                color: Theme.txtHintColor
                                wrapMode: Text.WordWrap
                            }
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        id: footerRule
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: footer.top
        height: 1
        color: Theme.baseAlt1Color
    }

    Item {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: footerLine.implicitHeight + Theme.smSpacing

        Row {
            id: footerLine
            anchors.centerIn: parent
            spacing: Theme.xsSpacing

            WelcomeLink {
                iconType: IconType.world
                prefixIconShown: false
                prefixLabel: qsTr("A product of")
                label: qsTr("Koaley Group")
                linkUrl: "https://koaleygroup.dev"
                anchors.verticalCenter: parent.verticalCenter
            }

            Separator { anchors.verticalCenter: parent.verticalCenter }

            WelcomeLink {
                iconType: IconType.worldWww
                prefixLabel: qsTr("Website:")
                label: qsTr("digisto.koaleygroup.dev")
                linkUrl: "https://digisto.koaleygroup.dev"
                anchors.verticalCenter: parent.verticalCenter
            }

            Separator { anchors.verticalCenter: parent.verticalCenter }

            WelcomeLink {
                iconType: IconType.mail
                prefixLabel: qsTr("Support:")
                label: qsTr("hello@codeart.co.ke")
                linkUrl: "mailto:hello@codeart.co.ke"
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    function goToLogin() {
        navigationStack.push("qrc:/ui/views/auth/Login.qml",
                             {
                                 stack: navigationStack
                             }, StackView.Immediate)
    }
}
